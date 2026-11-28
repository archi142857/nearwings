"""영어 화면용 임시 도장을 만든다 (game/assets/ui/en/). 사용법: python3 -I tools/stamp_en.py

디자인 원본 도장(game/assets/ui/*.png = art/binoculars/, 1104 쌍안경·도장)의 틀(테두리, 잉크가 덜 묻은 옅은 칸)은
그대로 두고 한글 글자만 지운 뒤 영어 글자를 넣는다. 영어판 도장은 1단계 공개 전에 디자인 세션이 만든다(배치값 '도장.영어').
  동정 → ID(타원, 같은 크기), 사진 → PHOTO(둥근 네모를 가운데에서 18칸 늘림. 빈 칸의 점선 무늬가 6칸 주기라 맞춘다).
  큰 도장·빈 칸은 갈무리11 굵게, 도감 칸의 작은 도장은 갈무리7.
"""
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
UI = ROOT / "game/assets/ui"
OUT = UI / "en"
FONTS = ROOT / "game/assets/fonts"
BOLD = ImageFont.truetype(str(FONTS / "Galmuri11-Bold-ksx1001.ttf"), 12)
G7 = ImageFont.truetype(str(FONTS / "Galmuri7-ksx1001.ttf"), 8)
COL = {"seal": (0xC2, 0x54, 0x40), "photo": (0x44, 0x55, 0x8A), "slot": (0xD5, 0xCC, 0xB5)}
# (파일, 글자, 글꼴, 글자 색, 테두리 두께, 늘릴 칸)
JOBS = [
    ("stamp_dongjeong", "ID", BOLD, "seal", 2, 0),
    ("slot_dongjeong", "ID", BOLD, "slot", 2, 0),
    ("stamp_photo", "PHOTO", BOLD, "photo", 2, 18),
    ("slot_photo", "PHOTO", BOLD, "slot", 2, 18),
    ("mini_dongjeong", "ID", G7, "seal", 1, 0),
    ("mini_dongjeong_off", "ID", G7, "slot", 1, 0),
    ("mini_photo", "PHOTO", G7, "photo", 1, 12),
    ("mini_photo_off", "PHOTO", G7, "slot", 1, 12),
]


def outside(alpha: np.ndarray) -> np.ndarray:
    """그림 밖(투명하고 가장자리와 이어진 칸)."""
    h, w = alpha.shape
    out = np.zeros((h, w), bool)
    q = deque((y, x) for y in range(h) for x in range(w) if (y in (0, h - 1) or x in (0, w - 1)) and alpha[y, x] == 0)
    for y, x in q:
        out[y, x] = True
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            yy, xx = y + dy, x + dx
            if 0 <= yy < h and 0 <= xx < w and not out[yy, xx] and alpha[yy, xx] == 0:
                out[yy, xx] = True
                q.append((yy, xx))
    return out


def border_mask(solid: np.ndarray, thick: int) -> np.ndarray:
    """테두리 칸: 그림 밖에서 thick칸 안의 불투명 칸 (안쪽 글자는 빠진다)."""
    alpha = solid[:, :, 3]
    out = outside(alpha)
    h, w = alpha.shape
    pad = np.pad(out, thick, constant_values=True)
    near = np.zeros((h, w), bool)
    for dy in range(-thick, thick + 1):
        for dx in range(-thick, thick + 1):
            near |= pad[thick + dy:thick + dy + h, thick + dx:thick + dx + w]
    return near & (alpha > 0)


def widen(a: np.ndarray, n: int) -> np.ndarray:
    """가운데에서 n칸 늘린다: 가운데 n열(점선 주기에 맞춘 묶음)을 한 번 더 넣는다."""
    if n == 0:
        return a
    c = a.shape[1] // 2
    start = c - n // 2
    # 점선 빈 칸은 6칸 주기: 넣는 묶음이 6의 배수면 무늬가 이어진다. 굵은 테두리·작은 도장은 아무 열이나 된다
    return np.concatenate([a[:, :start + n], a[:, start:]], axis=1)


def main() -> None:
    OUT.mkdir(exist_ok=True)
    for name, word, font, color, thick, grow in JOBS:
        src = np.array(Image.open(UI / f"{name}.png").convert("RGBA"))
        solid_name = name.replace("slot_", "stamp_").replace("_off", "")
        solid = np.array(Image.open(UI / f"{solid_name}.png").convert("RGBA"))
        keep = border_mask(solid, thick)
        frame = src.copy()
        text_rows = np.nonzero((src[:, :, 3] > 0) & ~keep)[0]
        frame[~keep] = 0
        frame = widen(frame, grow)
        h, w = frame.shape[:2]
        im = Image.fromarray(frame, "RGBA")
        # 글자: 한글 글자가 있던 줄의 가운데에 맞추고 가로는 가운데
        tmp = Image.new("L", (w * 2, h * 2), 0)
        d = ImageDraw.Draw(tmp)
        d.fontmode = "1"
        d.text((w // 2, h // 2), word, font=font, fill=255)
        bb = tmp.getbbox()
        glyph = tmp.crop(bb)
        cy = (text_rows.min() + text_rows.max() + 1) / 2 if len(text_rows) else h / 2
        x = (w - glyph.width) // 2
        y = int(round(cy - glyph.height / 2))
        layer = Image.new("RGBA", glyph.size, COL[color] + (255,))
        im.paste(layer, (x, y), glyph)
        im.save(OUT / f"{name}.png", optimize=True)
        print(f"en/{name}.png {im.size} {word}")


if __name__ == "__main__":
    main()
