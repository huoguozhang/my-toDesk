package v1

import "github.com/gogf/gf/v2/frame/g"

// --- 查询安全设置 ---
type SecuritySettingReq struct {
	g.Meta     `path:"/d-app/security/setting" method:"GET" tags:"安全" summary:"查询安全设置"`
	DeviceCode string `json:"deviceCode" v:"required|length:9,9#请输入设备码|设备码必须9位"`
}
type SecuritySettingRes struct {
	EnableRandom     bool   `json:"enableRandom"`
	EnablePermanent  bool   `json:"enablePermanent"`
	EnableConfirm    bool   `json:"enableConfirm"`
	RandomPassword   string `json:"randomPassword,omitempty"`
	RandomExpiresIn  int    `json:"randomExpiresIn,omitempty"` // 剩余秒数
	PermanentPassword string `json:"permanentPassword,omitempty"` // 明文,仅开启长期密码时返回
	HasPermanent     bool   `json:"hasPermanent"`
}

// --- 设置安全开关(临时密码/长期密码/授权连接) ---
type SecurityFlagsReq struct {
	g.Meta          `path:"/d-app/security/flags" method:"POST" tags:"安全" summary:"设置安全开关"`
	DeviceCode      string `json:"deviceCode" v:"required|length:9,9#请输入设备码|设备码必须9位"`
	EnableRandom    bool   `json:"enableRandom"`
	EnablePermanent bool   `json:"enablePermanent"`
	EnableConfirm   bool   `json:"enableConfirm"`
}
type SecurityFlagsRes struct{}

// --- 设置永久密码 ---
type SecurityPermanentPasswordReq struct {
	g.Meta     `path:"/d-app/security/permanent-password" method:"POST" tags:"安全" summary:"设置永久密码"`
	DeviceCode string `json:"deviceCode" v:"required|length:9,9#请输入设备码|设备码必须9位"`
	Password   string `json:"password" v:"required|length:6,20#请输入密码|密码长度6-20位"`
}
type SecurityPermanentPasswordRes struct{}

// --- 刷新随机密码 ---
type SecurityRefreshRandomReq struct {
	g.Meta     `path:"/d-app/security/refresh-random" method:"POST" tags:"安全" summary:"刷新随机密码"`
	DeviceCode string `json:"deviceCode" v:"required|length:9,9#请输入设备码|设备码必须9位"`
}
type SecurityRefreshRandomRes struct {
	RandomPassword  string `json:"randomPassword"`
	RandomExpiresIn int    `json:"randomExpiresIn"`
}

// --- 获取当前随机密码 ---
type SecurityRandomPasswordReq struct {
	g.Meta     `path:"/d-app/security/random-password" method:"GET" tags:"安全" summary:"获取当前随机密码"`
	DeviceCode string `json:"deviceCode" v:"required|length:9,9#请输入设备码|设备码必须9位"`
}
type SecurityRandomPasswordRes struct {
	RandomPassword  string `json:"randomPassword"`
	RandomExpiresIn int    `json:"randomExpiresIn"`
}

// --- 密码验证（主控端调用）---
type SecurityVerifyReq struct {
	g.Meta          `path:"/d-app/security/verify" method:"POST" tags:"安全" summary:"验证连接密码"`
	TargetDeviceCode string `json:"targetDeviceCode" v:"required|length:9,9#请输入目标设备码|设备码必须9位"`
	Password         string `json:"password"`
	FromDeviceCode   string `json:"fromDeviceCode" v:"required#请输入来源设备码"`
}
type SecurityVerifyRes struct {
	Allowed   bool   `json:"allowed"`
	Reason    string `json:"reason,omitempty"`
	RequestId string `json:"requestId,omitempty"` // 无密码模式时返回，需等待被控端确认
}

// --- 无密码模式发起连接请求 ---
type SecurityRequestConnectReq struct {
	g.Meta          `path:"/d-app/security/request-connect" method:"POST" tags:"安全" summary:"无密码模式发起连接请求"`
	TargetDeviceCode string `json:"targetDeviceCode" v:"required|length:9,9#请输入目标设备码|设备码必须9位"`
	FromDeviceCode   string `json:"fromDeviceCode" v:"required#请输入来源设备码"`
}
type SecurityRequestConnectRes struct {
	RequestId string `json:"requestId"`
}
