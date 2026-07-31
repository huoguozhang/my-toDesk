package service

import (
	"strings"

	"github.com/gogf/gf/v2/errors/gerror"
	"github.com/gogf/gf/v2/net/ghttp"

	"todesk-server/internal/consts"
)

// AuthMiddleware Token 鉴权中间件
func AuthMiddleware(r *ghttp.Request) {
	auth := r.GetHeader("Authorization")
	if auth == "" {
		r.SetError(gerror.NewCode(consts.CodeUnauthorized))
		return
	}

	token := strings.TrimPrefix(auth, "Bearer ")
	if token == auth {
		// 没有 Bearer 前缀
		r.SetError(gerror.NewCode(consts.CodeUnauthorized))
		return
	}

	userId, err := User.GetUserIdByToken(r.Context(), token)
	if err != nil || userId == 0 {
		r.SetError(gerror.NewCode(consts.CodeUnauthorized))
		return
	}

	// 把 userId 写入 context
	ctx := SetCtxUserId(r.Context(), userId)
	r.SetCtx(ctx)
	r.Middleware.Next()
}
