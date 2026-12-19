package main

import (
	"database/sql"
	"errors"
	"log"
	"net/http"
	"strings"
	"time"
	"unicode"
)

type userDTO struct {
	ID          int64  `json:"id"`
	PhoneMasked string `json:"phone_masked"`
	Nickname    string `json:"nickname"`
	CreatedAt   string `json:"created_at"`
}

type authBundle struct {
	AccessToken string  `json:"access_token"`
	ExpiresIn   int     `json:"expires_in"`
	User        userDTO `json:"user"`
}

func maskPhone(phone string) string {
	if len(phone) != 11 {
		return phone
	}
	return phone[:3] + "****" + phone[7:]
}

func validPassword(pw string) bool {
	if len([]rune(pw)) < 8 || len([]rune(pw)) > 20 {
		return false
	}
	hasLetter, hasDigit := false, false
	for _, r := range pw {
		if unicode.IsLetter(r) {
			hasLetter = true
		}
		if unicode.IsDigit(r) {
			hasDigit = true
		}
	}
	return hasLetter && hasDigit
}

// MARK: - 注册

type registerRequest struct {
	Phone    string `json:"phone"`
	Password string `json:"password"`
	Nickname string `json:"nickname"`
}

func (a *App) handleRegister(w http.ResponseWriter, r *http.Request) {
	if !a.cfg.AllowSignup {
		fail(w, http.StatusForbidden, codeForbidden, "注册已关闭")
		return
	}
	var req registerRequest
	if err := readJSON(r, &req); err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, "请求参数不对")
		return
	}
	phone, err := normalizePhone(req.Phone)
	if err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, err.Error())
		return
	}
	if !validPassword(req.Password) {
		fail(w, http.StatusBadRequest, codeBadRequest, "密码为 8-20 位，需包含字母和数字")
		return
	}

	hash, err := hashPassword(req.Password)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "密码处理失败")
		return
	}
	nickname := strings.TrimSpace(req.Nickname)
	if len([]rune(nickname)) > 16 {
		nickname = string([]rune(nickname)[:16])
	}

	now := time.Now().UTC()
	res, err := a.db.ExecContext(r.Context(),
		`INSERT INTO app_user (phone, password_hash, nickname, status, last_login_at, created_at, updated_at)
		 VALUES (?, ?, ?, 1, ?, ?, ?)`,
		phone, hash, nickname, now, now, now)
	if err != nil {
		if isDuplicate(err) {
			fail(w, http.StatusConflict, codeConflict, "这个手机号已经注册过了")
			return
		}
		log.Printf("注册失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "注册失败")
		return
	}
	uid, _ := res.LastInsertId()
	a.issueSession(w, uid, phone, nickname, now)
}

// MARK: - 登录

type loginRequest struct {
	Phone    string `json:"phone"`
	Password string `json:"password"`
}

func (a *App) handleLogin(w http.ResponseWriter, r *http.Request) {
	var req loginRequest
	if err := readJSON(r, &req); err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, "请求参数不对")
		return
	}
	phone, err := normalizePhone(req.Phone)
	if err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, err.Error())
		return
	}
	if !validPassword(req.Password) {
		fail(w, http.StatusUnauthorized, codeUnauthorized, "手机号或密码不正确")
		return
	}

	var (
		uid       int64
		hash      string
		nickname  string
		createdAt time.Time
		status    int
	)
	err = a.db.QueryRowContext(r.Context(),
		`SELECT id, password_hash, nickname, created_at, status
		 FROM app_user WHERE phone = ? AND deleted_at IS NULL`, phone).
		Scan(&uid, &hash, &nickname, &createdAt, &status)
	if errors.Is(err, sql.ErrNoRows) || !verifyPassword(req.Password, hash) {
		fail(w, http.StatusUnauthorized, codeUnauthorized, "手机号或密码不正确")
		return
	}
	if err != nil {
		log.Printf("登录查询失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "登录失败")
		return
	}
	if status != 1 {
		fail(w, http.StatusForbidden, codeForbidden, "这个账号已停用")
		return
	}

	now := time.Now().UTC()
	_, _ = a.db.ExecContext(r.Context(), `UPDATE app_user SET last_login_at = ?, updated_at = ? WHERE id = ?`, now, now, uid)
	a.issueSession(w, uid, phone, nickname, createdAt)
}

func (a *App) issueSession(w http.ResponseWriter, uid int64, phone, nickname string, createdAt time.Time) {
	access, expiresIn := a.signAccessToken(uid)
	ok(w, authBundle{
		AccessToken: access,
		ExpiresIn:   expiresIn,
		User: userDTO{
			ID:          uid,
			PhoneMasked: maskPhone(phone),
			Nickname:    nickname,
			CreatedAt:   formatTS(createdAt),
		},
	})
}

func (a *App) handleLogout(w http.ResponseWriter, r *http.Request) {
	ok(w, map[string]any{"done": true})
}

func (a *App) handleMe(w http.ResponseWriter, r *http.Request, uid int64) {
	snap, err := a.buildState(r.Context(), uid)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "读取账号失败")
		return
	}
	ok(w, map[string]any{
		"user":  snap.User,
		"child": snap.Child,
		"stats": snap.Stats,
	})
}

func (a *App) handleDeleteAccount(w http.ResponseWriter, r *http.Request, uid int64) {
	tx, err := a.db.BeginTx(r.Context(), nil)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "注销失败")
		return
	}
	defer tx.Rollback()

	tables := []string{"learning_log", "word_progress", "user_monster", "play_session", "user_child"}
	for _, table := range tables {
		if _, err := tx.ExecContext(r.Context(), "DELETE FROM "+table+" WHERE user_id = ?", uid); err != nil {
			log.Printf("注销清理 %s 失败: %v", table, err)
			fail(w, http.StatusInternalServerError, codeServerError, "注销失败")
			return
		}
	}
	if _, err := tx.ExecContext(r.Context(), `DELETE FROM app_user WHERE id = ?`, uid); err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "注销失败")
		return
	}
	if err := tx.Commit(); err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "注销失败")
		return
	}
	ok(w, map[string]any{"done": true})
}