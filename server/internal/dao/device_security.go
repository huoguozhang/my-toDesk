package dao

import (
	"github.com/gogf/gf/v2/database/gdb"
	"github.com/gogf/gf/v2/frame/g"
)

var DeviceSecurity = &deviceSecurityDao{
	table: "device_security",
}

type deviceSecurityDao struct {
	table string
}

func (d *deviceSecurityDao) DB() gdb.DB {
	return g.DB()
}

func (d *deviceSecurityDao) Table() string {
	return d.table
}
