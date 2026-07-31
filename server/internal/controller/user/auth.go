package user

import (
	"context"
	"strings"

	"github.com/gogf/gf/v2/frame/g"

	v1 "todesk-server/api/user/v1"
	"todesk-server/internal/service"
)

type AuthController struct{}

func (c *AuthController) Register(ctx context.Context, req *v1.RegisterReq) (res *v1.RegisterRes, err error) {
	user, token, err := service.User.Register(ctx, req.Username, req.Password, req.Nickname)
	if err != nil {
		return nil, err
	}
	return &v1.RegisterRes{
		Token:    token,
		UserInfo: user,
	}, nil
}

func (c *AuthController) Login(ctx context.Context, req *v1.LoginReq) (res *v1.LoginRes, err error) {
	user, token, err := service.User.Login(ctx, req.Username, req.Password)
	if err != nil {
		return nil, err
	}
	return &v1.LoginRes{
		Token:    token,
		UserInfo: user,
	}, nil
}

func (c *AuthController) Logout(ctx context.Context, req *v1.LogoutReq) (res *v1.LogoutRes, err error) {
	r := g.RequestFromCtx(ctx)
	if r != nil {
		auth := r.GetHeader("Authorization")
		token := strings.TrimPrefix(auth, "Bearer ")
		if token != auth && token != "" {
			_ = service.User.Logout(ctx, token)
		}
	}
	return &v1.LogoutRes{}, nil
}

// ===== mApp =====

func (c *AuthController) MAppRegister(ctx context.Context, req *v1.MAppRegisterReq) (res *v1.MAppRegisterRes, err error) {
	user, token, err := service.User.Register(ctx, req.Username, req.Password, req.Nickname)
	if err != nil {
		return nil, err
	}
	return &v1.MAppRegisterRes{Token: token, UserInfo: user}, nil
}

func (c *AuthController) MAppLogin(ctx context.Context, req *v1.MAppLoginReq) (res *v1.MAppLoginRes, err error) {
	user, token, err := service.User.Login(ctx, req.Username, req.Password)
	if err != nil {
		return nil, err
	}
	return &v1.MAppLoginRes{Token: token, UserInfo: user}, nil
}

func (c *AuthController) MAppLogout(ctx context.Context, req *v1.MAppLogoutReq) (res *v1.MAppLogoutRes, err error) {
	r := g.RequestFromCtx(ctx)
	if r != nil {
		auth := r.GetHeader("Authorization")
		token := strings.TrimPrefix(auth, "Bearer ")
		if token != auth && token != "" {
			_ = service.User.Logout(ctx, token)
		}
	}
	return &v1.MAppLogoutRes{}, nil
}
