#!/usr/bin/env python3
"""把「幼儿英语单词卡」目录导入 Word Monsters 数据库。

用法:
  python3 import_wordbank.py --source <单词卡根目录> --images <输出图片目录> --sql <输出SQL文件>
效果:
  - 每张 png 压成 512x512 jpg，放到 <输出图片目录>/<分类目录>/<单词>.jpg
  - 生成清空并重新写入 monster / word_family / word 的 SQL
"""
import argparse
import os
import shutil
import subprocess
import unicodedata

CATEGORIES = [
    ("01_family", "family", "Family", "家人"),
    ("02_body", "body", "Body", "身体"),
    ("03_colors", "colors", "Colors", "颜色"),
    ("04_numbers", "numbers", "Numbers", "数字"),
    ("05_animals", "animals", "Animals", "动物"),
    ("06_fruits", "fruits", "Fruits", "水果"),
    ("07_food", "food", "Food", "食物"),
    ("08_tableware", "tableware", "Things", "日用品"),
    ("09_clothes", "clothes", "Clothes", "衣服"),
    ("10_toys", "toys", "Toys", "玩具"),
    ("11_transport", "transport", "Transport", "交通"),
    ("12_shapes", "shapes", "Shapes", "形状"),
    ("13_nature", "nature", "Nature", "自然"),
    ("14_actions", "actions", "Actions", "动作"),
    ("15_adjectives", "adjectives", "Words", "形容词"),
    ("16_politeness", "politeness", "Politeness", "礼貌用语"),
]

FOLDER_SPELLING_OVERRIDES = {
    ("06_fruits", "orange"): "orange fruit",
}

SPELLING_OVERRIDES = {
    "ice_cream": "ice cream",
    "good_morning": "good morning",
    "good_night": "good night",
    "thank_you": "thank you",
    "bye_bye": "bye-bye",
    "whats_this": "what's this",
    "all_done": "all done",
}

MEANINGS = {
    # 01_family
    "baby": "宝宝", "boy": "男孩", "brother": "哥哥", "daddy": "爸爸", "family": "家庭",
    "friend": "朋友", "girl": "女孩", "grandma": "奶奶", "grandpa": "爷爷", "mommy": "妈妈", "sister": "姐姐",
    # 02_body
    "arm": "手臂", "ear": "耳朵", "eye": "眼睛", "face": "脸", "finger": "手指", "foot": "脚",
    "hair": "头发", "hand": "手", "head": "头", "knee": "膝盖", "leg": "腿", "mouth": "嘴巴",
    "nose": "鼻子", "toe": "脚趾", "tooth": "牙齿", "tummy": "肚子",
    # 03_colors
    "black": "黑色", "blue": "蓝色", "brown": "棕色", "green": "绿色", "orange": "橙色",
    "pink": "粉色", "purple": "紫色", "red": "红色", "white": "白色", "yellow": "黄色",
    # 04_numbers
    "eight": "八", "five": "五", "four": "四", "nine": "九", "one": "一",
    "seven": "七", "six": "六", "ten": "十", "three": "三", "two": "二",
    # 05_animals
    "bear": "熊", "bee": "蜜蜂", "bird": "鸟", "butterfly": "蝴蝶", "cat": "猫", "chicken": "小鸡",
    "cow": "奶牛", "dog": "狗", "duck": "鸭子", "elephant": "大象", "fish": "鱼", "frog": "青蛙",
    "horse": "马", "lion": "狮子", "monkey": "猴子", "panda": "熊猫", "pig": "猪", "rabbit": "兔子",
    "sheep": "绵羊", "tiger": "老虎",
    # 06_fruits
    "apple": "苹果", "banana": "香蕉", "carrot": "胡萝卜", "corn": "玉米", "cucumber": "黄瓜",
    "grape": "葡萄", "lemon": "柠檬", "mango": "芒果", "mushroom": "蘑菇", "peach": "桃子",
    "pear": "梨", "potato": "土豆", "strawberry": "草莓", "tomato": "西红柿", "watermelon": "西瓜", "orange fruit": "橙子",
    # 07_food
    "bread": "面包", "cake": "蛋糕", "candy": "糖果", "cookie": "饼干", "egg": "鸡蛋",
    "ice cream": "冰淇淋", "juice": "果汁", "meat": "肉", "milk": "牛奶", "noodles": "面条",
    "rice": "米饭", "soup": "汤", "water": "水",
    # 08_tableware
    "bag": "书包", "bed": "床", "book": "书", "bottle": "瓶子", "bowl": "碗", "chair": "椅子",
    "chopsticks": "筷子", "clock": "时钟", "cup": "杯子", "door": "门", "fork": "叉子", "pen": "笔",
    "plate": "盘子", "spoon": "勺子", "table": "桌子", "umbrella": "雨伞", "window": "窗户",
    # 09_clothes
    "coat": "外套", "dress": "连衣裙", "gloves": "手套", "hat": "帽子", "jacket": "夹克",
    "pajamas": "睡衣", "pants": "裤子", "shirt": "衬衫", "shoes": "鞋子", "skirt": "裙子", "socks": "袜子",
    # 10_toys
    "ball": "球", "balloon": "气球", "blocks": "积木", "doll": "洋娃娃", "kite": "风筝",
    "puzzle": "拼图", "slide": "滑梯", "swing": "秋千", "toy": "玩具",
    # 11_transport
    "bike": "自行车", "boat": "小船", "bus": "公交车", "car": "小汽车", "fire_engine": "消防车",
    "plane": "飞机", "ship": "轮船", "taxi": "出租车", "train": "火车", "truck": "卡车",
    # 12_shapes
    "circle": "圆形", "heart": "爱心", "rectangle": "长方形", "square": "正方形", "star": "星星", "triangle": "三角形",
    # 13_nature
    "cloud": "云", "flower": "花", "grass": "草", "leaf": "树叶", "moon": "月亮", "mountain": "山",
    "rain": "雨", "river": "河流", "sea": "大海", "sky": "天空", "snow": "雪", "sun": "太阳",
    "tree": "树", "wind": "风",
    # 14_actions
    "brush": "刷牙", "clap": "拍手", "close": "关闭", "come": "来", "cry": "哭", "dance": "跳舞",
    "draw": "画画", "drink": "喝", "eat": "吃", "find": "找到", "give": "给", "go": "走", "hug": "拥抱",
    "jump": "跳", "kiss": "亲吻", "laugh": "笑", "listen": "听", "look": "看", "open": "打开",
    "play": "玩", "read": "读", "run": "跑", "sing": "唱歌", "sit": "坐", "sleep": "睡觉",
    "stand": "站立", "take": "拿", "walk": "走", "wash": "洗",
    # 15_adjectives
    "all done": "做完啦", "big": "大的", "clean": "干净的", "cold": "冷的", "dirty": "脏的",
    "down": "向下", "fast": "快的", "good": "好的", "happy": "开心的", "hot": "热的",
    "hungry": "饿的", "in": "在里面", "more": "更多", "off": "关掉", "on": "打开", "out": "在外面",
    "sad": "伤心的", "sleepy": "困的", "slow": "慢的", "small": "小的", "thirsty": "渴的",
    "tired": "累的", "up": "向上",
    # 16_politeness
    "bye-bye": "再见", "good morning": "早上好", "good night": "晚安", "hello": "你好", "hi": "嗨",
    "i": "我", "mine": "我的", "no": "不", "ok": "好的", "please": "请", "sorry": "对不起",
    "thank you": "谢谢", "what's this": "这是什么", "yes": "是的", "you": "你",
}

MONSTER_NAMES = ["Momo", "Lulu", "Bobo", "Nana"]
MONSTER_IMAGES = ["teal", "pink", "purple", "orange"]


def sql_str(s: str) -> str:
    return "'" + s.replace("\\", "\\\\").replace("'", "''") + "'"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", required=True)
    ap.add_argument("--images", required=True)
    ap.add_argument("--sql", required=True)
    args = ap.parse_args()

    src = os.path.abspath(args.source)
    images_root = os.path.abspath(args.images)
    os.makedirs(images_root, exist_ok=True)

    lines = [
        "-- 由 tools/import_wordbank.py 从「幼儿英语单词卡」生成",
        "SET NAMES utf8mb4;",
        "START TRANSACTION;",
        "DELETE FROM word_progress;",
        "DELETE FROM learning_log;",
        "DELETE FROM user_monster;",
        "DELETE FROM word;",
        "DELETE FROM word_family;",
        "DELETE FROM monster;",
        "ALTER TABLE monster AUTO_INCREMENT = 1;",
        "ALTER TABLE word_family AUTO_INCREMENT = 1;",
        "ALTER TABLE word AUTO_INCREMENT = 1;",
    ]

    monster_values = []
    family_values = []
    word_values = []
    missing = []
    seen = set()
    family_id = 0
    total_words = 0

    for idx, (folder, code, title_en, title_cn) in enumerate(CATEGORIES):
        folder_path = os.path.join(src, folder)
        if not os.path.isdir(folder_path):
            raise SystemExit(f"缺少分类目录: {folder_path}")
        monster_id = idx + 1
        monster_code = f"m{monster_id:02d}"
        monster_image = MONSTER_IMAGES[idx % len(MONSTER_IMAGES)]
        monster_name = MONSTER_NAMES[idx % len(MONSTER_NAMES)]
        monster_values.append(
            f"({monster_id}, {sql_str(monster_code)}, {sql_str(monster_name)}, {sql_str(monster_image)}, {sql_str('family:' + code)}, {monster_id})"
        )
        family_id += 1
        family_values.append(
            f"({family_id}, {sql_str(code)}, {sql_str(title_en)}, {sql_str(title_cn)}, {monster_id}, {family_id}, 1)"
        )

        out_dir = os.path.join(images_root, folder)
        os.makedirs(out_dir, exist_ok=True)
        pngs = sorted(f for f in os.listdir(folder_path) if f.lower().endswith(".png"))
        for order, fname in enumerate(pngs, 1):
            stem = os.path.splitext(fname)[0]
            spelling = FOLDER_SPELLING_OVERRIDES.get((folder, stem), SPELLING_OVERRIDES.get(stem, stem)).lower()
            if spelling in seen:
                raise SystemExit(f"重复拼写: {spelling} ({folder}/{fname})")
            seen.add(spelling)
            meaning = MEANINGS.get(spelling)
            if not meaning:
                missing.append(spelling)
                meaning = spelling
            jpg_name = f"{stem}.jpg"
            out_path = os.path.join(out_dir, jpg_name)
            subprocess.run([
                "sips", "-Z", "512", "-s", "format", "jpeg", "-s", "formatOptions", "82",
                os.path.join(folder_path, fname), "--out", out_path
            ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            image_url = f"/v1/word-image/{folder}/{jpg_name}"
            word_values.append(
                f"({family_id}, {sql_str(spelling)}, '', {sql_str(meaning)}, {sql_str(image_url)}, '', 1, {order}, 1)"
            )
            total_words += 1

    if missing:
        print("WARNING missing meanings:", missing)

    lines.append("INSERT INTO monster (id, code, name, image_url, unlock_rule, sort_order) VALUES\n  "
                 + ",\n  ".join(monster_values) + ";")
    lines.append("INSERT INTO word_family (id, code, title_en, title_cn, monster_id, sort_order, is_published) VALUES\n  "
                 + ",\n  ".join(family_values) + ";")
    lines.append("INSERT INTO word (family_id, spelling, phonetic, meaning_cn, image_url, audio_url, difficulty, sort_order, is_published) VALUES\n  "
                 + ",\n  ".join(word_values) + ";")
    lines.append("COMMIT;")

    os.makedirs(os.path.dirname(os.path.abspath(args.sql)), exist_ok=True)
    with open(args.sql, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print(f"families={len(family_values)} words={total_words} images={images_root} sql={args.sql}")


if __name__ == "__main__":
    main()
