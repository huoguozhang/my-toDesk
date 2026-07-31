package signaling

import (
	"context"
	"sync"

	"github.com/gogf/gf/v2/frame/g"
	"github.com/gorilla/websocket"
)

// Client 代表一个已连接的 WebSocket 客户端（被控端）
type Client struct {
	DeviceID string
	Code     string // 9 位连接码
	Conn     *websocket.Conn
	Send     chan []byte // 待发送消息队列
	mu       sync.Mutex
}

// Write 线程安全地写入消息
func (c *Client) Write(msg []byte) {
	c.mu.Lock()
	defer c.mu.Unlock()
	_ = c.Conn.WriteMessage(websocket.TextMessage, msg)
}

// Hub 管理所有在线被控端
// 以 connectionCode 为 key，方便主控端按连接码找到被控端
type Hub struct {
	mu      sync.RWMutex
	byCode  map[string]*Client // code → client
	byDevID map[string]*Client // deviceId → client
}

var hub = &Hub{
	byCode:  make(map[string]*Client),
	byDevID: make(map[string]*Client),
}

func (h *Hub) Register(c *Client) {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.byCode[c.Code] = c
	h.byDevID[c.DeviceID] = c
	g.Log().Infof(context.TODO(), "[Hub] registered: code=%s, deviceId=%s (total byCode=%d, byDevID=%d)",
		c.Code, c.DeviceID, len(h.byCode), len(h.byDevID))
}

func (h *Hub) Unregister(c *Client) {
	h.mu.Lock()
	defer h.mu.Unlock()
	delete(h.byCode, c.Code)
	delete(h.byDevID, c.DeviceID)
	g.Log().Infof(context.TODO(), "[Hub] unregistered: code=%s, deviceId=%s (total byCode=%d, byDevID=%d)",
		c.Code, c.DeviceID, len(h.byCode), len(h.byDevID))
}

func (h *Hub) FindByCode(code string) (*Client, bool) {
	h.mu.RLock()
	defer h.mu.RUnlock()
	c, ok := h.byCode[code]
	return c, ok
}

func (h *Hub) FindByDeviceID(id string) (*Client, bool) {
	h.mu.RLock()
	defer h.mu.RUnlock()
	c, ok := h.byDevID[id]
	return c, ok
}
