package service

import (
	"context"
	"fmt"
	"time"

	"github.com/gogf/gf/v2/errors/gerror"
	"github.com/gogf/gf/v2/frame/g"
	"github.com/gogf/gf/v2/os/gctx"
	"github.com/google/uuid"

	"todesk-server/internal/consts"
	"todesk-server/internal/dao"
	"todesk-server/internal/model/entity"
	"todesk-server/utility"
)

var User = &userService{}

type userService struct{}

// Register 注册新用户
func (s *userService) Register(ctx context.Context, username, password, nickname string) (*entity.Users, string, error) {
	// 检查用户名是否已存在
	count, err := dao.Users.DB().Model(dao.Users.Table()).Ctx(ctx).Where("username", username).Count()
	if err != nil {
		return nil, "", gerror.NewCode(consts.CodeOperationFailed)
	}
	if count > 0 {
		return nil, "", gerror.NewCode(consts.CodeUsernameTaken)
	}

	// 生成盐 + hash
	salt, err := utility.GenerateSalt()
	if err != nil {
		return nil, "", gerror.NewCode(consts.CodeOperationFailed)
	}
	hash := utility.HashPassword(password, salt)

	if nickname == "" {
		nickname = username
	}

	// 插入
	result, err := dao.Users.DB().Model(dao.Users.Table()).Ctx(ctx).Data(g.Map{
		"username":      username,
		"password_hash": hash,
		"salt":          salt,
		"nickname":      nickname,
	}).Insert()
	if err != nil {
		return nil, "", gerror.NewCode(consts.CodeOperationFailed)
	}

	userId, _ := result.LastInsertId()

	user := &entity.Users{
		Id:        uint64(userId),
		Username:  username,
		Nickname:  nickname,
		CreatedAt: time.Now(),
		UpdatedAt: time.Now(),
	}

	// 生成 token
	token, err := s.generateToken(uint64(userId))
	if err != nil {
		return nil, "", gerror.NewCode(consts.CodeOperationFailed)
	}

	return user, token, nil
}

// Login 登录
func (s *userService) Login(ctx context.Context, username, password string) (*entity.Users, string, error) {
	var user entity.Users
	err := dao.Users.DB().Model(dao.Users.Table()).Ctx(ctx).Where("username", username).Scan(&user)
	if err != nil {
		return nil, "", gerror.NewCode(consts.CodeInvalidLogin)
	}
	if user.Id == 0 {
		return nil, "", gerror.NewCode(consts.CodeInvalidLogin)
	}

	if !utility.VerifyPassword(password, user.Salt, user.PasswordHash) {
		return nil, "", gerror.NewCode(consts.CodeInvalidLogin)
	}

	token, err := s.generateToken(user.Id)
	if err != nil {
		return nil, "", gerror.NewCode(consts.CodeOperationFailed)
	}

	return &user, token, nil
}

// GetProfile 获取用户信息
func (s *userService) GetProfile(ctx context.Context, userId uint64) (*entity.Users, error) {
	var user entity.Users
	err := dao.Users.DB().Model(dao.Users.Table()).Ctx(ctx).Where("id", userId).Scan(&user)
	if err != nil {
		return nil, gerror.NewCode(consts.CodeOperationFailed)
	}
	return &user, nil
}

// UpdateProfile 修改昵称/头像
func (s *userService) UpdateProfile(ctx context.Context, userId uint64, nickname, avatar string) error {
	data := g.Map{}
	if nickname != "" {
		data["nickname"] = nickname
	}
	if avatar != "" {
		data["avatar"] = avatar
	}
	if len(data) == 0 {
		return nil
	}
	_, err := dao.Users.DB().Model(dao.Users.Table()).Ctx(ctx).Where("id", userId).Data(data).Update()
	if err != nil {
		return gerror.NewCode(consts.CodeOperationFailed)
	}
	return nil
}

// ChangePassword 修改密码
func (s *userService) ChangePassword(ctx context.Context, userId uint64, oldPassword, newPassword string) error {
	var user entity.Users
	err := dao.Users.DB().Model(dao.Users.Table()).Ctx(ctx).Where("id", userId).Scan(&user)
	if err != nil || user.Id == 0 {
		return gerror.NewCode(consts.CodeOperationFailed)
	}

	if !utility.VerifyPassword(oldPassword, user.Salt, user.PasswordHash) {
		return gerror.NewCode(consts.CodeOldPasswordWrong)
	}

	salt, err := utility.GenerateSalt()
	if err != nil {
		return gerror.NewCode(consts.CodeOperationFailed)
	}
	hash := utility.HashPassword(newPassword, salt)

	_, err = dao.Users.DB().Model(dao.Users.Table()).Ctx(ctx).Where("id", userId).Data(g.Map{
		"password_hash": hash,
		"salt":          salt,
	}).Update()
	if err != nil {
		return gerror.NewCode(consts.CodeOperationFailed)
	}
	return nil
}

// generateToken 生成 token 并存入 Redis
func (s *userService) generateToken(userId uint64) (string, error) {
	token := uuid.New().String()
	ctx := gctx.New()
	key := fmt.Sprintf("token:%s", token)
	_, err := g.Redis().Set(ctx, key, userId)
	if err != nil {
		return "", err
	}
	_, err = g.Redis().Expire(ctx, key, int64(consts.TokenExpireSeconds))
	if err != nil {
		return "", err
	}
	return token, nil
}

// GetUserIdByToken 从 Redis 获取 userId
func (s *userService) GetUserIdByToken(ctx context.Context, token string) (uint64, error) {
	key := fmt.Sprintf("token:%s", token)
	val, err := g.Redis().Get(ctx, key)
	if err != nil {
		return 0, err
	}
	if val.IsNil() || val.IsEmpty() {
		return 0, gerror.NewCode(consts.CodeUnauthorized)
	}
	return val.Uint64(), nil
}

// --- 设备相关 ---

// RegisterDevice 注册设备码
func (s *userService) RegisterDevice(ctx context.Context, userId uint64, deviceCode, deviceName, platform string) error {
	// 检查设备码是否已存在
	count, err := dao.Devices.DB().Model(dao.Devices.Table()).Ctx(ctx).Where("device_code", deviceCode).Count()
	if err != nil {
		return gerror.NewCode(consts.CodeOperationFailed)
	}
	if count > 0 {
		return gerror.NewCode(consts.CodeDeviceCodeExist)
	}

	_, err = dao.Devices.DB().Model(dao.Devices.Table()).Ctx(ctx).Data(g.Map{
		"user_id":     userId,
		"device_code": deviceCode,
		"device_name": deviceName,
		"platform":    platform,
	}).Insert()
	if err != nil {
		return gerror.NewCode(consts.CodeOperationFailed)
	}

	// 自动初始化安全设置
	_ = Security.InitDeviceSecurity(ctx, deviceCode)

	return nil
}

// GetMyDevices 获取我的设备列表
func (s *userService) GetMyDevices(ctx context.Context, userId uint64, page, pageSize int) ([]entity.Devices, int, error) {
	if page < 1 {
		page = 1
	}
	if pageSize < 1 {
		pageSize = 20
	}

	model := dao.Devices.DB().Model(dao.Devices.Table()).Ctx(ctx).Where("user_id", userId)

	total, err := model.Count()
	if err != nil {
		return nil, 0, gerror.NewCode(consts.CodeOperationFailed)
	}

	var devices []entity.Devices
	err = model.Page(page, pageSize).OrderDesc("created_at").Scan(&devices)
	if err != nil {
		return nil, 0, gerror.NewCode(consts.CodeOperationFailed)
	}

	return devices, total, nil
}

// Logout 登出（删除 Redis token）
func (s *userService) Logout(ctx context.Context, token string) error {
	key := fmt.Sprintf("token:%s", token)
	_, err := g.Redis().Del(ctx, key)
	return err
}

// DeleteDevice 删除设备（验证所属用户）
func (s *userService) DeleteDevice(ctx context.Context, userId uint64, deviceCode string) error {
	result, err := dao.Devices.DB().Model(dao.Devices.Table()).Ctx(ctx).
		Where(g.Map{"user_id": userId, "device_code": deviceCode}).Delete()
	if err != nil {
		return gerror.NewCode(consts.CodeOperationFailed)
	}
	rows, _ := result.RowsAffected()
	if rows == 0 {
		return gerror.NewCode(consts.CodeOperationFailed)
	}
	return nil
}

// --- 上下文 userId 存取 ---

type ctxKeyUserId struct{}

func SetCtxUserId(ctx context.Context, userId uint64) context.Context {
	return context.WithValue(ctx, ctxKeyUserId{}, userId)
}

func GetCtxUserId(ctx context.Context) uint64 {
	val := ctx.Value(ctxKeyUserId{})
	if val == nil {
		return 0
	}
	return val.(uint64)
}
