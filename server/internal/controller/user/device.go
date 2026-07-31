package user

import (
	"context"

	v1 "todesk-server/api/user/v1"
	"todesk-server/internal/service"
)

type DeviceController struct{}

func (c *DeviceController) DeviceRegister(ctx context.Context, req *v1.DeviceRegisterReq) (res *v1.DeviceRegisterRes, err error) {
	userId := service.GetCtxUserId(ctx)
	err = service.User.RegisterDevice(ctx, userId, req.DeviceCode, req.DeviceName, req.Platform)
	if err != nil {
		return nil, err
	}
	return &v1.DeviceRegisterRes{}, nil
}

func (c *DeviceController) DeviceList(ctx context.Context, req *v1.DeviceListReq) (res *v1.DeviceListRes, err error) {
	userId := service.GetCtxUserId(ctx)
	devices, total, err := service.User.GetMyDevices(ctx, userId, req.Page, req.PageSize)
	if err != nil {
		return nil, err
	}
	return &v1.DeviceListRes{List: devices, Total: total}, nil
}

func (c *DeviceController) DeviceDelete(ctx context.Context, req *v1.DeviceDeleteReq) (res *v1.DeviceDeleteRes, err error) {
	userId := service.GetCtxUserId(ctx)
	err = service.User.DeleteDevice(ctx, userId, req.DeviceCode)
	if err != nil {
		return nil, err
	}
	return &v1.DeviceDeleteRes{}, nil
}
