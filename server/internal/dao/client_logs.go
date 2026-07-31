package dao

import (
	"github.com/gogf/gf/v2/database/gdb"
	"github.com/gogf/gf/v2/frame/g"
)

var ClientLogs = &clientLogsDao{
	table: "client_logs",
}

type clientLogsDao struct {
	table string
}

func (d *clientLogsDao) DB() gdb.DB {
	return g.DB()
}

func (d *clientLogsDao) Table() string {
	return d.table
}
