package user

import (
	"context"

	v1 "todesk-server/api/user/v1"
	"todesk-server/internal/service"
)

type ProfileController struct{}

func (c *ProfileController) Profile(ctx context.Context, req *v1.ProfileReq) (res *v1.ProfileRes, err error) {
	userId := service.GetCtxUserId(ctx)
	user, err := service.User.GetProfile(ctx, userId)
	if err != nil {
		return nil, err
	}
	return &v1.ProfileRes{UserInfo: user}, nil
}

func (c *ProfileController) UpdateProfile(ctx context.Context, req *v1.UpdateProfileReq) (res *v1.UpdateProfileRes, err error) {
	userId := service.GetCtxUserId(ctx)
	err = service.User.UpdateProfile(ctx, userId, req.Nickname, req.Avatar)
	if err != nil {
		return nil, err
	}
	return &v1.UpdateProfileRes{}, nil
}

func (c *ProfileController) ChangePassword(ctx context.Context, req *v1.ChangePasswordReq) (res *v1.ChangePasswordRes, err error) {
	userId := service.GetCtxUserId(ctx)
	err = service.User.ChangePassword(ctx, userId, req.OldPassword, req.NewPassword)
	if err != nil {
		return nil, err
	}
	return &v1.ChangePasswordRes{}, nil
}

// ===== mApp =====

func (c *ProfileController) MAppProfile(ctx context.Context, req *v1.MAppProfileReq) (res *v1.MAppProfileRes, err error) {
	userId := service.GetCtxUserId(ctx)
	user, err := service.User.GetProfile(ctx, userId)
	if err != nil {
		return nil, err
	}
	return &v1.MAppProfileRes{UserInfo: user}, nil
}

func (c *ProfileController) MAppUpdateProfile(ctx context.Context, req *v1.MAppUpdateProfileReq) (res *v1.MAppUpdateProfileRes, err error) {
	userId := service.GetCtxUserId(ctx)
	err = service.User.UpdateProfile(ctx, userId, req.Nickname, req.Avatar)
	if err != nil {
		return nil, err
	}
	return &v1.MAppUpdateProfileRes{}, nil
}

func (c *ProfileController) MAppChangePassword(ctx context.Context, req *v1.MAppChangePasswordReq) (res *v1.MAppChangePasswordRes, err error) {
	userId := service.GetCtxUserId(ctx)
	err = service.User.ChangePassword(ctx, userId, req.OldPassword, req.NewPassword)
	if err != nil {
		return nil, err
	}
	return &v1.MAppChangePasswordRes{}, nil
}
