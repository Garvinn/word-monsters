package main

import (
	"context"
	"database/sql"
	"errors"
	"log"
	"net/http"
	"strings"
	"time"
)

var cstLoc = func() *time.Location {
	loc, err := time.LoadLocation("Asia/Shanghai")
	if err != nil {
		return time.FixedZone("CST", 8*3600)
	}
	return loc
}()

type childDTO struct {
	ID            int64  `json:"id"`
	AvatarCode    string `json:"avatar_code"`
	Nickname      string `json:"nickname"`
	Age           int    `json:"age"`
	DailyLimitMin int    `json:"daily_limit_min"`
}

type progressDTO struct {
	WordID             string  `json:"word_id"`
	Status             int     `json:"status"`
	CorrectCount       int     `json:"correct_count"`
	WrongCount         int     `json:"wrong_count"`
	StreakCount        int     `json:"streak_count"`
	SpellCount         int     `json:"spell_count"`
	ReviewIntervalDays int     `json:"review_interval_days"`
	NextReviewAt       *string `json:"next_review_at"`
	MasteryScore       int     `json:"mastery_score"`
}

type statsDTO struct {
	LearnedWordCount  int       `json:"learned_word_count"`
	MasteredWordCount int       `json:"mastered_word_count"`
	TotalWordCount    int       `json:"total_word_count"`
	TodayMinutes      int       `json:"today_minutes"`
	MinutesThisWeek   int       `json:"minutes_this_week"`
	WeeklyMinutes     []float64 `json:"weekly_minutes"`
	DueReviewWordIDs  []string  `json:"due_review_word_ids"`
}

type learningPositionDTO struct {
	FamilyCode    string `json:"family_code"`
	WordSpelling  string `json:"word_spelling"`
	Stage         int    `json:"stage"`
}

type stateDTO struct {
	User              userDTO                `json:"user"`
	Child             *childDTO              `json:"child"`
	CompletedFamilies []string               `json:"completed_families"`
	CollectedMonsters []string               `json:"collected_monsters"`
	Progress          map[string]progressDTO `json:"progress"`
	Stats             statsDTO               `json:"stats"`
	LearningPosition  *learningPositionDTO   `json:"learning_position"`
}

func (a *App) activeChildID(ctx context.Context, uid int64) (int64, error) {
	var id int64
	err := a.db.QueryRowContext(ctx,
		`SELECT id FROM user_child WHERE user_id = ? AND is_active = 1 ORDER BY id DESC LIMIT 1`, uid).Scan(&id)
	if errors.Is(err, sql.ErrNoRows) {
		return 0, nil
	}
	return id, err
}

func (a *App) buildState(ctx context.Context, uid int64) (*stateDTO, error) {
	snap := &stateDTO{
		CompletedFamilies: []string{},
		CollectedMonsters: []string{},
		Progress:          map[string]progressDTO{},
		Stats: statsDTO{
			WeeklyMinutes:    make([]float64, 7),
			DueReviewWordIDs: []string{},
		},
	}

	var phone, nickname string
	var createdAt time.Time
	if err := a.db.QueryRowContext(ctx,
		`SELECT phone, nickname, created_at FROM app_user WHERE id = ?`, uid).
		Scan(&phone, &nickname, &createdAt); err != nil {
		return nil, err
	}
	snap.User = userDTO{ID: uid, PhoneMasked: maskPhone(phone), Nickname: nickname, CreatedAt: formatTS(createdAt)}

	if err := a.db.QueryRowContext(ctx,
		`SELECT COUNT(*) FROM word WHERE is_published = 1`).Scan(&snap.Stats.TotalWordCount); err != nil {
		return nil, err
	}

	var child childDTO
	var lastFamily, lastWord string
	var lastStage int
	err := a.db.QueryRowContext(ctx,
		`SELECT id, avatar_code, nickname, age, daily_limit_min, last_family_code, last_word_spelling, last_stage
		 FROM user_child WHERE user_id = ? AND is_active = 1 ORDER BY id DESC LIMIT 1`, uid).
		Scan(&child.ID, &child.AvatarCode, &child.Nickname, &child.Age, &child.DailyLimitMin, &lastFamily, &lastWord, &lastStage)
	if errors.Is(err, sql.ErrNoRows) {
		return snap, nil
	}
	if err != nil {
		return nil, err
	}
	snap.Child = &child
	if lastFamily != "" && lastWord != "" {
		if lastStage < 1 || lastStage > 7 {
			lastStage = 1
		}
		snap.LearningPosition = &learningPositionDTO{FamilyCode: lastFamily, WordSpelling: lastWord, Stage: lastStage}
	}

	rows, err := a.db.QueryContext(ctx,
		`SELECT f.code, m.code
		 FROM user_monster um
		 JOIN word_family f ON f.id = um.family_id
		 JOIN monster m ON m.id = um.monster_id
		 WHERE um.user_id = ? AND um.child_id = ?
		 ORDER BY f.sort_order`, uid, child.ID)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var familyCode, monsterCode string
		if err := rows.Scan(&familyCode, &monsterCode); err != nil {
			rows.Close()
			return nil, err
		}
		snap.CompletedFamilies = append(snap.CompletedFamilies, familyCode)
		snap.CollectedMonsters = append(snap.CollectedMonsters, monsterCode)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}

	now := time.Now().UTC()
	rows, err = a.db.QueryContext(ctx,
		`SELECT w.spelling, p.status, p.correct_count, p.wrong_count, p.streak_count, p.spell_count,
		        p.review_interval_days, p.next_review_at, p.mastery_score
		 FROM word_progress p
		 JOIN word w ON w.id = p.word_id
		 WHERE p.user_id = ? AND p.child_id = ?
		 ORDER BY w.id`, uid, child.ID)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var item progressDTO
		var nextReview time.Time
		if err := rows.Scan(&item.WordID, &item.Status, &item.CorrectCount, &item.WrongCount,
			&item.StreakCount, &item.SpellCount, &item.ReviewIntervalDays, &nextReview, &item.MasteryScore); err != nil {
			rows.Close()
			return nil, err
		}
		item.NextReviewAt = formatTSNull(&nextReview)
		snap.Progress[item.WordID] = item
		if item.Status >= 1 {
			snap.Stats.LearnedWordCount++
		}
		if item.Status == 2 {
			snap.Stats.MasteredWordCount++
		}
		if item.Status >= 1 && !nextReview.After(now) {
			snap.Stats.DueReviewWordIDs = append(snap.Stats.DueReviewWordIDs, item.WordID)
		}
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}

	if err := a.fillTimeStats(ctx, snap, uid, child.ID); err != nil {
		return nil, err
	}
	return snap, nil
}

func (a *App) fillTimeStats(ctx context.Context, snap *stateDTO, uid, childID int64) error {
	nowCST := time.Now().In(cstLoc)
	todayStartCST := time.Date(nowCST.Year(), nowCST.Month(), nowCST.Day(), 0, 0, 0, 0, cstLoc)
	daysFromMonday := (int(nowCST.Weekday()) + 6) % 7
	weekStartCST := todayStartCST.AddDate(0, 0, -daysFromMonday)
	weekEndCST := weekStartCST.AddDate(0, 0, 7)

	rows, err := a.db.QueryContext(ctx,
		`SELECT started_at, duration_sec
		 FROM play_session
		 WHERE user_id = ? AND child_id = ? AND started_at >= ? AND started_at < ?
		 ORDER BY started_at`, uid, childID, weekStartCST.UTC(), weekEndCST.UTC())
	if err != nil {
		return err
	}
	defer rows.Close()

	daySeconds := make([]int, 7)
	todayIndex := daysFromMonday
	for rows.Next() {
		var startedAt time.Time
		var seconds int
		if err := rows.Scan(&startedAt, &seconds); err != nil {
			return err
		}
		local := startedAt.In(cstLoc)
		idx := int(time.Date(local.Year(), local.Month(), local.Day(), 0, 0, 0, 0, cstLoc).Sub(weekStartCST).Hours() / 24)
		if idx >= 0 && idx < 7 {
			daySeconds[idx] += seconds
		}
	}
	if err := rows.Err(); err != nil {
		return err
	}
	totalSeconds := 0
	for i, sec := range daySeconds {
		snap.Stats.WeeklyMinutes[i] = float64(sec) / 60.0
		totalSeconds += sec
	}
	snap.Stats.MinutesThisWeek = totalSeconds / 60
	snap.Stats.TodayMinutes = daySeconds[todayIndex] / 60
	return nil
}

// MARK: - 孩子档案

type profileRequest struct {
	AvatarCode    string `json:"avatar_code"`
	Nickname      string `json:"nickname"`
	Age           int    `json:"age"`
	DailyLimitMin int    `json:"daily_limit_min"`
}

func (a *App) handleProfile(w http.ResponseWriter, r *http.Request, uid int64) {
	var req profileRequest
	if err := readJSON(r, &req); err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, "请求参数不对")
		return
	}
	switch req.AvatarCode {
	case "teal", "pink", "purple", "orange":
	default:
		fail(w, http.StatusBadRequest, codeBadRequest, "头像不正确")
		return
	}
	if req.Age < 3 || req.Age > 6 {
		fail(w, http.StatusBadRequest, codeBadRequest, "年龄需在 3-6 岁之间")
		return
	}
	if req.DailyLimitMin < 5 {
		req.DailyLimitMin = 5
	}
	if req.DailyLimitMin > 60 {
		req.DailyLimitMin = 60
	}
	nickname := strings.TrimSpace(req.Nickname)
	if len([]rune(nickname)) > 16 {
		nickname = string([]rune(nickname)[:16])
	}

	now := time.Now().UTC()
	childID, err := a.activeChildID(r.Context(), uid)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	if childID == 0 {
		_, err = a.db.ExecContext(r.Context(),
			`INSERT INTO user_child (user_id, avatar_code, nickname, age, daily_limit_min, is_active, created_at, updated_at)
			 VALUES (?, ?, ?, ?, ?, 1, ?, ?)`,
			uid, req.AvatarCode, nickname, req.Age, req.DailyLimitMin, now, now)
	} else {
		_, err = a.db.ExecContext(r.Context(),
			`UPDATE user_child SET avatar_code = ?, nickname = ?, age = ?, daily_limit_min = ?, updated_at = ?
			 WHERE id = ? AND user_id = ?`,
			req.AvatarCode, nickname, req.Age, req.DailyLimitMin, now, childID, uid)
	}
	if err != nil {
		log.Printf("保存档案失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	a.respondState(w, r, uid)
}

// MARK: - 学习进度

type progressRequest struct {
	WordSpelling string `json:"word_spelling"`
	Correct      bool   `json:"correct"`
	Stage        int    `json:"stage"`
	DurationMs   int    `json:"duration_ms"`
}

func (a *App) handleProgress(w http.ResponseWriter, r *http.Request, uid int64) {
	var req progressRequest
	if err := readJSON(r, &req); err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, "请求参数不对")
		return
	}
	spelling := strings.ToLower(strings.TrimSpace(req.WordSpelling))
	if spelling == "" {
		fail(w, http.StatusBadRequest, codeBadRequest, "单词不能为空")
		return
	}
	if req.Stage < 1 || req.Stage > 5 {
		req.Stage = 1
	}
	if req.DurationMs < 0 {
		req.DurationMs = 0
	}
	if req.DurationMs > 600000 {
		req.DurationMs = 600000
	}

	childID, err := a.activeChildID(r.Context(), uid)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "读取失败")
		return
	}
	if childID == 0 {
		fail(w, http.StatusConflict, codeConflict, "请先创建孩子档案")
		return
	}

	var wordID int
	if err := a.db.QueryRowContext(r.Context(),
		`SELECT id FROM word WHERE spelling = ? AND is_published = 1`, spelling).Scan(&wordID); err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, "单词不存在")
		return
	}

	now := time.Now().UTC()
	tx, err := a.db.BeginTx(r.Context(), nil)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	defer tx.Rollback()

	var status, correctCount, wrongCount, streakCount, spellCount, intervalDays, mastery int
	var existingID int64
	err = tx.QueryRowContext(r.Context(),
		`SELECT id, status, correct_count, wrong_count, streak_count, spell_count, review_interval_days, mastery_score
		 FROM word_progress WHERE child_id = ? AND word_id = ? FOR UPDATE`, childID, wordID).
		Scan(&existingID, &status, &correctCount, &wrongCount, &streakCount, &spellCount, &intervalDays, &mastery)
	hasRow := err == nil
	if err != nil && !errors.Is(err, sql.ErrNoRows) {
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}

	ladder := []int{1, 3, 7, 15, 30}
	if req.Correct {
		correctCount++
		if req.Stage == 2 {
			spellCount++
		}
		streakCount++
		idx := streakCount - 1
		if idx >= len(ladder) {
			idx = len(ladder) - 1
		}
		intervalDays = ladder[idx]
		mastery += 25
		if mastery > 100 {
			mastery = 100
		}
		if mastery >= 80 && streakCount >= 3 {
			status = 2
		} else {
			status = 1
		}
	} else {
		wrongCount++
		streakCount = 0
		intervalDays = 1
		mastery -= 10
		if mastery < 0 {
			mastery = 0
		}
		if status == 2 && mastery >= 80 {
			status = 2
		} else {
			status = 1
		}
	}
	nextReview := now.AddDate(0, 0, intervalDays)

	if hasRow {
		_, err = tx.ExecContext(r.Context(),
			`UPDATE word_progress
			 SET status = ?, correct_count = ?, wrong_count = ?, streak_count = ?, spell_count = ?,
			     review_interval_days = ?, next_review_at = ?, mastery_score = ?,
			     last_practiced_at = ?, updated_at = ?
			 WHERE id = ?`,
			status, correctCount, wrongCount, streakCount, spellCount, intervalDays, nextReview, mastery, now, now, existingID)
	} else {
		_, err = tx.ExecContext(r.Context(),
			`INSERT INTO word_progress
			 (user_id, child_id, word_id, status, correct_count, wrong_count, streak_count, spell_count,
			  review_interval_days, next_review_at, mastery_score, last_practiced_at, created_at, updated_at)
			 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
			uid, childID, wordID, status, correctCount, wrongCount, streakCount, spellCount,
			intervalDays, nextReview, mastery, now, now, now)
	}
	if err != nil {
		log.Printf("保存进度失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	isCorrect := 0
	if req.Correct {
		isCorrect = 1
	}
	if _, err := tx.ExecContext(r.Context(),
		`INSERT INTO learning_log (user_id, child_id, word_id, stage, is_correct, duration_ms, client_time, created_at)
		 VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
		uid, childID, wordID, req.Stage, isCorrect, req.DurationMs, now, now); err != nil {
		log.Printf("写学习日志失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	if err := tx.Commit(); err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	a.respondState(w, r, uid)
}

// MARK: - 上次学习位置

type learningPositionRequest struct {
	FamilyCode   string `json:"family_code"`
	WordSpelling string `json:"word_spelling"`
	Stage        int    `json:"stage"`
}

func (a *App) handleLearningPosition(w http.ResponseWriter, r *http.Request, uid int64) {
	var req learningPositionRequest
	if err := readJSON(r, &req); err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, "请求参数不对")
		return
	}
	childID, err := a.activeChildID(r.Context(), uid)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "读取失败")
		return
	}
	if childID == 0 {
		fail(w, http.StatusConflict, codeConflict, "请先创建孩子档案")
		return
	}
	code := strings.ToLower(strings.TrimSpace(req.FamilyCode))
	spelling := strings.ToLower(strings.TrimSpace(req.WordSpelling))
	if code == "" || spelling == "" {
		_, err = a.db.ExecContext(r.Context(),
			`UPDATE user_child SET last_family_code = '', last_word_spelling = '', last_stage = 1, updated_at = ? WHERE id = ? AND user_id = ?`,
			time.Now().UTC(), childID, uid)
		if err != nil {
			fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
			return
		}
		a.respondState(w, r, uid)
		return
	}
	if req.Stage < 1 || req.Stage > 7 {
		req.Stage = 1
	}
	var exists int
	if err := a.db.QueryRowContext(r.Context(),
		`SELECT 1 FROM word w JOIN word_family f ON f.id = w.family_id
		 WHERE f.code = ? AND w.spelling = ? AND f.is_published = 1 AND w.is_published = 1`, code, spelling).Scan(&exists); err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, "单词不存在")
		return
	}
	if _, err := a.db.ExecContext(r.Context(),
		`UPDATE user_child SET last_family_code = ?, last_word_spelling = ?, last_stage = ?, updated_at = ? WHERE id = ? AND user_id = ?`,
		code, spelling, req.Stage, time.Now().UTC(), childID, uid); err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	a.respondState(w, r, uid)
}

// MARK: - 通关词族 + 收集怪物

type completeFamilyRequest struct {
	FamilyCode  string `json:"family_code"`
	PlayMinutes int    `json:"play_minutes"`
}

func (a *App) handleCompleteFamily(w http.ResponseWriter, r *http.Request, uid int64) {
	var req completeFamilyRequest
	if err := readJSON(r, &req); err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, "请求参数不对")
		return
	}
	code := strings.ToLower(strings.TrimSpace(req.FamilyCode))
	if code == "" {
		fail(w, http.StatusBadRequest, codeBadRequest, "词族不能为空")
		return
	}
	if req.PlayMinutes <= 0 {
		req.PlayMinutes = 3
	}
	if req.PlayMinutes > 30 {
		req.PlayMinutes = 30
	}
	childID, err := a.activeChildID(r.Context(), uid)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "读取失败")
		return
	}
	if childID == 0 {
		fail(w, http.StatusConflict, codeConflict, "请先创建孩子档案")
		return
	}

	var familyID, monsterID int
	if err := a.db.QueryRowContext(r.Context(),
		`SELECT id, monster_id FROM word_family WHERE code = ? AND is_published = 1`, code).
		Scan(&familyID, &monsterID); err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, "词族不存在")
		return
	}

	now := time.Now().UTC()
	tx, err := a.db.BeginTx(r.Context(), nil)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	defer tx.Rollback()

	if _, err := tx.ExecContext(r.Context(),
		`INSERT INTO user_monster (user_id, child_id, monster_id, family_id, unlocked_at, created_at, updated_at)
		 VALUES (?, ?, ?, ?, ?, ?, ?)
		 ON DUPLICATE KEY UPDATE updated_at = ?`,
		uid, childID, monsterID, familyID, now, now, now, now); err != nil {
		log.Printf("收集怪物失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	if _, err := tx.ExecContext(r.Context(),
		`INSERT INTO play_session (user_id, child_id, family_id, started_at, ended_at, duration_sec, words_learned, words_reviewed, created_at, updated_at)
		 VALUES (?, ?, ?, ?, ?, ?, 3, 0, ?, ?)`,
		uid, childID, familyID, now.Add(-time.Duration(req.PlayMinutes)*time.Minute), now, req.PlayMinutes*60, now, now); err != nil {
		log.Printf("记录时长失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	if _, err := tx.ExecContext(r.Context(),
		`UPDATE user_child SET last_family_code = '', last_word_spelling = '', last_stage = 1, updated_at = ? WHERE id = ? AND user_id = ?`,
		now, childID, uid); err != nil {
		log.Printf("清空学习位置失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	if err := tx.Commit(); err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	a.respondState(w, r, uid)
}

// MARK: - 游玩时长

type sessionRequest struct {
	Minutes    int    `json:"minutes"`
	FamilyCode string `json:"family_code"`
}

func (a *App) handleSession(w http.ResponseWriter, r *http.Request, uid int64) {
	var req sessionRequest
	if err := readJSON(r, &req); err != nil {
		fail(w, http.StatusBadRequest, codeBadRequest, "请求参数不对")
		return
	}
	if req.Minutes <= 0 {
		req.Minutes = 1
	}
	if req.Minutes > 30 {
		req.Minutes = 30
	}
	childID, err := a.activeChildID(r.Context(), uid)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "读取失败")
		return
	}
	if childID == 0 {
		fail(w, http.StatusConflict, codeConflict, "请先创建孩子档案")
		return
	}
	var familyID int
	code := strings.ToLower(strings.TrimSpace(req.FamilyCode))
	if code != "" {
		_ = a.db.QueryRowContext(r.Context(), `SELECT id FROM word_family WHERE code = ?`, code).Scan(&familyID)
	}
	now := time.Now().UTC()
	if _, err := a.db.ExecContext(r.Context(),
		`INSERT INTO play_session (user_id, child_id, family_id, started_at, ended_at, duration_sec, words_learned, words_reviewed, created_at, updated_at)
		 VALUES (?, ?, ?, ?, ?, ?, 0, 0, ?, ?)`,
		uid, childID, familyID, now.Add(-time.Duration(req.Minutes)*time.Minute), now, req.Minutes*60, now, now); err != nil {
		log.Printf("记录时长失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "保存失败")
		return
	}
	a.respondState(w, r, uid)
}

func (a *App) handleResetProgress(w http.ResponseWriter, r *http.Request, uid int64) {
	childID, err := a.activeChildID(r.Context(), uid)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "读取失败")
		return
	}
	if childID == 0 {
		a.respondState(w, r, uid)
		return
	}
	tx, err := a.db.BeginTx(r.Context(), nil)
	if err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "重置失败")
		return
	}
	defer tx.Rollback()
	for _, table := range []string{"learning_log", "word_progress", "user_monster", "play_session"} {
		if _, err := tx.ExecContext(r.Context(), "DELETE FROM "+table+" WHERE user_id = ? AND child_id = ?", uid, childID); err != nil {
			fail(w, http.StatusInternalServerError, codeServerError, "重置失败")
			return
		}
	}
	if _, err := tx.ExecContext(r.Context(),
		`UPDATE user_child SET last_family_code = '', last_word_spelling = '', last_stage = 1, updated_at = ? WHERE id = ? AND user_id = ?`,
		time.Now().UTC(), childID, uid); err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "重置失败")
		return
	}
	if err := tx.Commit(); err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "重置失败")
		return
	}
	a.respondState(w, r, uid)
}

func (a *App) handleState(w http.ResponseWriter, r *http.Request, uid int64) {
	a.respondState(w, r, uid)
}

func (a *App) respondState(w http.ResponseWriter, r *http.Request, uid int64) {
	snap, err := a.buildState(r.Context(), uid)
	if err != nil {
		log.Printf("读取状态失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "读取数据失败")
		return
	}
	ok(w, snap)
}