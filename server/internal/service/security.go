package service

import (
	"context"
	"fmt"
	"math/rand"
	"time"

	"github.com/gogf/gf/v2/errors/gerror"
	"github.com/gogf/gf/v2/frame/g"
	"github.com/gogf/gf/v2/os/gctx"
	"github.com/google/uuid"

	"todesk-server/internal/consts"
	"todesk-server/internal/dao"
	"todesk-server/internal/model/entity"
)

var Security = &securityService{}

type securityService struct{}

const randomPasswordExpireMinutes = 30

// InitDeviceSecurity 设备注册时自动创建安全设置(默认开启临时密码,生成首个随机密码)
func (s *securityService) InitDeviceSecurity(ctx context.Context, deviceCode string) error {
	pwd := s.generateRandomPassword()
	now := time.Now()
	_, err := dao.DeviceSecurity.DB().Model(dao.DeviceSecurity.Table()).Ctx(ctx).Data(g.Map{
		"device_code":        deviceCode,
		"enable_random":      1,
		"enable_permanent":   0,
		"enable_confirm":     0,
		"random_password":    pwd,
		"random_password_at": now,
	}).Insert()
	if err != nil {
		return gerror.NewCode(consts.CodeOperationFailed)
	}
	return nil
}

// GetSetting 查询安全设置
func (s *securityService) GetSetting(ctx context.Context, deviceCode string) (*entity.DeviceSecurity, error) {
	var sec entity.DeviceSecurity
	err := dao.DeviceSecurity.DB().Model(dao.DeviceSecurity.Table()).Ctx(ctx).
		Where("device_code", deviceCode).Scan(&sec)
	if err != nil {
		return nil, gerror.NewCode(consts.CodeOperationFailed)
	}
	if sec.Id == 0 {
		return nil, gerror.NewCode(consts.CodeDeviceNotFound)
	}
	// 惰性刷新随机密码(仅当临时密码开关开启)
	if sec.EnableRandom == 1 {
		s.lazyRefreshRandom(ctx, &sec)
	}
	return &sec, nil
}

// SetFlags 设置三个安全开关(临时密码/长期密码/授权连接)
func (s *securityService) SetFlags(ctx context.Context, deviceCode string, enableRandom, enablePermanent, enableConfirm int) error {
	data := g.Map{
		"enable_random":    enableRandom,
		"enable_permanent": enablePermanent,
		"enable_confirm":   enableConfirm,
	}
	// 开启临时密码时,若尚未生成过随机密码则生成
	if enableRandom == 1 {
		var sec entity.DeviceSecurity
		err := dao.DeviceSecurity.DB().Model(dao.DeviceSecurity.Table()).Ctx(ctx).
			Where("device_code", deviceCode).Scan(&sec)
		if err == nil && sec.RandomPassword == "" {
			data["random_password"] = s.generateRandomPassword()
			data["random_password_at"] = time.Now()
		}
	}
	_, err := dao.DeviceSecurity.DB().Model(dao.DeviceSecurity.Table()).Ctx(ctx).
		Where("device_code", deviceCode).Data(data).Update()
	if err != nil {
		return gerror.NewCode(consts.CodeOperationFailed)
	}
	return nil
}

// SetPermanentPassword 设置长期密码(明文存储,需可查看)
func (s *securityService) SetPermanentPassword(ctx context.Context, deviceCode, password string) error {
	_, err := dao.DeviceSecurity.DB().Model(dao.DeviceSecurity.Table()).Ctx(ctx).
		Where("device_code", deviceCode).Data(g.Map{
		"permanent_password": password,
	}).Update()
	if err != nil {
		return gerror.NewCode(consts.CodeOperationFailed)
	}
	return nil
}

// RefreshRandom 手动刷新随机密码
func (s *securityService) RefreshRandom(ctx context.Context, deviceCode string) (string, int, error) {
	pwd := s.generateRandomPassword()
	now := time.Now()
	_, err := dao.DeviceSecurity.DB().Model(dao.DeviceSecurity.Table()).Ctx(ctx).
		Where("device_code", deviceCode).Data(g.Map{
		"random_password":    pwd,
		"random_password_at": now,
	}).Update()
	if err != nil {
		return "", 0, gerror.NewCode(consts.CodeOperationFailed)
	}
	return pwd, randomPasswordExpireMinutes * 60, nil
}

// GetRandomPassword 获取当前随机密码(含惰性刷新)
func (s *securityService) GetRandomPassword(ctx context.Context, deviceCode string) (string, int, error) {
	var sec entity.DeviceSecurity
	err := dao.DeviceSecurity.DB().Model(dao.DeviceSecurity.Table()).Ctx(ctx).
		Where("device_code", deviceCode).Scan(&sec)
	if err != nil || sec.Id == 0 {
		return "", 0, gerror.NewCode(consts.CodeOperationFailed)
	}
	s.lazyRefreshRandom(ctx, &sec)
	expiresIn := s.CalcExpiresIn(sec.RandomPasswordAt)
	return sec.RandomPassword, expiresIn, nil
}

// Verify 密码验证(主控端调用)
func (s *securityService) Verify(ctx context.Context, targetDeviceCode, password, fromDeviceCode string, fromUserId uint64) (allowed bool, reason string, requestId string, err error) {
	// 1. 检查黑名单
	blocked, err := s.IsBlocked(ctx, targetDeviceCode, fromUserId, fromDeviceCode)
	if err != nil {
		return false, "", "", err
	}
	if blocked {
		return false, "blocked", "", nil
	}

	// 2. 查安全设置
	var sec entity.DeviceSecurity
	err = dao.DeviceSecurity.DB().Model(dao.DeviceSecurity.Table()).Ctx(ctx).
		Where("device_code", targetDeviceCode).Scan(&sec)
	if err != nil || sec.Id == 0 {
		return false, "device_not_found", "", nil
	}

	// 3. 全部关闭 => 不允许任何连接
	if sec.EnableRandom == 0 && sec.EnablePermanent == 0 && sec.EnableConfirm == 0 {
		return false, "no_method", "", nil
	}

	// 4. 密码方式:临时/长期任一匹配即通过
	if sec.EnableRandom == 1 {
		s.lazyRefreshRandom(ctx, &sec)
		if password != "" && password == sec.RandomPassword {
			return true, "", "", nil
		}
	}
	if sec.EnablePermanent == 1 && sec.PermanentPassword != "" {
		if password != "" && password == sec.PermanentPassword {
			return true, "", "", nil
		}
	}

	// 5. 密码未通过:若开启授权连接,则转为被控端弹窗确认
	if sec.EnableConfirm == 1 {
		reqId := uuid.New().String()
		redisKey := fmt.Sprintf("connect_request:%s", reqId)
		redisCtx := gctx.New()
		_, _ = g.Redis().Set(redisCtx, redisKey, "pending")
		_, _ = g.Redis().Expire(redisCtx, redisKey, 60)
		return false, "need_confirm", reqId, nil
	}

	// 6. 只开了密码方式但密码不对
	return false, "wrong_password", "", nil
}

// GetConnectRequestResult 轮询无密码模式的连接请求结果
func (s *securityService) GetConnectRequestResult(ctx context.Context, requestId string) (string, error) {
	redisKey := fmt.Sprintf("connect_request:%s", requestId)
	val, err := g.Redis().Get(ctx, redisKey)
	if err != nil {
		return "", gerror.NewCode(consts.CodeOperationFailed)
	}
	if val.IsNil() || val.IsEmpty() {
		return "expired", nil
	}
	return val.String(), nil
}

// HandleConnectResponse 被控端回复连接请求
func (s *securityService) HandleConnectResponse(ctx context.Context, requestId, action string, blockType int, ownerDeviceCode, fromDeviceCode string, fromUserId uint64) error {
	redisKey := fmt.Sprintf("connect_request:%s", requestId)
	redisCtx := gctx.New()

	switch action {
	case "accept":
		_, _ = g.Redis().Set(redisCtx, redisKey, "accepted")
		_, _ = g.Redis().Expire(redisCtx, redisKey, 60)
	case "reject":
		_, _ = g.Redis().Set(redisCtx, redisKey, "rejected")
		_, _ = g.Redis().Expire(redisCtx, redisKey, 60)
	case "block":
		_, _ = g.Redis().Set(redisCtx, redisKey, "blocked")
		_, _ = g.Redis().Expire(redisCtx, redisKey, 60)
		// 同时加入黑名单
		_ = s.AddBlacklist(ctx, ownerDeviceCode, blockType, fromUserId, fromDeviceCode)
	}
	return nil
}

// --- 黑名单 ---

func (s *securityService) AddBlacklist(ctx context.Context, ownerDeviceCode string, blockType int, blockUserId uint64, blockDeviceCode string) error {
	_, err := dao.Blacklist.DB().Model(dao.Blacklist.Table()).Ctx(ctx).Data(g.Map{
		"owner_device_code": ownerDeviceCode,
		"block_type":        blockType,
		"block_user_id":     blockUserId,
		"block_device_code": blockDeviceCode,
	}).Insert()
	if err != nil {
		return gerror.NewCode(consts.CodeOperationFailed)
	}
	return nil
}

func (s *securityService) RemoveBlacklist(ctx context.Context, id uint64) error {
	_, err := dao.Blacklist.DB().Model(dao.Blacklist.Table()).Ctx(ctx).
		Where("id", id).Delete()
	if err != nil {
		return gerror.NewCode(consts.CodeOperationFailed)
	}
	return nil
}

func (s *securityService) ListBlacklist(ctx context.Context, ownerDeviceCode string, page, pageSize int) ([]entity.Blacklist, int, error) {
	if page < 1 {
		page = 1
	}
	if pageSize < 1 {
		pageSize = 20
	}
	model := dao.Blacklist.DB().Model(dao.Blacklist.Table()).Ctx(ctx).
		Where("owner_device_code", ownerDeviceCode)

	total, err := model.Count()
	if err != nil {
		return nil, 0, gerror.NewCode(consts.CodeOperationFailed)
	}

	var list []entity.Blacklist
	err = model.Page(page, pageSize).OrderDesc("created_at").Scan(&list)
	if err != nil {
		return nil, 0, gerror.NewCode(consts.CodeOperationFailed)
	}
	return list, total, nil
}

// --- 内部方法 ---

// IsDeviceOwner 验证设备码是否属于该用户
func (s *securityService) IsDeviceOwner(ctx context.Context, userId uint64, deviceCode string) bool {
	count, err := dao.Devices.DB().Model(dao.Devices.Table()).Ctx(ctx).
		Where(g.Map{"user_id": userId, "device_code": deviceCode}).Count()
	if err != nil {
		return false
	}
	return count > 0
}

// CreateConnectRequest 创建无密码模式连接请求,通过ws推送给被控端
func (s *securityService) CreateConnectRequest(ctx context.Context, targetDeviceCode, fromDeviceCode string, fromUserId uint64) (string, error) {
	reqId := uuid.New().String()
	redisKey := fmt.Sprintf("connect_request:%s", reqId)
	redisCtx := gctx.New()
	_, err := g.Redis().Set(redisCtx, redisKey, "pending")
	if err != nil {
		return "", gerror.NewCode(consts.CodeOperationFailed)
	}
	_, _ = g.Redis().Expire(redisCtx, redisKey, 60)

	// 同时存储请求详情,供 ws 推送时查询
	detailKey := fmt.Sprintf("connect_request_detail:%s", reqId)
	detail := fmt.Sprintf("%s|%s|%d", fromDeviceCode, targetDeviceCode, fromUserId)
	_, _ = g.Redis().Set(redisCtx, detailKey, detail)
	_, _ = g.Redis().Expire(redisCtx, detailKey, 60)

	return reqId, nil
}

// IsBlocked 检查是否在黑名单中
func (s *securityService) IsBlocked(ctx context.Context, targetDeviceCode string, fromUserId uint64, fromDeviceCode string) (bool, error) {
	// 按用户拉黑
	count, err := dao.Blacklist.DB().Model(dao.Blacklist.Table()).Ctx(ctx).
		Where(g.Map{
			"owner_device_code": targetDeviceCode,
			"block_type":        1,
			"block_user_id":     fromUserId,
		}).Count()
	if err != nil {
		return false, gerror.NewCode(consts.CodeOperationFailed)
	}
	if count > 0 {
		return true, nil
	}

	// 按设备拉黑
	count, err = dao.Blacklist.DB().Model(dao.Blacklist.Table()).Ctx(ctx).
		Where(g.Map{
			"owner_device_code": targetDeviceCode,
			"block_type":        2,
			"block_device_code": fromDeviceCode,
		}).Count()
	if err != nil {
		return false, gerror.NewCode(consts.CodeOperationFailed)
	}
	return count > 0, nil
}

func (s *securityService) generateRandomPassword() string {
	const digits = "0123456789"
	b := make([]byte, 6)
	for i := range b {
		b[i] = digits[rand.Intn(len(digits))]
	}
	return string(b)
}

func (s *securityService) lazyRefreshRandom(ctx context.Context, sec *entity.DeviceSecurity) {
	if sec.RandomPasswordAt == nil || time.Since(*sec.RandomPasswordAt) > time.Duration(randomPasswordExpireMinutes)*time.Minute {
		pwd := s.generateRandomPassword()
		now := time.Now()
		sec.RandomPassword = pwd
		sec.RandomPasswordAt = &now
		_, _ = dao.DeviceSecurity.DB().Model(dao.DeviceSecurity.Table()).Ctx(ctx).
			Where("device_code", sec.DeviceCode).Data(g.Map{
			"random_password":    pwd,
			"random_password_at": now,
		}).Update()
	}
}

func (s *securityService) CalcExpiresIn(at *time.Time) int {
	if at == nil {
		return 0
	}
	elapsed := time.Since(*at)
	remaining := time.Duration(randomPasswordExpireMinutes)*time.Minute - elapsed
	if remaining < 0 {
		return 0
	}
	return int(remaining.Seconds())
}
