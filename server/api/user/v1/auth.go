package v1

import "github.com/gogf/gf/v2/frame/g"

// --- 注册 ---
type RegisterReq struct {
	g.Meta   `path:"/d-app/register" method:"POST" tags:"用户" summary:"注册"`
	Username string `json:"username" v:"required|length:3,32#请输入用户名|用户名长度3-32"`
	Password string `json:"password" v:"required|length:6,64#请输入密码|密码长度6-64"`
	Nickname string `json:"nickname"`
}
type RegisterRes struct {
	Token    string      `json:"token"`
	UserInfo interface{} `json:"userInfo"`
}

// --- 登录 ---
type LoginReq struct {
	g.Meta   `path:"/d-app/login" method:"POST" tags:"用户" summary:"登录"`
	Username string `json:"username" v:"required#请输入用户名"`
	Password string `json:"password" v:"required#请输入密码"`
}
type LoginRes struct {
	Token    string      `json:"token"`
	UserInfo interface{} `json:"userInfo"`
}

// --- 登出 ---
type LogoutReq struct {
	g.Meta `path:"/d-app/logout" method:"POST" tags:"用户" summary:"登出"`
}
type LogoutRes struct{}

// ===== mApp 路由 =====

type MAppRegisterReq struct {
	g.Meta   `path:"/m-app/register" method:"POST" tags:"用户" summary:"注册(mApp)"`
	Username string `json:"username" v:"required|length:3,32#请输入用户名|用户名长度3-32"`
	Password string `json:"password" v:"required|length:6,64#请输入密码|密码长度6-64"`
	Nickname string `json:"nickname"`
}
type MAppRegisterRes struct {
	Token    string      `json:"token"`
	UserInfo interface{} `json:"userInfo"`
}

type MAppLoginReq struct {
	g.Meta   `path:"/m-app/login" method:"POST" tags:"用户" summary:"登录(mApp)"`
	Username string `json:"username" v:"required#请输入用户名"`
	Password string `json:"password" v:"required#请输入密码"`
}
type MAppLoginRes struct {
	Token    string      `json:"token"`
	UserInfo interface{} `json:"userInfo"`
}

type MAppLogoutReq struct {
	g.Meta `path:"/m-app/logout" method:"POST" tags:"用户" summary:"登出(mApp)"`
}
type MAppLogoutRes struct{}
