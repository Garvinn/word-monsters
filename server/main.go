package main

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"io"
	"log"
	"net/http"
	"strings"
	"sync"
	"time"

	_ "github.com/go-sql-driver/mysql"
)

type App struct {
	cfg     Config
	db      *sql.DB
	limiter *rateLimiter
}

func main() {
	cfg := loadConfig()

	db, err := sql.Open("mysql", cfg.DSN())
	if err != nil {
		log.Fatalf("打开数据库失败: %v", err)
	}
	db.SetMaxOpenConns(12)
	db.SetMaxIdleConns(6)
	db.SetConnMaxLifetime(time.Hour)

	if err := waitForDB(db, 30*time.Second); err != nil {
		log.Fatalf("连不上 MySQL: %v", err)
	}

	app := &App{cfg: cfg, db: db, limiter: newRateLimiter()}

	mux := http.NewServeMux()
	mux.HandleFunc("GET /healthz", app.handleHealth)

	// 认证
	mux.HandleFunc("POST /v1/auth/register", app.rateLimited(app.handleRegister))
	mux.HandleFunc("POST /v1/auth/login", app.rateLimited(app.handleLogin))
	mux.HandleFunc("POST /v1/auth/logout", app.handleLogout)
	mux.HandleFunc("GET /v1/me", app.authed(app.handleMe))

	// 内容词库（全部来自 MySQL）
	mux.HandleFunc("GET /v1/wordpack", app.authed(app.handleWordPack))
	mux.HandleFunc("GET /v1/word-image/", app.handleWordImage)
	mux.HandleFunc("GET /v1/word-audio/", app.handleWordAudio)

	// 学习数据（全部存 MySQL）
	mux.HandleFunc("GET /v1/state", app.authed(app.handleState))
	mux.HandleFunc("PUT /v1/profile", app.authed(app.handleProfile))
	mux.HandleFunc("POST /v1/progress", app.authed(app.handleProgress))
	mux.HandleFunc("PUT /v1/learning-position", app.authed(app.handleLearningPosition))
	mux.HandleFunc("POST /v1/complete-family", app.authed(app.handleCompleteFamily))
	mux.HandleFunc("POST /v1/sessions", app.authed(app.handleSession))
	mux.HandleFunc("POST /v1/reset-progress", app.authed(app.handleResetProgress))
	mux.HandleFunc("POST /v1/account/delete", app.authed(app.handleDeleteAccount))

	server := &http.Server{
		Addr:              cfg.Addr,
		Handler:           logRequests(mux),
		ReadHeaderTimeout: 10 * time.Second,
		ReadTimeout:       30 * time.Second,
		WriteTimeout:      30 * time.Second,
		IdleTimeout:       120 * time.Second,
	}

	log.Printf("Word Monsters API 已启动 %s", cfg.Addr)
	if err := server.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		log.Fatalf("服务退出: %v", err)
	}
}

func waitForDB(db *sql.DB, timeout time.Duration) error {
	deadline := time.Now().Add(timeout)
	var lastErr error
	for time.Now().Before(deadline) {
		ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
		lastErr = db.PingContext(ctx)
		cancel()
		if lastErr == nil {
			return nil
		}
		time.Sleep(2 * time.Second)
	}
	return lastErr
}

// MARK: - 统一返回

type envelope struct {
	Code int    `json:"code"`
	Msg  string `json:"msg"`
	Data any    `json:"data,omitempty"`
}

const (
	codeOK           = 0
	codeBadRequest   = 40001
	codeUnauthorized = 40101
	codeTokenExpired = 40102
	codeForbidden    = 40301
	codeConflict     = 40901
	codeTooMany      = 42901
	codeServerError  = 50001
)

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func ok(w http.ResponseWriter, data any) {
	writeJSON(w, http.StatusOK, envelope{Code: codeOK, Msg: "ok", Data: data})
}

func fail(w http.ResponseWriter, status, code int, msg string) {
	writeJSON(w, status, envelope{Code: code, Msg: msg})
}

func readJSON(r *http.Request, dst any) error {
	dec := json.NewDecoder(io.LimitReader(r.Body, 1<<20))
	dec.DisallowUnknownFields()
	return dec.Decode(dst)
}

// MARK: - 鉴权中间件

func (a *App) authed(h func(http.ResponseWriter, *http.Request, int64)) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		header := r.Header.Get("Authorization")
		if !strings.HasPrefix(header, "Bearer ") {
			fail(w, http.StatusUnauthorized, codeUnauthorized, "请先登录")
			return
		}
		token := strings.TrimSpace(strings.TrimPrefix(header, "Bearer "))
		uid, err := a.verifyAccessToken(token)
		if err != nil {
			if errors.Is(err, errTokenExpired) {
				fail(w, http.StatusUnauthorized, codeTokenExpired, "登录已过期，请重新登录")
				return
			}
			fail(w, http.StatusUnauthorized, codeUnauthorized, "登录无效")
			return
		}
		var status int
		err = a.db.QueryRowContext(r.Context(), `SELECT status FROM app_user WHERE id = ? AND deleted_at IS NULL`, uid).Scan(&status)
		if errors.Is(err, sql.ErrNoRows) || status != 1 {
			fail(w, http.StatusUnauthorized, codeUnauthorized, "账号不存在或已注销")
			return
		}
		if err != nil {
			fail(w, http.StatusInternalServerError, codeServerError, "服务暂时不可用")
			return
		}
		h(w, r, uid)
	}
}

// MARK: - 限流（按 IP 的滑动窗口）

type rateLimiter struct {
	mu     sync.Mutex
	hits   map[string][]time.Time
	limit  int
	window time.Duration
	lastGC time.Time
}

func newRateLimiter() *rateLimiter {
	return &rateLimiter{
		hits:   make(map[string][]time.Time),
		limit:  20,
		window: time.Minute,
		lastGC: time.Now(),
	}
}

func (l *rateLimiter) allow(key string) bool {
	now := time.Now()
	l.mu.Lock()
	defer l.mu.Unlock()

	if now.Sub(l.lastGC) > 10*time.Minute {
		for k, v := range l.hits {
			if len(v) == 0 || now.Sub(v[len(v)-1]) > l.window {
				delete(l.hits, k)
			}
		}
		l.lastGC = now
	}

	list := l.hits[key][:0]
	for _, t := range l.hits[key] {
		if now.Sub(t) < l.window {
			list = append(list, t)
		}
	}
	if len(list) >= l.limit {
		l.hits[key] = list
		return false
	}
	l.hits[key] = append(list, now)
	return true
}

func (a *App) rateLimited(h http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		ip := clientIP(r)
		if !a.limiter.allow(ip) {
			fail(w, http.StatusTooManyRequests, codeTooMany, "操作太频繁，过一会儿再试")
			return
		}
		h(w, r)
	}
}

func clientIP(r *http.Request) string {
	if v := r.Header.Get("X-Real-IP"); v != "" {
		return v
	}
	if v := r.Header.Get("X-Forwarded-For"); v != "" {
		return strings.TrimSpace(strings.Split(v, ",")[0])
	}
	host := r.RemoteAddr
	if i := strings.LastIndex(host, ":"); i > 0 {
		host = host[:i]
	}
	return host
}

// MARK: - 日志

func logRequests(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		next.ServeHTTP(w, r)
		log.Printf("%s %s %s", r.Method, r.URL.Path, time.Since(start).Round(time.Millisecond))
	})
}

func (a *App) handleHealth(w http.ResponseWriter, r *http.Request) {
	ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
	defer cancel()
	if err := a.db.PingContext(ctx); err != nil {
		fail(w, http.StatusServiceUnavailable, codeServerError, "数据库不可用")
		return
	}
	ok(w, map[string]any{"status": "up", "time": formatTS(time.Now())})
}

func isDuplicate(err error) bool {
	if err == nil {
		return false
	}
	msg := strings.ToLower(err.Error())
	return strings.Contains(msg, "1062") || strings.Contains(msg, "duplicate") || strings.Contains(msg, "unique")
}