package log

import (
	"context"
	"encoding/json"

	v1 "todesk-server/api/log/v1"
	"todesk-server/internal/service"
)

type QueryController struct{}

func (c *QueryController) FeLogList(ctx context.Context, req *v1.FeLogListReq) (res *v1.FeLogListRes, err error) {
	list, total, err := service.Log.List(ctx, req.Page, req.PageSize, req.DeviceCode, req.StartTime, req.EndTime)
	if err != nil {
		return nil, err
	}

	items := make([]v1.FeLogListItem, 0, len(list))
	for _, l := range list {
		items = append(items, v1.FeLogListItem{
			LogId:      l.LogId,
			UserId:     l.UserId,
			DeviceCode: l.DeviceCode,
			Platform:   l.Platform,
			AppVersion: l.AppVersion,
			StartTime:  l.StartTime.Format("2006-01-02 15:04:05.000"),
			EndTime:    l.EndTime.Format("2006-01-02 15:04:05.000"),
			EntryCount: l.EntryCount,
			CreatedAt:  l.CreatedAt.Format("2006-01-02 15:04:05"),
		})
	}

	return &v1.FeLogListRes{List: items, Total: total}, nil
}

func (c *QueryController) FeLogDetail(ctx context.Context, req *v1.FeLogDetailReq) (res *v1.FeLogDetailRes, err error) {
	l, err := service.Log.Detail(ctx, req.LogId)
	if err != nil {
		return nil, err
	}
	return &v1.FeLogDetailRes{
		LogId:      l.LogId,
		UserId:     l.UserId,
		DeviceCode: l.DeviceCode,
		Platform:   l.Platform,
		AppVersion: l.AppVersion,
		StartTime:  l.StartTime.Format("2006-01-02 15:04:05.000"),
		EndTime:    l.EndTime.Format("2006-01-02 15:04:05.000"),
		EntryCount: l.EntryCount,
		CreatedAt:  l.CreatedAt.Format("2006-01-02 15:04:05"),
	}, nil
}

func (c *QueryController) FeLogEntries(ctx context.Context, req *v1.FeLogEntriesReq) (res *v1.FeLogEntriesRes, err error) {
	list, total, err := service.Log.Entries(ctx, req.LogId, req.Page, req.PageSize, req.Category, req.Level)
	if err != nil {
		return nil, err
	}

	items := make([]v1.FeLogEntryItem, 0, len(list))
	for _, e := range list {
		var detail json.RawMessage
		if e.Detail != "" {
			detail = json.RawMessage(e.Detail)
		}
		items = append(items, v1.FeLogEntryItem{
			Id:        e.Id,
			Timestamp: e.Timestamp.Format("2006-01-02 15:04:05.000"),
			Level:     int(e.Level),
			Category:  e.Category,
			Event:     e.Event,
			Detail:    detail,
		})
	}

	return &v1.FeLogEntriesRes{List: items, Total: total}, nil
}
