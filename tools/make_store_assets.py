#!/usr/bin/env python3
"""Build Steam store + library art and achievement icons for the game.

Inputs are real in-game renders made by tests/store_shots.gd:
  steam/store/raw/clean/*.png  (3840x2160, photo mode, no HUD)  -> key art
  steam/store/raw/hud/*.png    (1920x1080, six-player split screen) -> store screenshots

Usage:
  python3 tools/make_store_assets.py --title "Hull of a Time"

Re-run with a new --title whenever the name changes; every asset is rebuilt.
Fonts: Inter Display Black (SIL Open Font License) if installed, else DejaVu Sans Bold.
"""
import argparse
import os
import shutil
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "steam", "store", "raw")
OUT = os.path.join(ROOT, "steam", "store")
FONTS = [
    "/usr/share/fonts/opentype/inter/InterDisplay-Black.otf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]
SYMBOL_FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
GOLD = (255, 209, 102)
GOLD_DARK = (201, 162, 39)
INK = (14, 18, 26)

# Ship centre in the 3840x2160 photo-mode renders (see the cameras in tests/store_shots.gd).
SHIP_C = (1890, 1250)
# Centre used for tall crops, nudged so bowsprit and stern both fit.
SHIP_TALL = (1725, 1200)


def font(size):
    for f in FONTS:
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def crop_around(img, w, h, center, zoom=1.0):
    """Crop an aspect-correct window of the source around `center`, then resize."""
    sw, sh = img.size
    aspect = w / h
    ch = min(sh, sw / aspect) / zoom
    cw = ch * aspect
    cx = min(max(center[0], cw / 2), sw - cw / 2)
    cy = min(max(center[1], ch / 2), sh - ch / 2)
    box = (int(cx - cw / 2), int(cy - ch / 2), int(cx + cw / 2), int(cy + ch / 2))
    return img.crop(box).resize((w, h), Image.LANCZOS)


def logo(title, width, max_height=None, align="center"):
    """Render the title as a two-line gold logotype on a transparent canvas."""
    words = title.upper().split()
    lines = [" ".join(words[: (len(words) + 1) // 2]), " ".join(words[(len(words) + 1) // 2 :])] if len(words) > 1 else [title.upper()]
    lines = [l for l in lines if l]
    size = 400
    while True:
        f = font(size)
        widths = [f.getbbox(l)[2] - f.getbbox(l)[0] for l in lines]
        line_h = f.getbbox("HG")[3] - f.getbbox("HG")[1]
        total_h = int(line_h * len(lines) * 1.08)
        if max(widths) <= width * 0.92 and (max_height is None or total_h <= max_height * 0.9):
            break
        size -= 4
    pad = size // 5
    canvas = Image.new("RGBA", (width, total_h + pad * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)
    y = pad
    stroke = max(3, size // 14)
    for l, lw in zip(lines, widths):
        x = (width - lw) // 2 if align == "center" else int(width * 0.04)
        bbox = f.getbbox(l)
        # Drop shadow.
        shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        ImageDraw.Draw(shadow).text((x - bbox[0] + stroke, y - bbox[1] + stroke * 1.5), l, font=f, fill=(0, 0, 0, 170))
        canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(stroke)))
        d.text((x - bbox[0], y - bbox[1]), l, font=f, fill=GOLD, stroke_width=stroke, stroke_fill=INK)
        # Subtle highlight on the top half of each glyph line.
        hl = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        ImageDraw.Draw(hl).text((x - bbox[0], y - bbox[1]), l, font=f, fill=(255, 240, 200, 255))
        mask = Image.new("L", canvas.size, 0)
        ImageDraw.Draw(mask).rectangle((0, y, width, y + line_h * 0.45), fill=110)
        hl.putalpha(Image.composite(hl.split()[3], Image.new("L", canvas.size, 0), mask))
        canvas.alpha_composite(hl)
        y += int(line_h * 1.08)
    return canvas


def vignette(img, strength=0.55):
    w, h = img.size
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).ellipse((-w * 0.25, -h * 0.25, w * 1.25, h * 1.25), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(min(w, h) // 6))
    dark = ImageEnhance.Brightness(img).enhance(1.0 - strength)
    return Image.composite(img, dark, mask)


def place(base, overlay, cx, cy):
    base.alpha_composite(overlay, (int(cx - overlay.width / 2), int(cy - overlay.height / 2)))


def capsule(key, w, h, title, logo_w, logo_cy, center=SHIP_C, zoom=1.0, darken_top=False):
    img = crop_around(key, w, h, center, zoom).convert("RGBA")
    img = vignette(img, 0.45)
    if darken_top:
        grad = Image.new("L", (1, h))
        for y in range(h):
            grad.putpixel((0, y), int(170 * max(0.0, 1.0 - y / (h * 0.55))))
        shade = Image.new("RGBA", (w, h), (5, 10, 18, 255))
        shade.putalpha(grad.resize((w, h)))
        img.alpha_composite(shade)
    lg = logo(title, logo_w, max_height=h * 0.55)
    place(img, lg, w / 2, logo_cy)
    return img.convert("RGB")


def achievement_icons():
    import importlib.util
    defs = [
        ("FIRST_PORT", "⚓"), ("FIRST_SINK", "≈"), ("HURRICANE_PORT", "⚡"),
        ("NORTH_PORT", "❄"), ("WATERTIGHT", "✔"), ("CLOSE_CALL", "!!"),
        ("KRAKEN_10", "✸"), ("PATCH_50", "✚"), ("FIRE_10", "♨"),
        ("PARROT_SHOO", "➜"), ("MUTINY_CRUSHED", "☠"), ("MUTINY_WON", "♛"),
        ("WRONG_PLANK", "?!"), ("FULL_CREW", "8"),
    ]
    out = os.path.join(ROOT, "steam", "achievements")
    os.makedirs(out, exist_ok=True)
    sym = ImageFont.truetype(SYMBOL_FONT, 120)
    for api, glyph in defs:
        s = 256
        img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        # Sea-blue medallion with a brass rim and a lit top edge.
        d.ellipse((6, 6, s - 6, s - 6), fill=(201, 162, 39))
        d.ellipse((18, 18, s - 18, s - 18), fill=(16, 52, 82))
        d.ellipse((30, 26, s - 30, s - 70), fill=(36, 92, 128))
        d.ellipse((18, 18, s - 18, s - 18), outline=(120, 90, 20), width=4)
        for i in range(10):
            a = i * 36
            import math
            x = s / 2 + math.cos(math.radians(a)) * (s / 2 - 12)
            y = s / 2 + math.sin(math.radians(a)) * (s / 2 - 12)
            d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=(255, 230, 150))
        bbox = d.textbbox((0, 0), glyph, font=sym)
        gw, gh = bbox[2] - bbox[0], bbox[3] - bbox[1]
        d.text(((s - gw) / 2 - bbox[0], (s - gh) / 2 - bbox[1]), glyph, font=sym, fill=GOLD, stroke_width=6, stroke_fill=INK)
        flat = Image.new("RGBA", (s, s), (12, 20, 30, 255))
        flat.alpha_composite(img)
        flat.convert("RGB").save(os.path.join(out, f"{api}.jpg"), quality=92)
        gray = ImageEnhance.Brightness(flat.convert("L").convert("RGB")).enhance(0.55)
        gray.save(os.path.join(out, f"{api}_locked.jpg"), quality=92)
    print("achievement icons:", len(defs))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--title", default="Hull of a Time")
    args = ap.parse_args()

    key = Image.open(os.path.join(RAW, "clean", "01_kraken.png")).convert("RGB")
    key2 = Image.open(os.path.join(RAW, "clean", "02_storm_fire.png")).convert("RGB")
    cap = os.path.join(OUT, "capsules")
    lib = os.path.join(OUT, "library")
    shots = os.path.join(OUT, "screenshots")
    for p in (cap, lib, shots):
        os.makedirs(p, exist_ok=True)

    capsule(key, 920, 430, args.title, 640, 215, zoom=1.15).save(os.path.join(cap, "header_capsule_920x430.png"))
    small = crop_around(key, 462, 174, SHIP_C, 1.3).convert("RGBA")
    small = ImageEnhance.Brightness(small).enhance(0.6).convert("RGBA")
    place(small, logo(args.title, 440, max_height=170), 231, 87)
    small.convert("RGB").save(os.path.join(cap, "small_capsule_462x174.png"))
    capsule(key, 1232, 706, args.title, 820, 300, zoom=1.0, darken_top=True).save(os.path.join(cap, "main_capsule_1232x706.png"))
    capsule(key, 748, 896, args.title, 640, 190, center=SHIP_TALL, zoom=1.0, darken_top=True).save(os.path.join(cap, "vertical_capsule_748x896.png"))
    bg = crop_around(key2, 1438, 810, SHIP_C).filter(ImageFilter.GaussianBlur(6))
    ImageEnhance.Brightness(bg).enhance(0.35).save(os.path.join(cap, "page_background_1438x810.png"))

    capsule(key, 600, 900, args.title, 520, 180, center=SHIP_TALL, zoom=1.0, darken_top=True).save(os.path.join(lib, "library_capsule_600x900.png"))
    capsule(key, 920, 430, args.title, 640, 215, zoom=1.15).save(os.path.join(lib, "library_header_920x430.png"))
    hero = crop_around(key2, 3840, 1240, SHIP_C, 1.0)
    vignette(hero, 0.3).save(os.path.join(lib, "library_hero_3840x1240.png"))
    lg = logo(args.title, 1280, max_height=720)
    canvas = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
    place(canvas, lg, 640, 360)
    canvas.save(os.path.join(lib, "library_logo_1280x720.png"))

    for f in sorted(os.listdir(os.path.join(RAW, "hud"))):
        shutil.copy(os.path.join(RAW, "hud", f), os.path.join(shots, f))
    achievement_icons()
    print("done")


if __name__ == "__main__":
    main()
