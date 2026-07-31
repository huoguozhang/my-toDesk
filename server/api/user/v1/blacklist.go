package v1

import "github.com/gogf/gf/v2/frame/g"

// --- 拉黑 ---
type BlacklistAddReq struct {
	g.Meta          `path:"/d-app/blacklist/add" method:"POST" tags:"黑名单" summary:"拉黑"`
	OwnerDeviceCode string `json:"ownerDeviceCode" v:"required|length:9,9#请输入设备码|设备码必须9位"`
	BlockType       int    `json:"blockType" v:"required|in:1,2#请选择拉黑类型|类型值无效"`
	BlockUserId     uint64 `json:"blockUserId"`
	BlockDeviceCode string `json:"blockDeviceCode"`
}
type BlacklistAddRes struct{}

// --- 解除拉黑 ---
type BlacklistRemoveReq struct {
	g.Meta `path:"/d-app/blacklist/remove" method:"POST" tags:"黑名单" summary:"解除拉黑"`
	Id     uint64 `json:"id" v:"required#请指定ID"`
}
type BlacklistRemoveRes struct{}

// --- 黑名单列表 ---
type BlacklistListReq struct {
	g.Meta          `path:"/d-app/blacklist/list" method:"GET" tags:"黑名单" summary:"黑名单列表"`
	OwnerDeviceCode string `json:"ownerDeviceCode" v:"required|length:9,9#请输入设备码|设备码必须9位"`
	Page            int    `json:"page" d:"1"`
	PageSize        int    `json:"pageSize" d:"20"`
}
type BlacklistListRes struct {
	List  interface{} `json:"list"`
	Total int         `json:"total"`
}
