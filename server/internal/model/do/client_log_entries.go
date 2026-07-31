package do

import "github.com/gogf/gf/v2/frame/g"

type ClientLogEntries struct {
	g.Meta    `orm:"table:client_log_entries"`
	Id        interface{}
	LogId     interface{}
	Timestamp interface{}
	Level     interface{}
	Category  interface{}
	Event     interface{}
	Detail    interface{}
}
