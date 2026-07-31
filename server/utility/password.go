package utility

import (
	"crypto/md5"
	"crypto/rand"
	"encoding/hex"
	"fmt"
)

// GenerateSalt 生成 16 字节随机盐，返回 hex 字符串（32 字符）
func GenerateSalt() (string, error) {
	bytes := make([]byte, 16)
	if _, err := rand.Read(bytes); err != nil {
		return "", err
	}
	return hex.EncodeToString(bytes), nil
}

// HashPassword MD5(password + salt) → hex
func HashPassword(password, salt string) string {
	h := md5.New()
	h.Write([]byte(fmt.Sprintf("%s%s", password, salt)))
	return hex.EncodeToString(h.Sum(nil))
}

// VerifyPassword 校验密码
func VerifyPassword(password, salt, hash string) bool {
	return HashPassword(password, salt) == hash
}
