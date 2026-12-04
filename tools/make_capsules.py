#!/usr/bin/env python3
"""Steam store capsules from the title key art, logo set in the game's Kalam font.

Run from anywhere; writes store/capsules/*.png. Needs Pillow.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
ART = Image.open(ROOT / "game/assets/art/title_race_v3.png").convert("RGB")
FONT = str(ROOT / "game/assets/fonts/Kalam-Bold.ttf")
OUT = ROOT / "store/capsules"
FOCUS = (1040, 520)  # the lead kart in the key art
CREAM, GOLD, INK = (255, 246, 220), (255, 205, 89), (34, 24, 20)

# name: (width, height, logo placement "top"/"bottom"/"left"/None)
SIZES = {
    "header_capsule": (920, 430, "left"),
    "small_capsule": (462, 174, "left"),
    "main_capsule": (1232, 706, "top"),
    "vertical_capsule": (748, 896, "top"),
    "library_capsule": (600, 900, "top"),
    # Steam asks for no logo on the hero. shortcut: upscaled from 1672 px key art; replace with a high-res render before launch.
    "library_hero": (3840, 1240, None),
}


def crop_to(width: int, height: int) -> Image.Image:
    """Largest crop of the key art at this aspect, centred on the lead kart."""
    aspect = width / height
    w, h = ART.size
    cw, ch = (w, w / aspect) if w / h < aspect else (h * aspect, h)
    left = min(max(FOCUS[0] - cw / 2, 0), w - cw)
    top = min(max(FOCUS[1] - ch / 2, 0), h - ch)
    return ART.crop((round(left), round(top), round(left + cw), round(top + ch))).resize((width, height), Image.LANCZOS)


def logo(image: Image.Image, where: str) -> None:
    width, height = image.size
    size = round(min(width * (0.11 if where == "top" else 0.085), height * 0.2))
    big, small = ImageFont.truetype(FONT, size), ImageFont.truetype(FONT, round(size * 0.52))
    draw = ImageDraw.Draw(image)
    title, sub = "DOODLE RALLY", "CAT RACERS"
    tw = draw.textlength(title, font=big)
    if where == "top":
        x, y = (width - tw) / 2, height * 0.04
    else:
        x, y = width * 0.04, height * 0.10
    # Soft dark glow keeps the logo legible over the bright scenery.
    glow = Image.new("RGBA", image.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for text, font, at in [(title, big, (x, y)), (sub, small, (x + (tw - draw.textlength(sub, font=small)) / 2, y + size * 1.02))]:
        gd.text(at, text, font=font, fill=(0, 0, 0, 170), stroke_width=max(4, size // 6), stroke_fill=(0, 0, 0, 170))
    image.paste(Image.alpha_composite(image.convert("RGBA"), glow.filter(ImageFilter.GaussianBlur(size / 7))).convert("RGB"))
    draw = ImageDraw.Draw(image)
    draw.text((x, y), title, font=big, fill=CREAM, stroke_width=max(2, size // 12), stroke_fill=INK)
    draw.text((x + (tw - draw.textlength(sub, font=small)) / 2, y + size * 1.02), sub, font=small, fill=GOLD, stroke_width=max(2, size // 16), stroke_fill=INK)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (width, height, where) in SIZES.items():
        image = crop_to(width, height)
        if where: logo(image, where)
        image.save(OUT / f"{name}.png", optimize=True)
        assert image.size == (width, height), name
        print(name, image.size)
    # Transparent logo for the Steam library (drawn over the hero image).
    mark = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
    big, small = ImageFont.truetype(FONT, 190), ImageFont.truetype(FONT, 100)
    d = ImageDraw.Draw(mark)
    tw = d.textlength("DOODLE RALLY", font=big)
    d.text(((1280 - tw) / 2, 170), "DOODLE RALLY", font=big, fill=CREAM, stroke_width=14, stroke_fill=INK)
    sw = d.textlength("CAT RACERS", font=small)
    d.text(((1280 - sw) / 2, 380), "CAT RACERS", font=small, fill=GOLD, stroke_width=9, stroke_fill=INK)
    mark.save(OUT / "library_logo.png", optimize=True)
    print("library_logo", mark.size)


if __name__ == "__main__":
    main()
