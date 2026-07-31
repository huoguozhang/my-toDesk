package dao

import (
	"github.com/gogf/gf/v2/database/gdb"
	"github.com/gogf/gf/v2/frame/g"
)

var Blacklist = &blacklistDao{
	table: "blacklist",
}

type blacklistDao struct {
	table string
}

func (d *blacklistDao) DB() gdb.DB {
	return g.DB()
}

func (d *blacklistDao) Table() string {
	return d.table
}
