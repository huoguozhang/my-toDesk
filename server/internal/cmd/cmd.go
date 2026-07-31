package cmd

import (
	"context"
	"fmt"

	"github.com/gogf/gf/v2/database/gdb"
	"github.com/gogf/gf/v2/frame/g"
	"github.com/gogf/gf/v2/net/ghttp"
	"github.com/gogf/gf/v2/os/gcmd"
	"github.com/gogf/gf/v2/os/genv"

	"todesk-server/internal/controller/hello"
	logCtrl "todesk-server/internal/controller/log"
	"todesk-server/internal/controller/signaling"
	"todesk-server/internal/controller/user"
	"todesk-server/internal/service"
)

var (
	Main = gcmd.Command{
		Name:  "main",
		Usage: "main",
		Brief: "start http server",
		Func: func(ctx context.Context, parser *gcmd.Parser) (err error) {
			// 数据库配置由 .env 环境变量驱动
			gdb.SetConfig(gdb.Config{
				"default": gdb.ConfigGroup{
					gdb.ConfigNode{
						Type: genv.Get("DB_TYPE", "mysql").String(),
						Link: fmt.Sprintf(
							"%s:%s:%s@tcp(%s:%s)/%s?charset=utf8mb4&parseTime=true&loc=Local",
							genv.Get("DB_TYPE", "mysql").String(),
							genv.Get("DB_USER", "root").String(),
							genv.Get("DB_PASSWORD").String(),
							genv.Get("DB_HOST", "127.0.0.1").String(),
							genv.Get("DB_PORT", "3306").String(),
							genv.Get("DB_NAME").String(),
						),
					},
				},
			})

			s := g.Server()

			// 公开路由（无需鉴权）
			s.Group("/", func(group *ghttp.RouterGroup) {
				group.Middleware(ghttp.MiddlewareHandlerResponse)
				group.Bind(
					hello.NewV1(),
					&user.AuthController{},
				)
			})

			// 需鉴权路由
			s.Group("/", func(group *ghttp.RouterGroup) {
				group.Middleware(ghttp.MiddlewareHandlerResponse)
				group.Middleware(service.AuthMiddleware)
				group.Bind(
					&user.ProfileController{},
					&user.DeviceController{},
					&user.SecurityController{},
					&user.BlacklistController{},
					&logCtrl.UploadController{},
				)
			})

			// 后台管理路由（暂不鉴权）
			s.Group("/", func(group *ghttp.RouterGroup) {
				group.Middleware(ghttp.MiddlewareHandlerResponse)
				group.Bind(
					&logCtrl.QueryController{},
				)
			})

			// WebSocket 端点单独注册，不能放进 MiddlewareHandlerResponse 的 group
			s.BindHandler("/m-app/echo", signaling.Echo)
			s.BindHandler("/d-app/signal", signaling.DeskSignal)
			s.BindHandler("/m-app/signal", signaling.ControlSignal)
			s.BindHandler("/d-web/signal", signaling.ControlSignal)
			s.Run()
			return nil
		},
	}
)
