package signaling

import (
	"fmt"
	"time"

	"github.com/gogf/gf/v2/frame/g"
	"github.com/gogf/gf/v2/os/gctx"

	"todesk-server/internal/consts"
)

// rateLimitEnabled 控制是否启用频率限制，测试时可设为 false 跳过 Redis 依赖
var rateLimitEnabled = true

// Redis key 格式：
//   connect_fail:dev:{fromDeviceCode}  — 按攻击者设备维度
//   connect_fail:user:{fromUserId}     — 按攻击者账号维度
// 值类型: Sorted Set, score=失败时间戳(秒), member=时间戳(纳秒确保唯一)

func failKeyByDevice(fromCode string) string {
	return fmt.Sprintf("connect_fail:dev:%s", fromCode)
}

func failKeyByUser(userId uint64) string {
	return fmt.Sprintf("connect_fail:user:%d", userId)
}

// checkFrozen 检查发起方是否被冻结
// 两个维度任一达到 5 次即冻结
// 返回: isFrozen, retryAfter(最早解冻的剩余秒数)
func checkFrozen(fromCode string, fromUserId uint64) (bool, int64) {
	if !rateLimitEnabled {
		return false, 0
	}
	ctx := gctx.New()
	now := time.Now().Unix()
	windowStart := now - int64(consts.ConnectFreezeTTL)

	frozen := false
	var retryAfter int64

	// 检查设备维度
	if fromCode != "" {
		key := failKeyByDevice(fromCode)
		// 清除 5 分钟之前的记录
		_, _ = g.Redis().Do(ctx, "ZREMRANGEBYSCORE", key, "-inf", windowStart)
		count, _ := g.Redis().ZCard(ctx, key)
		if count >= int64(consts.ConnectMaxFailCount) {
			frozen = true
			// 获取最早一条记录的时间，计算何时解冻
			retryAfter = calcRetryAfter(key, now)
		}
	}

	// 检查账号维度
	if fromUserId > 0 {
		key := failKeyByUser(fromUserId)
		_, _ = g.Redis().Do(ctx, "ZREMRANGEBYSCORE", key, "-inf", windowStart)
		count, _ := g.Redis().ZCard(ctx, key)
		if count >= int64(consts.ConnectMaxFailCount) {
			frozen = true
			ra := calcRetryAfter(key, now)
			if retryAfter == 0 || ra < retryAfter {
				retryAfter = ra
			}
		}
	}

	return frozen, retryAfter
}

// calcRetryAfter 计算最早一条记录过期（滑出窗口）还需多少秒
func calcRetryAfter(key string, now int64) int64 {
	// 取 score 最小的那条记录（最早的失败）
	vals, err := g.Redis().Do(gctx.New(), "ZRANGEBYSCORE", key, "-inf", "+inf", "WITHSCORES", "LIMIT", 0, 1)
	if err != nil || vals.IsNil() || vals.IsEmpty() {
		return int64(consts.ConnectFreezeTTL)
	}
	slice := vals.Interfaces()
	if len(slice) < 2 {
		return int64(consts.ConnectFreezeTTL)
	}
	// slice[1] 是 score（最早失败的时间戳）
	earliest := fmt.Sprintf("%v", slice[1])
	var earliestTs int64
	fmt.Sscanf(earliest, "%d", &earliestTs)
	// 该记录将在 earliestTs + FreezeTTL 时滑出窗口
	expireAt := earliestTs + int64(consts.ConnectFreezeTTL)
	remaining := expireAt - now
	if remaining <= 0 {
		return 1
	}
	return remaining
}

// recordFail 记录一次失败
func recordFail(fromCode string, fromUserId uint64) {
	if !rateLimitEnabled {
		return
	}
	ctx := gctx.New()
	now := time.Now().Unix()
	member := fmt.Sprintf("%d", time.Now().UnixNano()) // 纳秒确保唯一

	if fromCode != "" {
		key := failKeyByDevice(fromCode)
		_, _ = g.Redis().Do(ctx, "ZADD", key, now, member)
		_, _ = g.Redis().Expire(ctx, key, consts.ConnectFreezeTTL+10) // TTL 略大于窗口，自动回收
	}

	if fromUserId > 0 {
		key := failKeyByUser(fromUserId)
		_, _ = g.Redis().Do(ctx, "ZADD", key, now, member)
		_, _ = g.Redis().Expire(ctx, key, consts.ConnectFreezeTTL+10)
	}
}

// resetFail 连接成功时清除失败记录
func resetFail(fromCode string, fromUserId uint64) {
	if !rateLimitEnabled {
		return
	}
	ctx := gctx.New()
	if fromCode != "" {
		_, _ = g.Redis().Del(ctx, failKeyByDevice(fromCode))
	}
	if fromUserId > 0 {
		_, _ = g.Redis().Del(ctx, failKeyByUser(fromUserId))
	}
}
