package entity

import "time"

type Devices struct {
	Id         uint64    `json:"id"`
	UserId     uint64    `json:"userId"`
	DeviceCode string    `json:"deviceCode"`
	DeviceName string    `json:"deviceName"`
	Platform   string    `json:"platform"`
	CreatedAt  time.Time `json:"createdAt"`
}
