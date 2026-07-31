package signaling

import (
	"context"
	"encoding/json"
	"net/http"

	"github.com/gogf/gf/v2/frame/g"
	"github.com/gogf/gf/v2/net/ghttp"
	"github.com/gorilla/websocket"
)

var upgrader = websocket.Upgrader{
	CheckOrigin: func(r *http.Request) bool { return true },
}

// Signal 消息结构（所有信令消息统一格式）
//
// 被控端 → server → 主控端：
//   answer:    {type:"answer", sessionId, sdp}
//   candidate: {type:"candidate", sessionId, candidate}
//   connect_response: {type:"connect_response", fromDeviceCode, action, reason}
//
// 主控端 → server → 被控端：
//   offer:     {type:"offer", sessionId, from(deviceId), sdp, code(连接码)}
//   candidate: {type:"candidate", sessionId, to(deviceId), candidate}
//   bye:       {type:"bye", sessionId}
//   connect_request: {type:"connect_request", targetDeviceCode, fromDeviceCode, password}
//
// server → 主控端：
//   connect_result: {type:"connect_result", allowed, reason, action}
type Signal struct {
	Type      string          `json:"type"`
	SessionID string          `json:"sessionId,omitempty"`
	From      string          `json:"from,omitempty"`
	To        string          `json:"to,omitempty"`
	Code      string          `json:"code,omitempty"`
	SDP       string          `json:"sdp,omitempty"`
	Candidate json.RawMessage `json:"candidate,omitempty"`
	// 连接请求相关字段
	TargetDeviceCode string `json:"targetDeviceCode,omitempty"`
	FromDeviceCode   string `json:"fromDeviceCode,omitempty"`
	FromNickname     string `json:"fromNickname,omitempty"`
	FromUserId       uint64 `json:"fromUserId,omitempty"`
	Password         string `json:"password,omitempty"`
	Action           string `json:"action,omitempty"`  // accept|reject|block
	Reason           string `json:"reason,omitempty"`
	Allowed          bool   `json:"allowed,omitempty"`
}

// Echo 保留原有回声端点，用于基础连通性测试
func Echo(r *ghttp.Request) {
	conn, err := upgrader.Upgrade(r.Response.RawWriter(), r.Request, nil)
	if err != nil {
		return
	}
	defer conn.Close()
	for {
		msgType, msg, err := conn.ReadMessage()
		if err != nil {
			break
		}
		if err = conn.WriteMessage(msgType, msg); err != nil {
			break
		}
	}
}

// DeskSignal 被控端（deskApp）信令端点 /d-app/signal
//
// 连接时携带 query 参数：deviceId、code
// 连接后等待主控端发来的 offer，收到后转发给对应被控端
func DeskSignal(r *ghttp.Request) {
	deviceID := r.Get("deviceId").String()
	code := r.Get("code").String()
	g.Log().Infof(r.Context(), "[DeskSignal] new connection, deviceId=%s, code=%s", deviceID, code)
	if deviceID == "" || code == "" {
		g.Log().Warning(r.Context(), "[DeskSignal] missing deviceId or code, rejecting")
		r.Response.WriteStatus(http.StatusBadRequest, "missing deviceId or code")
		return
	}

	conn, err := upgrader.Upgrade(r.Response.RawWriter(), r.Request, nil)
	if err != nil {
		g.Log().Errorf(r.Context(), "[DeskSignal] upgrade failed: %v", err)
		return
	}

	client := &Client{
		DeviceID: deviceID,
		Code:     code,
		Conn:     conn,
	}
	hub.Register(client)
	defer hub.Unregister(client)
	defer conn.Close()

	g.Log().Infof(r.Context(), "[DeskSignal] registered to hub, deviceId=%s, code=%s", deviceID, code)

	for {
		_, raw, err := conn.ReadMessage()
		if err != nil {
			g.Log().Infof(r.Context(), "[DeskSignal] connection closed, deviceId=%s, err=%v", deviceID, err)
			break
		}
		var sig Signal
		if err := json.Unmarshal(raw, &sig); err != nil {
			g.Log().Warningf(r.Context(), "[DeskSignal] invalid JSON: %s", string(raw))
			continue
		}
		sig.From = deviceID
		g.Log().Infof(r.Context(), "[DeskSignal] received type=%s from=%s", sig.Type, deviceID)
		handleDeskMessage(client, &sig)
	}
}

// ControlSignal 主控端信令端点 /m-app/signal（或 /d-web/signal）
//
// 主控端通过连接码找到被控端，发送 offer/candidate/bye/connect_request
func ControlSignal(r *ghttp.Request) {
	deviceID := r.Get("deviceId").String()
	g.Log().Infof(r.Context(), "[ControlSignal] new connection, deviceId=%s", deviceID)

	conn, err := upgrader.Upgrade(r.Response.RawWriter(), r.Request, nil)
	if err != nil {
		g.Log().Errorf(r.Context(), "[ControlSignal] upgrade failed: %v", err)
		return
	}

	// 主控端也注册到 hub（用 deviceId 索引），以便被控端回传 connect_result 时能找到
	client := &Client{
		DeviceID: deviceID,
		Code:     deviceID, // 主控端用 deviceId 作为 code，方便 FindByCode 查找
		Conn:     conn,
	}
	hub.Register(client)
	defer hub.Unregister(client)
	defer conn.Close()

	g.Log().Infof(r.Context(), "[ControlSignal] registered to hub, deviceId=%s", deviceID)

	for {
		_, raw, err := conn.ReadMessage()
		if err != nil {
			g.Log().Infof(r.Context(), "[ControlSignal] connection closed, deviceId=%s, err=%v", deviceID, err)
			break
		}
		var sig Signal
		if err := json.Unmarshal(raw, &sig); err != nil {
			g.Log().Warningf(r.Context(), "[ControlSignal] invalid JSON: %s", string(raw))
			continue
		}
		sig.From = deviceID
		g.Log().Infof(r.Context(), "[ControlSignal] received type=%s from=%s", sig.Type, deviceID)
		handleControlMessage(conn, &sig)
	}
}

// handleDeskMessage 处理被控端发来的消息（answer / candidate / connect_response）
func handleDeskMessage(client *Client, sig *Signal) {
	switch sig.Type {
	case "connect_response":
		// 被控端回复连接请求 → 转发给主控端
		handleConnectResponse(client, sig)
	default:
		// answer 和 candidate 需要转发给对应的主控端
		if sig.To != "" {
			if target, ok := hub.FindByDeviceID(sig.To); ok {
				data, _ := json.Marshal(sig)
				target.Write(data)
			} else if target, ok := hub.FindByCode(sig.To); ok {
				// fallback: 按连接码查找
				data, _ := json.Marshal(sig)
				target.Write(data)
			} else {
				g.Log().Warningf(context.TODO(), "[handleDeskMessage] target not found: to=%s, type=%s", sig.To, sig.Type)
			}
		} else {
			g.Log().Warningf(context.TODO(), "[handleDeskMessage] missing 'to' field: type=%s, from=%s", sig.Type, sig.From)
		}
	}
}

// handleControlMessage 处理主控端发来的消息（offer / candidate / bye / connect_request）
func handleControlMessage(conn *websocket.Conn, sig *Signal) {
	switch sig.Type {
	case "connect_request":
		// 主控端发起连接请求 → 按 targetDeviceCode 找到被控端 → 转发
		handleConnectRequest(conn, sig)
	case "offer":
		// 根据连接码找到被控端，转发 offer
		if target, ok := hub.FindByCode(sig.Code); ok {
			data, _ := json.Marshal(sig)
			target.Write(data)
		} else {
			errMsg, _ := json.Marshal(map[string]string{
				"type":    "error",
				"message": "device not found or offline",
				"code":    sig.Code,
			})
			_ = conn.WriteMessage(websocket.TextMessage, errMsg)
		}
	case "candidate", "bye":
		if sig.To != "" {
			if target, ok := hub.FindByDeviceID(sig.To); ok {
				data, _ := json.Marshal(sig)
				target.Write(data)
			} else if target, ok := hub.FindByCode(sig.To); ok {
				// fallback: 主控端用连接码作为 to，按 code 查找被控端
				data, _ := json.Marshal(sig)
				target.Write(data)
			} else {
				g.Log().Warningf(context.TODO(), "[handleControlMessage] target not found: to=%s, type=%s", sig.To, sig.Type)
			}
		}
	}
}

// handleConnectRequest 主控端发起连接请求，转发给被控端
func handleConnectRequest(conn *websocket.Conn, sig *Signal) {
	if sig.TargetDeviceCode == "" {
		g.Log().Warning(context.TODO(), "[handleConnectRequest] missing targetDeviceCode")
		errMsg, _ := json.Marshal(map[string]any{
			"type":    "connect_result",
			"allowed": false,
			"reason":  "missing targetDeviceCode",
		})
		_ = conn.WriteMessage(websocket.TextMessage, errMsg)
		return
	}

	ctx := context.TODO()
	g.Log().Infof(ctx, "[handleConnectRequest] from=%s target=%s", sig.FromDeviceCode, sig.TargetDeviceCode)

	// 防暴力穷举：检查发起方是否被冻结（设备维度 + 账号维度）
	if frozen, retryAfter := checkFrozen(sig.FromDeviceCode, sig.FromUserId); frozen {
		g.Log().Infof(ctx, "[handleConnectRequest] frozen, from=%s", sig.FromDeviceCode)
		errMsg, _ := json.Marshal(map[string]any{
			"type":       "connect_result",
			"allowed":    false,
			"reason":     "frozen",
			"retryAfter": retryAfter,
		})
		_ = conn.WriteMessage(websocket.TextMessage, errMsg)
		return
	}

	// 按 code 找到被控端
	target, ok := hub.FindByCode(sig.TargetDeviceCode)
	if !ok {
		// 被控端不在线，记录失败（防止穷举设备码）
		g.Log().Infof(ctx, "[handleConnectRequest] target offline, code=%s", sig.TargetDeviceCode)
		recordFail(sig.FromDeviceCode, sig.FromUserId)
		errMsg, _ := json.Marshal(map[string]any{
			"type":    "connect_result",
			"allowed": false,
			"reason":  "offline",
		})
		_ = conn.WriteMessage(websocket.TextMessage, errMsg)
		return
	}

	// 转发给被控端（保留 password 让被控端本地验证）
	g.Log().Infof(ctx, "[handleConnectRequest] forwarding to target deviceId=%s", target.DeviceID)
	data, _ := json.Marshal(sig)
	target.Write(data)
}

// handleConnectResponse 被控端回复连接请求 → 转发为 connect_result 给主控端
func handleConnectResponse(_ *Client, sig *Signal) {
	ctx := context.TODO()
	if sig.FromDeviceCode == "" || sig.Action == "" {
		g.Log().Warning(ctx, "[handleConnectResponse] missing fromDeviceCode or action")
		return
	}

	g.Log().Infof(ctx, "[handleConnectResponse] from=%s action=%s target(initiator)=%s",
		sig.From, sig.Action, sig.FromDeviceCode)

	// 构造 connect_result 发给主控端
	result := map[string]any{
		"type":   "connect_result",
		"action": sig.Action,
	}

	if sig.Action == "accept" {
		result["allowed"] = true
		// 连接成功，清除失败记录
		resetFail(sig.FromDeviceCode, sig.FromUserId)
	} else {
		result["allowed"] = false
		if sig.Reason != "" {
			result["reason"] = sig.Reason
		} else {
			result["reason"] = sig.Action
		}
		// 密码错误时记录失败
		if sig.Reason == "wrong_password" {
			recordFail(sig.FromDeviceCode, sig.FromUserId)
		}
	}

	// 通过 fromDeviceCode 找到主控端（主控端注册在 hub 中，deviceId 即为查找 key）
	if target, ok := hub.FindByDeviceID(sig.FromDeviceCode); ok {
		g.Log().Infof(ctx, "[handleConnectResponse] found initiator by deviceId=%s, sending result", sig.FromDeviceCode)
		data, _ := json.Marshal(result)
		target.Write(data)
	} else if target, ok := hub.FindByCode(sig.FromDeviceCode); ok {
		// fallback: 按 code 查找
		g.Log().Infof(ctx, "[handleConnectResponse] found initiator by code=%s, sending result", sig.FromDeviceCode)
		data, _ := json.Marshal(result)
		target.Write(data)
	} else {
		g.Log().Warningf(ctx, "[handleConnectResponse] initiator NOT found, fromDeviceCode=%s", sig.FromDeviceCode)
	}
}
