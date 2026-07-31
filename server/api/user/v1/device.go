package v1

import "github.com/gogf/gf/v2/frame/g"

// --- 注册设备 ---
type DeviceRegisterReq struct {
	g.Meta     `path:"/d-app/device/register" method:"POST" tags:"设备" summary:"注册设备码"`
	DeviceCode string `json:"deviceCode" v:"required|length:9,9#请输入设备码|设备码必须9位"`
	DeviceName string `json:"deviceName" v:"required#请输入设备名称"`
	Platform   string `json:"platform" v:"required#请输入平台"`
}
type DeviceRegisterRes struct{}

// --- 我的设备列表 ---
type DeviceListReq struct {
	g.Meta   `path:"/d-app/device/mine" method:"GET" tags:"设备" summary:"我的设备列表"`
	Page     int `json:"page" d:"1"`
	PageSize int `json:"pageSize" d:"20"`
}
type DeviceListRes struct {
	List  interface{} `json:"list"`
	Total int         `json:"total"`
}

// --- 删除设备 ---
type DeviceDeleteReq struct {
	g.Meta     `path:"/d-app/device/delete" method:"POST" tags:"设备" summary:"删除设备"`
	DeviceCode string `json:"deviceCode" v:"required#请输入设备码"`
}
type DeviceDeleteRes struct{}
