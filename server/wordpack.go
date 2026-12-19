package main

import (
	"log"
	"net/http"
	"os"
	"path/filepath"
	"strings"
)

type packWordDTO struct {
	ID       string `json:"id"`
	Spelling string `json:"spelling"`
	Meaning  string `json:"meaning"`
	Image    string `json:"image"`
	ImageURL string `json:"image_url"`
	Emoji    string `json:"emoji"`
	Audio    string `json:"audio"`
}

type packFamilyDTO struct {
	ID           string        `json:"id"`
	Title        string        `json:"title"`
	TitleCN      string        `json:"title_cn"`
	Monster      string        `json:"monster"`
	MonsterImage string        `json:"monster_image"`
	MonsterName  string        `json:"monster_name"`
	Words        []packWordDTO `json:"words"`
}

type wordPackDTO struct {
	Families []packFamilyDTO `json:"families"`
}

// 词库完全来自数据库，后台/数据库新增或修改单词后客户端重新拉取即可生效。
func (a *App) handleWordPack(w http.ResponseWriter, r *http.Request, uid int64) {
	w.Header().Set("Cache-Control", "no-store")
	families := []packFamilyDTO{}
	index := map[int]int{}

	rows, err := a.db.QueryContext(r.Context(),
		`SELECT f.id, f.code, f.title_en, f.title_cn, m.code, m.image_url, m.name
		 FROM word_family f
		 JOIN monster m ON m.id = f.monster_id
		 WHERE f.is_published = 1
		 ORDER BY f.sort_order, f.id`)
	if err != nil {
		log.Printf("读取词库分类失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "读取词库失败")
		return
	}
	for rows.Next() {
		var fid int
		var item packFamilyDTO
		if err := rows.Scan(&fid, &item.ID, &item.Title, &item.TitleCN, &item.Monster, &item.MonsterImage, &item.MonsterName); err != nil {
			rows.Close()
			fail(w, http.StatusInternalServerError, codeServerError, "读取词库失败")
			return
		}
		item.Words = []packWordDTO{}
		index[fid] = len(families)
		families = append(families, item)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "读取词库失败")
		return
	}

	wordRows, err := a.db.QueryContext(r.Context(),
		`SELECT w.family_id, w.spelling, w.meaning_cn, w.image_url, w.audio_url
		 FROM word w
		 JOIN word_family f ON f.id = w.family_id
		 WHERE w.is_published = 1 AND f.is_published = 1
		 ORDER BY f.sort_order, f.id, w.sort_order, w.id`)
	if err != nil {
		log.Printf("读取词库单词失败: %v", err)
		fail(w, http.StatusInternalServerError, codeServerError, "读取词库失败")
		return
	}
	for wordRows.Next() {
		var fid int
		var spelling, meaning, imageURL, audio string
		if err := wordRows.Scan(&fid, &spelling, &meaning, &imageURL, &audio); err != nil {
			wordRows.Close()
			fail(w, http.StatusInternalServerError, codeServerError, "读取词库失败")
			return
		}
		pos, ok := index[fid]
		if !ok {
			continue
		}
		families[pos].Words = append(families[pos].Words, packWordDTO{
			ID:       spelling,
			Spelling: spelling,
			Meaning:  meaning,
			Image:    "",
			ImageURL: imageURL,
			Emoji:    "",
			Audio:    audio,
		})
	}
	wordRows.Close()
	if err := wordRows.Err(); err != nil {
		fail(w, http.StatusInternalServerError, codeServerError, "读取词库失败")
		return
	}

	ok(w, wordPackDTO{Families: families})
}

// 单词图片：公开只读，供客户端 AsyncImage 加载（也支持直接填外链到 word.image_url）。
func (a *App) handleWordImage(w http.ResponseWriter, r *http.Request) {
	a.serveUpload(w, r, "/v1/word-image/", "images")
}

// 单词发音：公开只读，返回儿童英语录音 mp3；数据库 audio_url 为空时客户端回退系统语音。
func (a *App) handleWordAudio(w http.ResponseWriter, r *http.Request) {
	a.serveUpload(w, r, "/v1/word-audio/", "audio")
}

func (a *App) serveUpload(w http.ResponseWriter, r *http.Request, prefix, dir string) {
	rel := strings.TrimPrefix(r.URL.Path, prefix)
	rel = filepath.ToSlash(rel)
	if rel == "" || strings.Contains(rel, "..") {
		http.NotFound(w, r)
		return
	}
	base := filepath.Join(a.cfg.UploadDir, dir)
	full := filepath.Join(base, filepath.FromSlash(rel))
	clean, err := filepath.Abs(full)
	if err != nil || !strings.HasPrefix(clean, base+string(os.PathSeparator)) {
		http.NotFound(w, r)
		return
	}
	if info, err := os.Stat(clean); err != nil || info.IsDir() {
		http.NotFound(w, r)
		return
	}
	switch strings.ToLower(filepath.Ext(clean)) {
	case ".mp3":
		w.Header().Set("Content-Type", "audio/mpeg")
	case ".png":
		w.Header().Set("Content-Type", "image/png")
	case ".jpg", ".jpeg":
		w.Header().Set("Content-Type", "image/jpeg")
	}
	w.Header().Set("Cache-Control", "public, max-age=86400")
	http.ServeFile(w, r, clean)
}
