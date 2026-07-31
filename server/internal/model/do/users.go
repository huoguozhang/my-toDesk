package do

import "github.com/gogf/gf/v2/frame/g"

type Users struct {
	g.Meta       `orm:"table:users"`
	Id           interface{}
	Username     interface{}
	PasswordHash interface{}
	Salt         interface{}
	Nickname     interface{}
	Avatar       interface{}
	CreatedAt    interface{}
	UpdatedAt    interface{}
}
