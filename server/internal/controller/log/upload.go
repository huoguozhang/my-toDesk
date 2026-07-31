package log

import (
	"context"
	"encoding/json"

	v1 "todesk-server/api/log/v1"
	"todesk-server/internal/service"
)

type UploadController struct{}

func (c *UploadController) DAppLogUpload(ctx context.Context, req *v1.DAppLogUploadReq) (res *v1.DAppLogUploadRes, err error) {
	userId := service.GetCtxUserId(ctx)
	entries := convertEntries(req.Entries)
	logId, err := service.Log.Upload(ctx, userId, req.DeviceCode, req.Platform, req.AppVersion, req.StartTime, req.EndTime, entries)
	if err != nil {
		return nil, err
	}
	return &v1.DAppLogUploadRes{LogId: logId}, nil
}

func (c *UploadController) MAppLogUpload(ctx context.Context, req *v1.MAppLogUploadReq) (res *v1.MAppLogUploadRes, err error) {
	userId := service.GetCtxUserId(ctx)
	entries := convertEntries(req.Entries)
	logId, err := service.Log.Upload(ctx, userId, req.DeviceCode, req.Platform, req.AppVersion, req.StartTime, req.EndTime, entries)
	if err != nil {
		return nil, err
	}
	return &v1.MAppLogUploadRes{LogId: logId}, nil
}

func convertEntries(entries []v1.LogEntry) []map[string]any {
	result := make([]map[string]any, 0, len(entries))
	for _, e := range entries {
		m := map[string]any{
			"timestamp": e.Timestamp,
			"level":     e.Level,
			"category":  e.Category,
			"event":     e.Event,
		}
		if e.Detail != nil {
			var detail any
			_ = json.Unmarshal(e.Detail, &detail)
			m["detail"] = detail
		}
		result = append(result, m)
	}
	return result
}
