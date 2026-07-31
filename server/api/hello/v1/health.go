package v1

import "github.com/gogf/gf/v2/frame/g"

type HealthReq struct {
	g.Meta `path:"/health" tags:"Health" method:"get" summary:"健康检查"`
}
type HealthRes struct {
	Status string `json:"status"`
}
