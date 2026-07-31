package service

import (
	"context"
	"encoding/json"
	"math/rand/v2"

	"github.com/gogf/gf/v2/errors/gerror"
	"github.com/gogf/gf/v2/frame/g"

	"todesk-server/internal/consts"
	"todesk-server/internal/dao"
	"todesk-server/internal/model/entity"
)

var Log = &logService{}

type logService struct{}

// generateLogId 生成8位随机字母数字
func (s *logService) generateLogId() string {
	const charset = "abcdefghijklmnopqrstuvwxyz0123456789"
	b := make([]byte, 8)
	for i := range b {
		b[i] = charset[rand.IntN(len(charset))]
	}
	return string(b)
}

// Upload 上传日志批次
func (s *logService) Upload(ctx context.Context, userId uint64, deviceCode, platform, appVersion, startTime, endTime string, entries []map[string]any) (string, error) {
	// 生成唯一 logId（碰撞重试）
	var logId string
	for range 5 {
		candidate := s.generateLogId()
		count, err := dao.ClientLogs.DB().Model(dao.ClientLogs.Table()).Ctx(ctx).Where("log_id", candidate).Count()
		if err != nil {
			return "", gerror.NewCode(consts.CodeLogUploadFailed)
		}
		if count == 0 {
			logId = candidate
			break
		}
	}
	if logId == "" {
		return "", gerror.NewCode(consts.CodeLogUploadFailed)
	}

	// 插入批次记录
	_, err := dao.ClientLogs.DB().Model(dao.ClientLogs.Table()).Ctx(ctx).Data(g.Map{
		"log_id":      logId,
		"user_id":     userId,
		"device_code": deviceCode,
		"platform":    platform,
		"app_version": appVersion,
		"start_time":  startTime,
		"end_time":    endTime,
		"entry_count": len(entries),
	}).Insert()
	if err != nil {
		return "", gerror.NewCode(consts.CodeLogUploadFailed)
	}

	// 批量插入日志条目
	if len(entries) > 0 {
		var rows []g.Map
		for _, e := range entries {
			var detailStr any
			if d, ok := e["detail"]; ok && d != nil {
				bs, _ := json.Marshal(d)
				detailStr = string(bs)
			}
			rows = append(rows, g.Map{
				"log_id":    logId,
				"timestamp": e["timestamp"],
				"level":     e["level"],
				"category":  e["category"],
				"event":     e["event"],
				"detail":    detailStr,
			})
		}
		_, err = dao.ClientLogEntries.DB().Model(dao.ClientLogEntries.Table()).Ctx(ctx).Data(rows).Insert()
		if err != nil {
			return "", gerror.NewCode(consts.CodeLogUploadFailed)
		}
	}

	return logId, nil
}

// List 分页查询日志批次
func (s *logService) List(ctx context.Context, page, pageSize int, deviceCode, startTime, endTime string) ([]entity.ClientLogs, int, error) {
	if page < 1 {
		page = 1
	}
	if pageSize < 1 {
		pageSize = 20
	}

	model := dao.ClientLogs.DB().Model(dao.ClientLogs.Table()).Ctx(ctx)
	if deviceCode != "" {
		model = model.Where("device_code", deviceCode)
	}
	if startTime != "" {
		model = model.WhereGTE("start_time", startTime)
	}
	if endTime != "" {
		model = model.WhereLTE("end_time", endTime)
	}

	total, err := model.Count()
	if err != nil {
		return nil, 0, gerror.NewCode(consts.CodeOperationFailed)
	}

	var list []entity.ClientLogs
	err = model.Page(page, pageSize).OrderDesc("created_at").Scan(&list)
	if err != nil {
		return nil, 0, gerror.NewCode(consts.CodeOperationFailed)
	}

	return list, total, nil
}

// Detail 按 logId 查批次详情
func (s *logService) Detail(ctx context.Context, logId string) (*entity.ClientLogs, error) {
	var log entity.ClientLogs
	err := dao.ClientLogs.DB().Model(dao.ClientLogs.Table()).Ctx(ctx).Where("log_id", logId).Scan(&log)
	if err != nil {
		return nil, gerror.NewCode(consts.CodeOperationFailed)
	}
	return &log, nil
}

// Entries 按 logId 分页查询日志条目
func (s *logService) Entries(ctx context.Context, logId string, page, pageSize int, category string, level int) ([]entity.ClientLogEntries, int, error) {
	if page < 1 {
		page = 1
	}
	if pageSize < 1 {
		pageSize = 20
	}

	model := dao.ClientLogEntries.DB().Model(dao.ClientLogEntries.Table()).Ctx(ctx).Where("log_id", logId)
	if category != "" {
		model = model.Where("category", category)
	}
	if level >= 0 {
		model = model.Where("level", level)
	}

	total, err := model.Count()
	if err != nil {
		return nil, 0, gerror.NewCode(consts.CodeOperationFailed)
	}

	var list []entity.ClientLogEntries
	err = model.Page(page, pageSize).OrderAsc("timestamp").Scan(&list)
	if err != nil {
		return nil, 0, gerror.NewCode(consts.CodeOperationFailed)
	}

	return list, total, nil
}

