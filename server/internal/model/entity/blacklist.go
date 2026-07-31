package entity

import "time"

type Blacklist struct {
	Id              uint64    `json:"id"`
	OwnerDeviceCode string    `json:"ownerDeviceCode"`
	BlockType       int       `json:"blockType"` // 1=按用户 2=按设备
	BlockUserId     uint64    `json:"blockUserId"`
	BlockDeviceCode string    `json:"blockDeviceCode"`
	CreatedAt       time.Time `json:"createdAt"`
}
