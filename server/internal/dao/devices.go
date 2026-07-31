package dao

import (
	"github.com/gogf/gf/v2/database/gdb"
	"github.com/gogf/gf/v2/frame/g"
)

var Devices = &devicesDao{
	table: "devices",
}

type devicesDao struct {
	table string
}

func (d *devicesDao) DB() gdb.DB {
	return g.DB()
}

func (d *devicesDao) Table() string {
	return d.table
}
