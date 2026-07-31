package v1

import "github.com/gogf/gf/v2/frame/g"

// --- 获取个人信息 ---
type ProfileReq struct {
	g.Meta `path:"/d-app/profile" method:"GET" tags:"用户" summary:"获取个人信息"`
}
type ProfileRes struct {
	UserInfo interface{} `json:"userInfo"`
}

// --- 修改资料 ---
type UpdateProfileReq struct {
	g.Meta   `path:"/d-app/profile" method:"PUT" tags:"用户" summary:"修改资料"`
	Nickname string `json:"nickname"`
	Avatar   string `json:"avatar"`
}
type UpdateProfileRes struct{}

// --- 修改密码 ---
type ChangePasswordReq struct {
	g.Meta      `path:"/d-app/change-password" method:"POST" tags:"用户" summary:"修改密码"`
	OldPassword string `json:"oldPassword" v:"required#请输入旧密码"`
	NewPassword string `json:"newPassword" v:"required|length:6,64#请输入新密码|新密码长度6-64"`
}
type ChangePasswordRes struct{}

// ===== mApp 路由 =====

type MAppProfileReq struct {
	g.Meta `path:"/m-app/profile" method:"GET" tags:"用户" summary:"获取个人信息(mApp)"`
}
type MAppProfileRes struct {
	UserInfo interface{} `json:"userInfo"`
}

type MAppUpdateProfileReq struct {
	g.Meta   `path:"/m-app/profile" method:"PUT" tags:"用户" summary:"修改资料(mApp)"`
	Nickname string `json:"nickname"`
	Avatar   string `json:"avatar"`
}
type MAppUpdateProfileRes struct{}

type MAppChangePasswordReq struct {
	g.Meta      `path:"/m-app/change-password" method:"POST" tags:"用户" summary:"修改密码(mApp)"`
	OldPassword string `json:"oldPassword" v:"required#请输入旧密码"`
	NewPassword string `json:"newPassword" v:"required|length:6,64#请输入新密码|新密码长度6-64"`
}
type MAppChangePasswordRes struct{}
