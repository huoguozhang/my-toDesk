package do

import "github.com/gogf/gf/v2/frame/g"

type Devices struct {
	g.Meta     `orm:"table:devices"`
	Id         interface{}
	UserId     interface{}
	DeviceCode interface{}
	DeviceName interface{}
	Platform   interface{}
	CreatedAt  interface{}
}
