package entity

import "time"

type DeviceSecurity struct {
	Id               uint64    `json:"id"`
	DeviceCode       string    `json:"deviceCode"`
	EnableRandom     int       `json:"enableRandom"`    // 临时密码开关 1=开 0=关
	EnablePermanent  int       `json:"enablePermanent"` // 长期密码开关 1=开 0=关
	EnableConfirm    int       `json:"enableConfirm"`   // 授权连接开关 1=开 0=关
	RandomPassword   string    `json:"randomPassword"`
	RandomPasswordAt *time.Time `json:"randomPasswordAt"`
	PermanentPassword string   `json:"-"` // 明文,由 controller 按开关决定是否返回
	CreatedAt        time.Time `json:"createdAt"`
	UpdatedAt        time.Time `json:"updatedAt"`
}
