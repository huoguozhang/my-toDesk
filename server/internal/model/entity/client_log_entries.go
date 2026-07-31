package entity

import "time"

type ClientLogEntries struct {
	Id        uint64    `json:"id"`
	LogId     string    `json:"logId"`
	Timestamp time.Time `json:"timestamp"`
	Level     uint8     `json:"level"`
	Category  string    `json:"category"`
	Event     string    `json:"event"`
	Detail    string    `json:"detail"`
}
