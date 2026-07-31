package entity

import "time"

type ClientLogs struct {
	Id         uint64    `json:"id"`
	LogId      string    `json:"logId"`
	UserId     uint64    `json:"userId"`
	DeviceCode string    `json:"deviceCode"`
	Platform   string    `json:"platform"`
	AppVersion string    `json:"appVersion"`
	StartTime  time.Time `json:"startTime"`
	EndTime    time.Time `json:"endTime"`
	EntryCount uint      `json:"entryCount"`
	CreatedAt  time.Time `json:"createdAt"`
}
