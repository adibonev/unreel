#!/usr/bin/env python3
"""Contact sheets for the screenshots workflow: one PNG per screen with all its variants side by side,
so one image shows a screen in light, dark and large text, English and Bulgarian.

Input files are named <screen>__<lang>-<variant>.png (Tests/ScreenSnapshotTests.swift).
Usage: contact_sheets.py <screenshots dir> <output dir>
"""
import sys
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

SCALE = 0.4  # sheets stay small enough to read in one look
GAP = 24
LABEL = 40


def main(src: Path, out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    screens = defaultdict(list)
    for file in sorted(src.glob("*.png")):
        screen, _, variant = file.stem.partition("__")
        screens[screen].append((variant, file))

    try:
        font = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial.ttf", 22)
    except OSError:
        font = ImageFont.load_default()

    for screen, shots in screens.items():
        images = [(variant, Image.open(file).convert("RGB")) for variant, file in shots]
        thumbs = [(v, im.resize((int(im.width * SCALE), int(im.height * SCALE)))) for v, im in images]
        width = sum(t.width for _, t in thumbs) + GAP * (len(thumbs) + 1)
        height = max(t.height for _, t in thumbs) + LABEL + GAP * 2
        sheet = Image.new("RGB", (width, height), (128, 128, 128))
        draw = ImageDraw.Draw(sheet)
        x = GAP
        for variant, thumb in thumbs:
            draw.text((x, GAP // 2), variant, fill=(255, 255, 255), font=font)
            sheet.paste(thumb, (x, GAP + LABEL))
            x += thumb.width + GAP
        sheet.save(out / f"{screen}.png", optimize=True)
        print(f"{screen}: {len(thumbs)} variants")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
