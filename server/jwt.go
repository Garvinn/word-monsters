package main

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"strings"
	"time"
)

// 极简 HS256 JWT，只用标准库，避免引第三方包
const accessTokenTTL = time.Duration(30*24) * time.Hour // 30 天：孩子用的 App，别老让家长重新登录

type jwtHeader struct {
	Alg string `json:"alg"`
	Typ string `json:"typ"`
}

type jwtClaims struct {
	UID int64 `json:"uid"`
	Iat int64 `json:"iat"`
	Exp int64 `json:"exp"`
}

func (a *App) signAccessToken(uid int64) (string, int) {
	now := time.Now()
	claims := jwtClaims{UID: uid, Iat: now.Unix(), Exp: now.Add(accessTokenTTL).Unix()}

	head, _ := json.Marshal(jwtHeader{Alg: "HS256", Typ: "JWT"})
	body, _ := json.Marshal(claims)

	enc := base64.RawURLEncoding
	signingInput := enc.EncodeToString(head) + "." + enc.EncodeToString(body)
	mac := hmac.New(sha256.New, []byte(a.cfg.JWTSecret))
	mac.Write([]byte(signingInput))
	signature := enc.EncodeToString(mac.Sum(nil))

	return signingInput + "." + signature, int(accessTokenTTL.Seconds())
}

func (a *App) verifyAccessToken(token string) (int64, error) {
	parts := strings.Split(token, ".")
	if len(parts) != 3 {
		return 0, errors.New("token 格式不对")
	}
	enc := base64.RawURLEncoding
	mac := hmac.New(sha256.New, []byte(a.cfg.JWTSecret))
	mac.Write([]byte(parts[0] + "." + parts[1]))
	want := enc.EncodeToString(mac.Sum(nil))
	if !hmac.Equal([]byte(want), []byte(parts[2])) {
		return 0, errors.New("签名不对")
	}

	payload, err := enc.DecodeString(parts[1])
	if err != nil {
		return 0, err
	}
	var claims jwtClaims
	if err := json.Unmarshal(payload, &claims); err != nil {
		return 0, err
	}
	if claims.UID <= 0 {
		return 0, errors.New("token 里没有用户")
	}
	if time.Now().Unix() > claims.Exp {
		return 0, errTokenExpired
	}
	return claims.UID, nil
}

var errTokenExpired = errors.New("token 过期")
