package v1

import (
	"encoding/json"

	"github.com/gogf/gf/v2/frame/g"
)

// --- 日志条目子结构 ---
type LogEntry struct {
	Timestamp string          `json:"timestamp" v:"required#请输入时间戳"`
	Level     int             `json:"level" v:"required|between:0,3#请输入日志级别|级别范围0-3"`
	Category  string          `json:"category" v:"required#请输入分类"`
	Event     string          `json:"event" v:"required#请输入事件"`
	Detail    json.RawMessage `json:"detail"`
}

// --- deskApp 上传日志 ---
type DAppLogUploadReq struct {
	g.Meta     `path:"/d-app/log/upload" method:"POST" tags:"日志" summary:"桌面端上传日志"`
	DeviceCode string     `json:"deviceCode" v:"required#请输入设备码"`
	Platform   string     `json:"platform" v:"required#请输入平台"`
	AppVersion string     `json:"appVersion"`
	StartTime  string     `json:"startTime" v:"required#请输入开始时间"`
	EndTime    string     `json:"endTime" v:"required#请输入结束时间"`
	Entries    []LogEntry `json:"entries" v:"required#请输入日志条目"`
}
type DAppLogUploadRes struct {
	LogId string `json:"logId"`
}

// --- mApp 上传日志 ---
type MAppLogUploadReq struct {
	g.Meta     `path:"/m-app/log/upload" method:"POST" tags:"日志" summary:"手机端上传日志"`
	DeviceCode string     `json:"deviceCode" v:"required#请输入设备码"`
	Platform   string     `json:"platform" v:"required#请输入平台"`
	AppVersion string     `json:"appVersion"`
	StartTime  string     `json:"startTime" v:"required#请输入开始时间"`
	EndTime    string     `json:"endTime" v:"required#请输入结束时间"`
	Entries    []LogEntry `json:"entries" v:"required#请输入日志条目"`
}
type MAppLogUploadRes struct {
	LogId string `json:"logId"`
}

// --- 后台: 日志批次列表 ---
type FeLogListReq struct {
	g.Meta     `path:"/fe/log/list" method:"GET" tags:"日志管理" summary:"日志批次列表"`
	Page       int    `json:"page" d:"1" v:"min:1#页码最小为1"`
	PageSize   int    `json:"pageSize" d:"20" v:"max:100#每页最多100条"`
	DeviceCode string `json:"deviceCode"`
	StartTime  string `json:"startTime"`
	EndTime    string `json:"endTime"`
}
type FeLogListRes struct {
	List  []FeLogListItem `json:"list"`
	Total int             `json:"total"`
}
type FeLogListItem struct {
	LogId      string `json:"logId"`
	UserId     uint64 `json:"userId"`
	DeviceCode string `json:"deviceCode"`
	Platform   string `json:"platform"`
	AppVersion string `json:"appVersion"`
	StartTime  string `json:"startTime"`
	EndTime    string `json:"endTime"`
	EntryCount uint   `json:"entryCount"`
	CreatedAt  string `json:"createdAt"`
}

// --- 后台: 日志批次详情 ---
type FeLogDetailReq struct {
	g.Meta `path:"/fe/log/detail" method:"GET" tags:"日志管理" summary:"日志批次详情"`
	LogId  string `json:"logId" v:"required#请输入logId"`
}
type FeLogDetailRes struct {
	LogId      string `json:"logId"`
	UserId     uint64 `json:"userId"`
	DeviceCode string `json:"deviceCode"`
	Platform   string `json:"platform"`
	AppVersion string `json:"appVersion"`
	StartTime  string `json:"startTime"`
	EndTime    string `json:"endTime"`
	EntryCount uint   `json:"entryCount"`
	CreatedAt  string `json:"createdAt"`
}

// --- 后台: 日志条目列表 ---
type FeLogEntriesReq struct {
	g.Meta   `path:"/fe/log/entries" method:"GET" tags:"日志管理" summary:"日志条目列表"`
	LogId    string `json:"logId" v:"required#请输入logId"`
	Page     int    `json:"page" d:"1" v:"min:1#页码最小为1"`
	PageSize int    `json:"pageSize" d:"20" v:"max:100#每页最多100条"`
	Category string `json:"category"`
	Level    int    `json:"level" d:"-1"`
}
type FeLogEntriesRes struct {
	List  []FeLogEntryItem `json:"list"`
	Total int              `json:"total"`
}
type FeLogEntryItem struct {
	Id        uint64          `json:"id"`
	Timestamp string          `json:"timestamp"`
	Level     int             `json:"level"`
	Category  string          `json:"category"`
	Event     string          `json:"event"`
	Detail    json.RawMessage `json:"detail"`
}
