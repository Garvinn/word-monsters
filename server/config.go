package main

import (
	"log"
	"os"
	"strconv"
	"strings"
	"time"
)

// Config 全部来自环境变量，代码里不写任何密码
type Config struct {
	Addr        string // :8080
	DBHost      string
	DBPort      string
	DBName      string
	DBUser      string
	DBPassword  string
	JWTSecret   string
	AllowSignup bool
	Debug       bool
	UploadDir   string
}

func loadConfig() Config {
	c := Config{
		Addr:        env("API_ADDR", ":8080"),
		DBHost:      env("DB_HOST", "127.0.0.1"),
		DBPort:      env("DB_PORT", "3306"),
		DBName:      env("DB_NAME", "wordmonsters"),
		DBUser:      env("DB_USER", "wm_app"),
		DBPassword:  os.Getenv("DB_PASSWORD"),
		JWTSecret:   os.Getenv("JWT_SECRET"),
		AllowSignup: env("ALLOW_SIGNUP", "1") != "0",
		Debug:       env("DEBUG", "0") == "1",
		UploadDir:   env("UPLOAD_DIR", "/data/uploads"),
	}
	if len(c.JWTSecret) < 16 {
		log.Fatal("JWT_SECRET 至少要 16 位，请在 .env 里配置")
	}
	if c.DBPassword == "" {
		log.Fatal("DB_PASSWORD 不能为空")
	}
	return c
}

func (c Config) DSN() string {
	// parseTime 让 DATETIME 直接扫进 time.Time；loc=UTC + session time_zone=+00:00 保证库里全是 UTC
	return c.DBUser + ":" + c.DBPassword + "@tcp(" + c.DBHost + ":" + c.DBPort + ")/" + c.DBName +
		"?charset=utf8mb4&parseTime=true&loc=UTC&interpolateParams=true&collation=utf8mb4_0900_ai_ci&time_zone=%27%2B00%3A00%27"
}

func env(key, fallback string) string {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		return v
	}
	return fallback
}

// MARK: - 时间格式

// 客户端统一用 "2026-12-15T02:31:20.115Z"（毫秒 + Z）
const tsLayout = "2006-01-02T15:04:05.000Z"

var tsLayouts = []string{
	tsLayout,
	"2006-01-02T15:04:05Z",
	"2006-01-02T15:04:05.999999999Z",
	time.RFC3339Nano,
	"2006-01-02 15:04:05.999",
}

func formatTS(t time.Time) string { return t.UTC().Format(tsLayout) }

func formatTSNull(t *time.Time) *string {
	if t == nil {
		return nil
	}
	s := formatTS(*t)
	return &s
}

func parseTS(s string) (time.Time, bool) {
	s = strings.TrimSpace(s)
	if s == "" {
		return time.Time{}, false
	}
	for _, layout := range tsLayouts {
		if t, err := time.Parse(layout, s); err == nil {
			return t.UTC(), true
		}
	}
	return time.Time{}, false
}

func mustParseTS(s string, fallback time.Time) time.Time {
	if t, ok := parseTS(s); ok {
		return t
	}
	return fallback
}

func atoiOr(s string, fallback int) int {
	if n, err := strconv.Atoi(s); err == nil {
		return n
	}
	return fallback
}
