package main

import (
	"github.com/gogf/gf/v2/os/gctx"
	"github.com/joho/godotenv"

	_ "github.com/gogf/gf/contrib/drivers/mysql/v2"
	_ "github.com/gogf/gf/contrib/nosql/redis/v2"

	"todesk-server/internal/cmd"
)

func main() {
	// 启动时加载 .env 到环境变量（文件不存在时忽略）
	_ = godotenv.Load()

	cmd.Main.Run(gctx.GetInitCtx())
}
