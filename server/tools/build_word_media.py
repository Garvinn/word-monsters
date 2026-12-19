#!/usr/bin/env python3
"""为词库生成描边透明 PNG 图片、儿童英语发音 MP3，并输出媒体地址更新 SQL。

用法:
  PYTHONPATH=/tmp/wm_pylibs python3 server/tools/build_word_media.py \
      --source "/Users/garvin/work/word-monsters-design-package/幼儿英语单词卡/幼儿英语单词卡" \
      --images server/uploads/images --audio server/uploads/audio --sql server/word_media_update.sql
"""
import argparse
import asyncio
import json
import os
import shutil
import sys

sys.path.insert(0, os.path.dirname(__file__))
from import_wordbank import CATEGORIES, FOLDER_SPELLING_OVERRIDES, SPELLING_OVERRIDES

# 单个字母直接读字母名（A、B、C…），不使用拼音式拼读发音
LETTER_NAMES = {chr(ord("a") + i): chr(ord("A") + i) for i in range(26)}


# 卡通风格的固定提示语音（中文：活泼童声 Xiaoyi；英文单词：Cute 童声 Ana，更贴合小朋友听感）
EN_VOICE = "en-US-AnaNeural"
EN_RATE = "-4%"
EN_PITCH = "+0Hz"

ZH_VOICE = "zh-CN-XiaoyiNeural"
ZH_RATE = "-2%"
ZH_PITCH = "+8Hz"

UI_JOBS = {
    "tutorial_1": "你好！来认识你的单词朋友吧！点蓝色小喇叭听一听发音。",
    "tutorial_2": "拖动字母！把字母拖进空着的小方框里。",
    "tutorial_3": "喂喂小怪物！拼完一个单词就能喂饱新朋友。",
    "spelling_round": "真棒！再来一遍吧！",
    "great_job": "你完成啦！真棒！",
    "collect_done": "太棒了！新朋友收集成功！",
    "review_correct": "答对啦！",
    "review_done": "太棒了，复习完成！",
    "try_again": "再试一次。",
    "home_locked": "先完成前面的单词主题吧。",
    "home_break": "休息一下吧！今天你已经很棒了。",
    "album_hello": "你好！我是你的单词朋友！",
    "album_locked": "完成这个主题就能收集我啦。",
}


def spelling_for(folder, stem):
    if (folder, stem) in FOLDER_SPELLING_OVERRIDES:
        return FOLDER_SPELLING_OVERRIDES[(folder, stem)]
    return SPELLING_OVERRIDES.get(stem, stem)


def outline_image(im, size=384):
    from PIL import Image, ImageFilter

    im = im.convert("RGBA").resize((size, size), Image.LANCZOS)
    alpha = im.getchannel("A")

    def dilate(mask, radius):
        return mask.filter(ImageFilter.GaussianBlur(radius / 1.8)).point(lambda v: 255 if v > 18 else 0)

    def scaled(px):
        return max(2, round(px * size / 512))

    outer = dilate(alpha, scaled(11))
    white = dilate(alpha, scaled(8))
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    dark = Image.new("RGBA", (size, size), (38, 28, 22, 255))
    dark.putalpha(outer.point(lambda v: int(v * 0.55)))
    out = Image.alpha_composite(out, dark)
    wl = Image.new("RGBA", (size, size), (255, 255, 255, 255))
    wl.putalpha(white)
    out = Image.alpha_composite(out, wl)
    out = Image.alpha_composite(out, im)
    return out


async def synth_all(jobs, voice=EN_VOICE, rate=EN_RATE, pitch=EN_PITCH):
    import edge_tts

    sem = asyncio.Semaphore(6)
    failed = []

    async def one(text, path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        for attempt in range(4):
            try:
                async with sem:
                    c = edge_tts.Communicate(text, voice=voice, rate=rate, pitch=pitch)
                    await c.save(path)
                if os.path.getsize(path) > 800:
                    return
            except Exception as e:
                if attempt == 3:
                    failed.append((text, path, repr(e)))
                await asyncio.sleep(0.6 * (attempt + 1))

    await asyncio.gather(*(one(t, p) for t, p in jobs))
    return failed


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", required=True)
    ap.add_argument("--images", required=True)
    ap.add_argument("--audio", required=True)
    ap.add_argument("--sql", required=True)
    ap.add_argument("--size", type=int, default=384)
    ap.add_argument("--skip-images", action="store_true", help="只重新生成音频，不重写图片")
    args = ap.parse_args()

    from PIL import Image

    src = os.path.abspath(args.source)
    images_root = os.path.abspath(args.images)
    audio_root = os.path.abspath(args.audio)
    sql_lines = ["-- 由 tools/build_word_media.py 生成：仅更新图片和发音地址，不动学习进度", "SET NAMES utf8mb4;", "START TRANSACTION;"]
    jobs = []
    count_img = 0
    count_audio_copied = 0
    for folder, code, title_en, title_cn in CATEGORIES:
        folder_path = os.path.join(src, folder)
        stems = sorted(f[:-4] for f in os.listdir(folder_path) if f.lower().endswith(".png") and not f.startswith("."))
        for stem in stems:
            if not args.skip_images:
                im = Image.open(os.path.join(folder_path, stem + ".png"))
                out_im = outline_image(im, args.size)
                out_dir = os.path.join(images_root, folder)
                os.makedirs(out_dir, exist_ok=True)
                out_im.save(os.path.join(out_dir, stem + ".png"), optimize=True)
                count_img += 1

            spelling = spelling_for(folder, stem)
            audio_dir = os.path.join(audio_root, folder)
            audio_path = os.path.join(audio_dir, stem + ".mp3")
            os.makedirs(audio_dir, exist_ok=True)
            # 源素材文件夹里与图片同名的 mp3 就是该单词的发音，直接使用，不再重新 TTS
            source_audio = os.path.join(folder_path, stem + ".mp3")
            if os.path.exists(source_audio):
                shutil.copyfile(source_audio, audio_path)
                count_audio_copied += 1
            else:
                jobs.append((spelling, audio_path))

            sql_sp = spelling.replace("'", "''")
            img_url = f"/v1/word-image/{folder}/{stem}.png"
            aud_url = f"/v1/word-audio/{folder}/{stem}.mp3"
            sql_lines.append(f"UPDATE word SET image_url='{img_url}', audio_url='{aud_url}' WHERE spelling='{sql_sp}';")

    # 26 个字母的字母名发音：优先使用 voice-samples/letters 里现成的 letter_x_name.mp3
    ph_dir = os.path.join(audio_root, "phonics")
    os.makedirs(ph_dir, exist_ok=True)
    letter_root = os.path.join(src, "voice-samples", "letters")
    for letter, text in LETTER_NAMES.items():
        dst = os.path.join(ph_dir, letter + ".mp3")
        provided = os.path.join(letter_root, f"letter_{letter}_name.mp3")
        if os.path.exists(provided):
            shutil.copyfile(provided, dst)
            count_audio_copied += 1
        else:
            jobs.append((text, dst))

    failed = asyncio.run(synth_all(jobs))
    if failed:
        print("SYNTH FAILED (EN):", failed)
        raise SystemExit(1)

    # 固定中文提示语音（卡通活泼女声），放至 uploads/audio/ui/<key>.mp3
    ui_dir = os.path.join(audio_root, "ui")
    os.makedirs(ui_dir, exist_ok=True)
    ui_jobs = [(text, os.path.join(ui_dir, key + ".mp3")) for key, text in UI_JOBS.items()]
    failed = asyncio.run(synth_all(ui_jobs, voice=ZH_VOICE, rate=ZH_RATE, pitch=ZH_PITCH))
    if failed:
        print("SYNTH FAILED (ZH):", failed)
        raise SystemExit(1)

    sql_lines.append("COMMIT;")
    sql_lines.append("SELECT COUNT(*) AS words_with_audio, SUM(audio_url <> '') AS audio_ready FROM word;")
    with open(args.sql, "w", encoding="utf-8") as f:
        f.write("\n".join(sql_lines) + "\n")
    print(f"images={count_img} copied_audio={count_audio_copied} synth_audio={len(jobs)} sql={args.sql}")


if __name__ == "__main__":
    main()
