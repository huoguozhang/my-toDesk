package dao

import (
	"github.com/gogf/gf/v2/database/gdb"
	"github.com/gogf/gf/v2/frame/g"
)

var Users = &usersDao{
	table: "users",
}

type usersDao struct {
	table string
}

func (d *usersDao) DB() gdb.DB {
	return g.DB()
}

func (d *usersDao) Table() string {
	return d.table
}
