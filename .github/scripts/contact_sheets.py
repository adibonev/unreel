#!/usr/bin/env python3
"""Contact sheets for the screenshots workflow: one PNG per screen with all its variants side by side,
so one image shows a screen in light, dark and large text, English and Bulgarian.

Input files are named <screen>__<lang>-<variant>.png (Tests/ScreenSnapshotTests.swift).
D2's design directions (d2-<direction>-<screen>) also get one sheet per screen, page and variant with
the directions side by side: d2-compare-<screen>-<lang>-<variant>.png.
Usage: contact_sheets.py <screenshots dir> <output dir>
"""
import re
import sys
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

SCALE = 0.4  # sheets stay small enough to read in one look
GAP = 24
LABEL = 40


# Labeled pictures side by side, scaled down.
def draw_sheet(items, font, path: Path) -> None:
    images = [(label, Image.open(file).convert("RGB")) for label, file in items]
    thumbs = [(label, im.resize((int(im.width * SCALE), int(im.height * SCALE)))) for label, im in images]
    width = sum(t.width for _, t in thumbs) + GAP * (len(thumbs) + 1)
    height = max(t.height for _, t in thumbs) + LABEL + GAP * 2
    sheet = Image.new("RGB", (width, height), (128, 128, 128))
    draw = ImageDraw.Draw(sheet)
    x = GAP
    for label, thumb in thumbs:
        draw.text((x, GAP // 2), label, fill=(255, 255, 255), font=font)
        sheet.paste(thumb, (x, GAP + LABEL))
        x += thumb.width + GAP
    sheet.save(path, optimize=True)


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

    directions = defaultdict(list)
    for screen, shots in screens.items():
        draw_sheet(shots, font, out / f"{screen}.png")
        print(f"{screen}: {len(shots)} variants")
        match = re.fullmatch(r"d2-([A-Za-z0-9]+)-(.+)", screen)
        if match:
            for variant, file in shots:
                directions[(match.group(2), variant)].append((match.group(1), file))

    for (screen, variant), shots in sorted(directions.items()):
        draw_sheet(sorted(shots), font, out / f"d2-compare-{screen}-{variant}.png")
    if directions:
        print(f"d2-compare: {len(directions)} sheets")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
