package signaling

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/gorilla/websocket"
)

// setupTestServer 创建内存中的测试 server，不依赖外部 Redis/MySQL
func setupTestServer(t *testing.T) *httptest.Server {
	t.Helper()
	// 禁用 rate limit 避免依赖 Redis
	rateLimitEnabled = false
	mux := http.NewServeMux()

	// 被控端 /d-app/signal
	mux.HandleFunc("/d-app/signal", func(w http.ResponseWriter, r *http.Request) {
		deviceID := r.URL.Query().Get("deviceId")
		code := r.URL.Query().Get("code")
		if deviceID == "" || code == "" {
			http.Error(w, "missing deviceId or code", http.StatusBadRequest)
			return
		}
		conn, err := upgrader.Upgrade(w, r, nil)
		if err != nil {
			return
		}
		client := &Client{DeviceID: deviceID, Code: code, Conn: conn}
		hub.Register(client)
		defer hub.Unregister(client)
		defer conn.Close()

		for {
			_, raw, err := conn.ReadMessage()
			if err != nil {
				break
			}
			var sig Signal
			if err := json.Unmarshal(raw, &sig); err != nil {
				continue
			}
			sig.From = deviceID
			handleDeskMessage(client, &sig)
		}
	})

	// 主控端 /m-app/signal
	mux.HandleFunc("/m-app/signal", func(w http.ResponseWriter, r *http.Request) {
		deviceID := r.URL.Query().Get("deviceId")
		conn, err := upgrader.Upgrade(w, r, nil)
		if err != nil {
			return
		}
		client := &Client{DeviceID: deviceID, Code: deviceID, Conn: conn}
		hub.Register(client)
		defer hub.Unregister(client)
		defer conn.Close()

		for {
			_, raw, err := conn.ReadMessage()
			if err != nil {
				break
			}
			var sig Signal
			if err := json.Unmarshal(raw, &sig); err != nil {
				continue
			}
			sig.From = deviceID
			handleControlMessage(conn, &sig)
		}
	})

	return httptest.NewServer(mux)
}

func wsConnect(t *testing.T, serverURL, path string) *websocket.Conn {
	t.Helper()
	url := "ws" + strings.TrimPrefix(serverURL, "http") + path
	conn, _, err := websocket.DefaultDialer.Dial(url, nil)
	if err != nil {
		t.Fatalf("ws connect %s failed: %v", path, err)
	}
	return conn
}

func readJSON(t *testing.T, conn *websocket.Conn) map[string]any {
	t.Helper()
	conn.SetReadDeadline(time.Now().Add(3 * time.Second))
	_, raw, err := conn.ReadMessage()
	if err != nil {
		t.Fatalf("read ws message failed: %v", err)
	}
	var msg map[string]any
	if err := json.Unmarshal(raw, &msg); err != nil {
		t.Fatalf("unmarshal failed: %v, raw=%s", err, string(raw))
	}
	return msg
}

func sendJSON(t *testing.T, conn *websocket.Conn, msg map[string]any) {
	t.Helper()
	data, _ := json.Marshal(msg)
	if err := conn.WriteMessage(websocket.TextMessage, data); err != nil {
		t.Fatalf("send ws message failed: %v", err)
	}
}

// TestE2E_ConnectRequest_NoPassword 无密码连接 → 被控端收到 connect_request → 被控端 accept → 主控端收到 allowed=true
func TestE2E_ConnectRequest_NoPassword(t *testing.T) {
	srv := setupTestServer(t)
	defer srv.Close()

	// 1. 被控端连接（模拟 deskApp）
	deskConn := wsConnect(t, srv.URL, "/d-app/signal?deviceId=desk-001&code=123456789")
	defer deskConn.Close()

	// 给 hub 注册点时间
	time.Sleep(50 * time.Millisecond)

	// 2. 主控端连接（模拟 mApp）
	mappConn := wsConnect(t, srv.URL, "/m-app/signal?deviceId=mapp-001")
	defer mappConn.Close()

	time.Sleep(50 * time.Millisecond)

	// 3. 主控端发送 connect_request（不带密码 → 授权模式）
	sendJSON(t, mappConn, map[string]any{
		"type":             "connect_request",
		"targetDeviceCode": "123456789",
		"fromDeviceCode":   "mapp-001",
		"fromNickname":     "测试用户",
		"fromUserId":       float64(42),
	})

	// 4. 被控端应收到 connect_request
	deskMsg := readJSON(t, deskConn)
	if deskMsg["type"] != "connect_request" {
		t.Fatalf("expected connect_request, got %v", deskMsg["type"])
	}
	if deskMsg["targetDeviceCode"] != "123456789" {
		t.Fatalf("targetDeviceCode mismatch: %v", deskMsg["targetDeviceCode"])
	}
	if deskMsg["fromDeviceCode"] != "mapp-001" {
		t.Fatalf("fromDeviceCode mismatch: %v", deskMsg["fromDeviceCode"])
	}
	if deskMsg["fromNickname"] != "测试用户" {
		t.Fatalf("fromNickname mismatch: %v", deskMsg["fromNickname"])
	}

	// 5. 被控端回复 accept
	sendJSON(t, deskConn, map[string]any{
		"type":           "connect_response",
		"fromDeviceCode": "mapp-001",
		"action":         "accept",
	})

	// 6. 主控端应收到 connect_result(allowed=true)
	mappMsg := readJSON(t, mappConn)
	if mappMsg["type"] != "connect_result" {
		t.Fatalf("expected connect_result, got %v", mappMsg["type"])
	}
	if mappMsg["allowed"] != true {
		t.Fatalf("expected allowed=true, got %v", mappMsg["allowed"])
	}
}

// TestE2E_ConnectRequest_WrongPassword_Reject 密码错误 + 被控端 reject
func TestE2E_ConnectRequest_WrongPassword_Reject(t *testing.T) {
	srv := setupTestServer(t)
	defer srv.Close()

	deskConn := wsConnect(t, srv.URL, "/d-app/signal?deviceId=desk-002&code=987654321")
	defer deskConn.Close()
	time.Sleep(50 * time.Millisecond)

	mappConn := wsConnect(t, srv.URL, "/m-app/signal?deviceId=mapp-002")
	defer mappConn.Close()
	time.Sleep(50 * time.Millisecond)

	// 主控端发 connect_request（带密码）
	sendJSON(t, mappConn, map[string]any{
		"type":             "connect_request",
		"targetDeviceCode": "987654321",
		"fromDeviceCode":   "mapp-002",
		"password":         "wrong123",
	})

	// 被控端收到
	deskMsg := readJSON(t, deskConn)
	if deskMsg["type"] != "connect_request" {
		t.Fatalf("expected connect_request, got %v", deskMsg["type"])
	}
	if deskMsg["password"] != "wrong123" {
		t.Fatalf("password mismatch: %v", deskMsg["password"])
	}

	// 被控端回复 reject（密码错误）
	sendJSON(t, deskConn, map[string]any{
		"type":           "connect_response",
		"fromDeviceCode": "mapp-002",
		"action":         "reject",
		"reason":         "wrong_password",
	})

	// 主控端应收到 connect_result(allowed=false)
	mappMsg := readJSON(t, mappConn)
	if mappMsg["type"] != "connect_result" {
		t.Fatalf("expected connect_result, got %v", mappMsg["type"])
	}
	if mappMsg["allowed"] != false {
		t.Fatalf("expected allowed=false, got %v", mappMsg["allowed"])
	}
	if mappMsg["reason"] != "wrong_password" {
		t.Fatalf("expected reason=wrong_password, got %v", mappMsg["reason"])
	}
}

// TestE2E_ConnectRequest_TargetOffline 目标不在线 → 直接返回 offline
func TestE2E_ConnectRequest_TargetOffline(t *testing.T) {
	srv := setupTestServer(t)
	defer srv.Close()

	mappConn := wsConnect(t, srv.URL, "/m-app/signal?deviceId=mapp-003")
	defer mappConn.Close()
	time.Sleep(50 * time.Millisecond)

	// 发起连接但目标不存在
	sendJSON(t, mappConn, map[string]any{
		"type":             "connect_request",
		"targetDeviceCode": "000000000",
		"fromDeviceCode":   "mapp-003",
	})

	// 应收到 offline
	msg := readJSON(t, mappConn)
	if msg["type"] != "connect_result" {
		t.Fatalf("expected connect_result, got %v", msg["type"])
	}
	if msg["allowed"] != false {
		t.Fatalf("expected allowed=false, got %v", msg["allowed"])
	}
	if msg["reason"] != "offline" {
		t.Fatalf("expected reason=offline, got %v", msg["reason"])
	}
}

// TestE2E_ConnectRequest_MissingTargetDeviceCode 缺少 targetDeviceCode
func TestE2E_ConnectRequest_MissingTargetDeviceCode(t *testing.T) {
	srv := setupTestServer(t)
	defer srv.Close()

	mappConn := wsConnect(t, srv.URL, "/m-app/signal?deviceId=mapp-004")
	defer mappConn.Close()
	time.Sleep(50 * time.Millisecond)

	// 不带 targetDeviceCode
	sendJSON(t, mappConn, map[string]any{
		"type":           "connect_request",
		"fromDeviceCode": "mapp-004",
	})

	msg := readJSON(t, mappConn)
	if msg["type"] != "connect_result" {
		t.Fatalf("expected connect_result, got %v", msg["type"])
	}
	if msg["allowed"] != false {
		t.Fatalf("expected allowed=false, got %v", msg["allowed"])
	}
	if msg["reason"] != "missing targetDeviceCode" {
		t.Fatalf("expected reason='missing targetDeviceCode', got %v", msg["reason"])
	}
}

// TestE2E_OfferAnswerCandidate_Forward 验证 SDP/ICE 在主控端和被控端之间正确转发（用 deviceId 路由）
func TestE2E_OfferAnswerCandidate_Forward(t *testing.T) {
	srv := setupTestServer(t)
	defer srv.Close()

	// 被控端连接，code=111222333
	deskConn := wsConnect(t, srv.URL, "/d-app/signal?deviceId=desk-rtc&code=111222333")
	defer deskConn.Close()
	time.Sleep(50 * time.Millisecond)

	// 主控端连接
	mappConn := wsConnect(t, srv.URL, "/m-app/signal?deviceId=mapp-rtc")
	defer mappConn.Close()
	time.Sleep(50 * time.Millisecond)

	// --- offer: 主控端 → 被控端 ---
	sendJSON(t, mappConn, map[string]any{
		"type": "offer",
		"code": "111222333",
		"sdp":  "v=0\r\no=- 1234 2 IN IP4 127.0.0.1\r\n",
	})

	deskMsg := readJSON(t, deskConn)
	if deskMsg["type"] != "offer" {
		t.Fatalf("desk expected offer, got %v", deskMsg["type"])
	}
	if deskMsg["sdp"] != "v=0\r\no=- 1234 2 IN IP4 127.0.0.1\r\n" {
		t.Fatalf("offer sdp mismatch: %v", deskMsg["sdp"])
	}

	// --- answer: 被控端 → 主控端 ---
	sendJSON(t, deskConn, map[string]any{
		"type": "answer",
		"to":   "mapp-rtc",
		"sdp":  "v=0\r\no=- 5678 2 IN IP4 192.168.1.1\r\n",
	})

	mappMsg := readJSON(t, mappConn)
	if mappMsg["type"] != "answer" {
		t.Fatalf("mapp expected answer, got %v", mappMsg["type"])
	}
	if mappMsg["sdp"] != "v=0\r\no=- 5678 2 IN IP4 192.168.1.1\r\n" {
		t.Fatalf("answer sdp mismatch: %v", mappMsg["sdp"])
	}

	// --- candidate: 主控端 → 被控端（用 deviceId） ---
	sendJSON(t, mappConn, map[string]any{
		"type": "candidate",
		"to":   "desk-rtc",
		"candidate": map[string]any{
			"candidate":     "candidate:1 1 udp 2130706431 192.168.1.100 12345 typ host",
			"sdpMid":        "0",
			"sdpMLineIndex": float64(0),
		},
	})

	deskCandMsg := readJSON(t, deskConn)
	if deskCandMsg["type"] != "candidate" {
		t.Fatalf("desk expected candidate, got %v", deskCandMsg["type"])
	}
	cand, ok := deskCandMsg["candidate"].(map[string]any)
	if !ok {
		t.Fatalf("candidate field not a map: %v", deskCandMsg["candidate"])
	}
	if cand["candidate"] != "candidate:1 1 udp 2130706431 192.168.1.100 12345 typ host" {
		t.Fatalf("candidate mismatch: %v", cand["candidate"])
	}

	// --- candidate: 被控端 → 主控端 ---
	sendJSON(t, deskConn, map[string]any{
		"type": "candidate",
		"to":   "mapp-rtc",
		"candidate": map[string]any{
			"candidate":     "candidate:2 1 udp 2130706431 10.0.0.1 54321 typ host",
			"sdpMid":        "0",
			"sdpMLineIndex": float64(0),
		},
	})

	mappCandMsg := readJSON(t, mappConn)
	if mappCandMsg["type"] != "candidate" {
		t.Fatalf("mapp expected candidate, got %v", mappCandMsg["type"])
	}
	mappCand, ok := mappCandMsg["candidate"].(map[string]any)
	if !ok {
		t.Fatalf("candidate field not a map: %v", mappCandMsg["candidate"])
	}
	if mappCand["candidate"] != "candidate:2 1 udp 2130706431 10.0.0.1 54321 typ host" {
		t.Fatalf("candidate mismatch: %v", mappCand["candidate"])
	}
}

// TestE2E_Candidate_ByCode_Fallback 主控端用连接码（非 deviceId）作为 to 发送 candidate → 应通过 FindByCode fallback 到达被控端
//
// 这是真实场景：iOS mApp 不知道被控端的 deviceId（"desk-xxx"），只知道连接码（"751452576"），
// 所以它发 candidate 时 to 填的是连接码。服务端必须 fallback 到 FindByCode 才能正确路由。
func TestE2E_Candidate_ByCode_Fallback(t *testing.T) {
	srv := setupTestServer(t)
	defer srv.Close()

	// 被控端：deviceId=desk-abc123, code=555666777
	deskConn := wsConnect(t, srv.URL, "/d-app/signal?deviceId=desk-abc123&code=555666777")
	defer deskConn.Close()
	time.Sleep(50 * time.Millisecond)

	// 主控端：deviceId=mapp-xyz
	mappConn := wsConnect(t, srv.URL, "/m-app/signal?deviceId=mapp-xyz")
	defer mappConn.Close()
	time.Sleep(50 * time.Millisecond)

	// 主控端发 candidate，to 填连接码（不是 deviceId）—— 这是 iOS 的实际行为
	sendJSON(t, mappConn, map[string]any{
		"type": "candidate",
		"to":   "555666777", // 连接码，不是 desk-abc123
		"candidate": map[string]any{
			"candidate":     "candidate:99 1 udp 2130706431 10.0.0.5 9999 typ host",
			"sdpMid":        "0",
			"sdpMLineIndex": float64(0),
		},
	})

	// 被控端应能收到（通过 FindByCode fallback）
	deskMsg := readJSON(t, deskConn)
	if deskMsg["type"] != "candidate" {
		t.Fatalf("desk expected candidate, got %v", deskMsg["type"])
	}
	cand, ok := deskMsg["candidate"].(map[string]any)
	if !ok {
		t.Fatalf("candidate field not a map: %v", deskMsg["candidate"])
	}
	if cand["candidate"] != "candidate:99 1 udp 2130706431 10.0.0.5 9999 typ host" {
		t.Fatalf("candidate mismatch: %v", cand["candidate"])
	}
}

// TestE2E_FullWebRTC_Flow 完整模拟真实 WebRTC 建连流程：
// iOS(mApp) connect_request → deskApp accept → iOS offer → deskApp answer → 双向 ICE candidate
//
// 关键点：iOS 用连接码作为 to（FindByCode fallback），deskApp 用 iOS 的 deviceId 作为 to（FindByDeviceID）
func TestE2E_FullWebRTC_Flow(t *testing.T) {
	srv := setupTestServer(t)
	defer srv.Close()

	const deskDeviceId = "desk-1722412800000"
	const deskCode = "751452576"
	const iOSDeviceId = "mapp-1785477418242"

	// 1. 被控端连接
	deskConn := wsConnect(t, srv.URL, "/d-app/signal?deviceId="+deskDeviceId+"&code="+deskCode)
	defer deskConn.Close()
	time.Sleep(50 * time.Millisecond)

	// 2. 主控端连接
	mappConn := wsConnect(t, srv.URL, "/m-app/signal?deviceId="+iOSDeviceId)
	defer mappConn.Close()
	time.Sleep(50 * time.Millisecond)

	// 3. 主控端发起 connect_request
	sendJSON(t, mappConn, map[string]any{
		"type":             "connect_request",
		"targetDeviceCode": deskCode,
		"fromDeviceCode":   iOSDeviceId,
		"password":         "123456",
	})

	// 4. 被控端收到 connect_request
	deskMsg := readJSON(t, deskConn)
	if deskMsg["type"] != "connect_request" {
		t.Fatalf("expected connect_request, got %v", deskMsg["type"])
	}

	// 5. 被控端 accept
	sendJSON(t, deskConn, map[string]any{
		"type":           "connect_response",
		"fromDeviceCode": iOSDeviceId,
		"action":         "accept",
	})

	// 6. 主控端收到 connect_result(allowed=true)
	mappResult := readJSON(t, mappConn)
	if mappResult["allowed"] != true {
		t.Fatalf("expected allowed=true, got %v", mappResult)
	}

	// 7. 主控端发 offer（用连接码路由）
	sendJSON(t, mappConn, map[string]any{
		"type": "offer",
		"code": deskCode, // 用连接码找到被控端
		"sdp":  "v=0\r\noffer-sdp-content",
	})

	// 8. 被控端收到 offer（from 被 server 设为 iOS 的 deviceId）
	deskOffer := readJSON(t, deskConn)
	if deskOffer["type"] != "offer" {
		t.Fatalf("desk expected offer, got %v", deskOffer["type"])
	}
	if deskOffer["from"] != iOSDeviceId {
		t.Fatalf("offer from mismatch: expected %s, got %v", iOSDeviceId, deskOffer["from"])
	}

	// 9. 被控端发 answer（to=iOS deviceId）
	sendJSON(t, deskConn, map[string]any{
		"type": "answer",
		"to":   iOSDeviceId, // 被控端知道主控端的 deviceId（从 offer.from 获取）
		"sdp":  "v=0\r\nanswer-sdp-content",
	})

	// 10. 主控端收到 answer
	mappAnswer := readJSON(t, mappConn)
	if mappAnswer["type"] != "answer" {
		t.Fatalf("mapp expected answer, got %v", mappAnswer["type"])
	}
	if mappAnswer["sdp"] != "v=0\r\nanswer-sdp-content" {
		t.Fatalf("answer sdp mismatch: %v", mappAnswer["sdp"])
	}

	// 11. 主控端发 ICE candidate（to=连接码，不是 deviceId！这是 iOS 的实际行为）
	sendJSON(t, mappConn, map[string]any{
		"type": "candidate",
		"to":   deskCode, // iOS 不知道 desk-xxx，只知道连接码
		"candidate": map[string]any{
			"candidate":     "candidate:ios-host 1 udp 2130706431 192.168.1.50 10000 typ host",
			"sdpMid":        "0",
			"sdpMLineIndex": float64(0),
		},
	})

	// 12. 被控端收到 candidate（通过 FindByCode fallback）
	deskCand := readJSON(t, deskConn)
	if deskCand["type"] != "candidate" {
		t.Fatalf("desk expected candidate, got %v", deskCand["type"])
	}

	// 13. 被控端发 ICE candidate（to=iOS deviceId）
	sendJSON(t, deskConn, map[string]any{
		"type": "candidate",
		"to":   iOSDeviceId,
		"candidate": map[string]any{
			"candidate":     "candidate:desk-host 1 udp 2130706431 192.168.1.100 20000 typ host",
			"sdpMid":        "0",
			"sdpMLineIndex": float64(0),
		},
	})

	// 14. 主控端收到 candidate
	mappCand := readJSON(t, mappConn)
	if mappCand["type"] != "candidate" {
		t.Fatalf("mapp expected candidate, got %v", mappCand["type"])
	}
	candData, _ := mappCand["candidate"].(map[string]any)
	if candData["candidate"] != "candidate:desk-host 1 udp 2130706431 192.168.1.100 20000 typ host" {
		t.Fatalf("candidate mismatch: %v", candData["candidate"])
	}
}
