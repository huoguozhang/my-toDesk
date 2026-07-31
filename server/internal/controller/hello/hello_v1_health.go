package hello

import (
	"context"

	v1 "todesk-server/api/hello/v1"
)

func (c *ControllerV1) Health(ctx context.Context, req *v1.HealthReq) (res *v1.HealthRes, err error) {
	res = &v1.HealthRes{Status: "ok"}
	return
}
