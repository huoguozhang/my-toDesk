package dao

import (
	"github.com/gogf/gf/v2/database/gdb"
	"github.com/gogf/gf/v2/frame/g"
)

var ClientLogEntries = &clientLogEntriesDao{
	table: "client_log_entries",
}

type clientLogEntriesDao struct {
	table string
}

func (d *clientLogEntriesDao) DB() gdb.DB {
	return g.DB()
}

func (d *clientLogEntriesDao) Table() string {
	return d.table
}
