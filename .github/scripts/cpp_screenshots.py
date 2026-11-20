#!/usr/bin/env python3
"""App Store Custom Product Pages (owner, 2026-11-21): three sets of five 6.9" screenshots (1320 x 2868),
English only, in the default screenshots' frame (store_screenshots.py: B2 warm paper, one headline of at most
two lines, the real screen in a thin outline). No Instagram logo or Meta branding: the feed pair's captions
are "Without Unreel" and "With Unreel".

Usage: cpp_screenshots.py <raw snapshots dir> <output dir>   ->   <output>/<page>/01.png ... 05.png
"""
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import store_screenshots as store  # noqa: E402

# What each headline shows: a snapshot's name, or a pair (two phones side by side), or ("feed", name) for
# the bare feed alone in one phone (drawn at 6x by testCustomProductPages, cropped like the pair's).
NUMBER = "onb-number-2h"
DMS_STORIES = "onb-demo-unreel"
PAIR = ("store-feed-instagram", "store-feed-unreel")
PIN = "onboarding-pin"
STREAK = "store-unreel-tab"
LOCKED = "cpp-unreel-tab-pin"
FEED = ("feed", "cpp-feed-unreel-6x")
PAIR_CAPTIONS = ["Without Unreel", "With Unreel"]

PAGES = {
    "mirror": [
        ("30 days a year. Take them back.", NUMBER),
        ("Keep your DMs and Stories", DMS_STORIES),
        ("Reels gone for good", PAIR),
        ("Someone else holds the PIN", PIN),
        ("Your streak of Reels-free days", STREAK),
    ],
    "pin": [
        ("Someone else holds the PIN", PIN),
        ("Reels gone for good", PAIR),
        ("Keep your DMs and Stories", DMS_STORIES),
        ("48 hours to ease up. Or their PIN.", LOCKED),
        ("Your streak of Reels-free days", STREAK),
    ],
    "keep-dms": [
        ("Keep your DMs and Stories", DMS_STORIES),
        ("Friends’ posts. No Reels.", FEED),
        ("Reels gone for good", PAIR),
        ("Someone else holds the PIN", PIN),
        ("Your streak of Reels-free days", STREAK),
    ],
}


def wrap(draw, text, font, width):
    """One line if it fits, else two: after a sentence's period, then a comma, when both fit, else the most
    balanced split. Never more than two lines (the caller checks that each fits)."""
    if draw.textlength(text, font=font) <= width:
        return [text]
    words = text.split()
    splits = [(" ".join(words[:i]), " ".join(words[i:])) for i in range(1, len(words))]
    fits = [ab for ab in splits if max(draw.textlength(ab[0], font=font), draw.textlength(ab[1], font=font)) <= width]
    for mark in (".", ","):
        for a, b in fits:
            if a.endswith(mark):
                return [a, b]
    return list(min(splits, key=lambda ab: max(draw.textlength(ab[0], font=font), draw.textlength(ab[1], font=font))))


def main():
    raw, out = Path(sys.argv[1]), Path(sys.argv[2])
    store.wrap = wrap
    font = store.headline_font()
    crops = Path(tempfile.mkdtemp())
    missing, written = [], 0
    for page, frames in PAGES.items():
        (out / page).mkdir(parents=True, exist_ok=True)
        for number, (headline, source) in enumerate(frames, 1):
            if isinstance(source, tuple) and source[0] == "feed":
                path = raw / f"{source[1]}__en-light.png"
                if not path.exists():
                    missing.append(path.name)
                    continue
                crop = crops / f"{source[1]}.png"
                store.feed_screen(path).save(crop)
                sources = [crop]
            else:
                names = source if isinstance(source, tuple) else (source,)
                sources = [raw / f"{name}__en-light.png" for name in names]
                absent = [s.name for s in sources if not s.exists()]
                if absent:
                    missing += absent
                    continue
            image = store.compose(sources, headline, font, PAIR_CAPTIONS)
            assert image.size == (store.WIDTH, store.HEIGHT)
            image.save(out / page / f"{number:02d}.png", optimize=True)
            written += 1
    print(f"custom product page screenshots: {written} written")
    if missing:
        print("missing:", ", ".join(sorted(set(missing))))
        sys.exit(1)


if __name__ == "__main__":
    main()
