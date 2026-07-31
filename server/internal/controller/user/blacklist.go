package user

import (
	"context"

	"github.com/gogf/gf/v2/errors/gerror"

	v1 "todesk-server/api/user/v1"
	"todesk-server/internal/consts"
	"todesk-server/internal/service"
)

type BlacklistController struct{}

// BlacklistAdd 拉黑
func (c *BlacklistController) BlacklistAdd(ctx context.Context, req *v1.BlacklistAddReq) (res *v1.BlacklistAddRes, err error) {
	userId := service.GetCtxUserId(ctx)
	if !service.Security.IsDeviceOwner(ctx, userId, req.OwnerDeviceCode) {
		err = gerror.NewCode(consts.CodeNotDeviceOwner)
		return
	}
	err = service.Security.AddBlacklist(ctx, req.OwnerDeviceCode, req.BlockType, req.BlockUserId, req.BlockDeviceCode)
	return
}

// BlacklistRemove 解除拉黑
func (c *BlacklistController) BlacklistRemove(ctx context.Context, req *v1.BlacklistRemoveReq) (res *v1.BlacklistRemoveRes, err error) {
	err = service.Security.RemoveBlacklist(ctx, req.Id)
	return
}

// BlacklistList 黑名单列表
func (c *BlacklistController) BlacklistList(ctx context.Context, req *v1.BlacklistListReq) (res *v1.BlacklistListRes, err error) {
	userId := service.GetCtxUserId(ctx)
	if !service.Security.IsDeviceOwner(ctx, userId, req.OwnerDeviceCode) {
		err = gerror.NewCode(consts.CodeNotDeviceOwner)
		return
	}
	list, total, err := service.Security.ListBlacklist(ctx, req.OwnerDeviceCode, req.Page, req.PageSize)
	if err != nil {
		return
	}
	res = &v1.BlacklistListRes{
		List:  list,
		Total: total,
	}
	return
}
