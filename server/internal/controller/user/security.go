package user

import (
	"context"

	"github.com/gogf/gf/v2/errors/gerror"

	v1 "todesk-server/api/user/v1"
	"todesk-server/internal/consts"
	"todesk-server/internal/service"
)

type SecurityController struct{}

// SecuritySetting 查询安全设置
func (c *SecurityController) SecuritySetting(ctx context.Context, req *v1.SecuritySettingReq) (res *v1.SecuritySettingRes, err error) {
	if err = c.checkOwnership(ctx, req.DeviceCode); err != nil {
		return
	}
	sec, err := service.Security.GetSetting(ctx, req.DeviceCode)
	if err != nil {
		return
	}
	res = &v1.SecuritySettingRes{
		EnableRandom:    sec.EnableRandom == 1,
		EnablePermanent: sec.EnablePermanent == 1,
		EnableConfirm:   sec.EnableConfirm == 1,
		HasPermanent:    sec.PermanentPassword != "",
	}
	if sec.EnableRandom == 1 {
		res.RandomPassword = sec.RandomPassword
		res.RandomExpiresIn = service.Security.CalcExpiresIn(sec.RandomPasswordAt)
	}
	if sec.EnablePermanent == 1 {
		res.PermanentPassword = sec.PermanentPassword
	}
	return
}

// SecurityFlags 设置安全开关
func (c *SecurityController) SecurityFlags(ctx context.Context, req *v1.SecurityFlagsReq) (res *v1.SecurityFlagsRes, err error) {
	if err = c.checkOwnership(ctx, req.DeviceCode); err != nil {
		return
	}
	err = service.Security.SetFlags(ctx, req.DeviceCode,
		b2i(req.EnableRandom), b2i(req.EnablePermanent), b2i(req.EnableConfirm))
	return
}

func b2i(b bool) int {
	if b {
		return 1
	}
	return 0
}

// SecurityPermanentPassword 设置永久密码
func (c *SecurityController) SecurityPermanentPassword(ctx context.Context, req *v1.SecurityPermanentPasswordReq) (res *v1.SecurityPermanentPasswordRes, err error) {
	if err = c.checkOwnership(ctx, req.DeviceCode); err != nil {
		return
	}
	err = service.Security.SetPermanentPassword(ctx, req.DeviceCode, req.Password)
	return
}

// SecurityRefreshRandom 刷新随机密码
func (c *SecurityController) SecurityRefreshRandom(ctx context.Context, req *v1.SecurityRefreshRandomReq) (res *v1.SecurityRefreshRandomRes, err error) {
	if err = c.checkOwnership(ctx, req.DeviceCode); err != nil {
		return
	}
	pwd, expiresIn, err := service.Security.RefreshRandom(ctx, req.DeviceCode)
	if err != nil {
		return
	}
	res = &v1.SecurityRefreshRandomRes{
		RandomPassword:  pwd,
		RandomExpiresIn: expiresIn,
	}
	return
}

// SecurityRandomPassword 获取当前随机密码
func (c *SecurityController) SecurityRandomPassword(ctx context.Context, req *v1.SecurityRandomPasswordReq) (res *v1.SecurityRandomPasswordRes, err error) {
	if err = c.checkOwnership(ctx, req.DeviceCode); err != nil {
		return
	}
	pwd, expiresIn, err := service.Security.GetRandomPassword(ctx, req.DeviceCode)
	if err != nil {
		return
	}
	res = &v1.SecurityRandomPasswordRes{
		RandomPassword:  pwd,
		RandomExpiresIn: expiresIn,
	}
	return
}

// SecurityVerify 主控端验证密码
func (c *SecurityController) SecurityVerify(ctx context.Context, req *v1.SecurityVerifyReq) (res *v1.SecurityVerifyRes, err error) {
	userId := service.GetCtxUserId(ctx)
	allowed, reason, requestId, err := service.Security.Verify(ctx, req.TargetDeviceCode, req.Password, req.FromDeviceCode, userId)
	if err != nil {
		return
	}
	res = &v1.SecurityVerifyRes{
		Allowed:   allowed,
		Reason:    reason,
		RequestId: requestId,
	}
	return
}

// SecurityRequestConnect 无密码模式发起连接请求
func (c *SecurityController) SecurityRequestConnect(ctx context.Context, req *v1.SecurityRequestConnectReq) (res *v1.SecurityRequestConnectRes, err error) {
	userId := service.GetCtxUserId(ctx)
	// 检查黑名单
	blocked, err := service.Security.IsBlocked(ctx, req.TargetDeviceCode, userId, req.FromDeviceCode)
	if err != nil {
		return
	}
	if blocked {
		err = gerror.NewCode(consts.CodeOperationFailed, "已被对方拉黑")
		return
	}
	// 生成 requestId 并通过 ws 推送给被控端
	requestId, err := service.Security.CreateConnectRequest(ctx, req.TargetDeviceCode, req.FromDeviceCode, userId)
	if err != nil {
		return
	}
	res = &v1.SecurityRequestConnectRes{RequestId: requestId}
	return
}

// checkOwnership 验证设备码归属当前用户
func (c *SecurityController) checkOwnership(ctx context.Context, deviceCode string) error {
	userId := service.GetCtxUserId(ctx)
	if !service.Security.IsDeviceOwner(ctx, userId, deviceCode) {
		return gerror.NewCode(consts.CodeNotDeviceOwner)
	}
	return nil
}
