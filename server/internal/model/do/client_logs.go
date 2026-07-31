package do

import "github.com/gogf/gf/v2/frame/g"

type ClientLogs struct {
	g.Meta     `orm:"table:client_logs"`
	Id         interface{}
	LogId      interface{}
	UserId     interface{}
	DeviceCode interface{}
	Platform   interface{}
	AppVersion interface{}
	StartTime  interface{}
	EndTime    interface{}
	EntryCount interface{}
	CreatedAt  interface{}
}
