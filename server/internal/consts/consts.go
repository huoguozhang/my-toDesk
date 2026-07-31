package consts

import "github.com/gogf/gf/v2/errors/gcode"

// 业务错误码
var (
	CodeUsernameTaken    = gcode.New(1001, "用户名已被注册", "")
	CodeInvalidLogin     = gcode.New(1002, "用户名或密码错误", "")
	CodeUnauthorized     = gcode.New(1003, "未登录或 token 已过期", "")
	CodeDeviceCodeExist  = gcode.New(1004, "设备码已存在", "")
	CodeOldPasswordWrong = gcode.New(1005, "旧密码错误", "")
	CodeOperationFailed  = gcode.New(1006, "操作异常", "")
	CodeDeviceNotFound   = gcode.New(1007, "设备不存在", "")
	CodeNotDeviceOwner   = gcode.New(1008, "非设备所有者", "")
	CodeLogUploadFailed  = gcode.New(1009, "日志上传失败", "")
)

// Token 过期时间（秒）= 7 天
const TokenExpireSeconds = 604800

// 连接防暴力穷举
const (
	ConnectMaxFailCount = 5   // 最大连续失败次数
	ConnectFreezeTTL    = 300 // 冻结时间（秒）= 5 分钟
)
