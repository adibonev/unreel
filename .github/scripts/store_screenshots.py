#!/usr/bin/env python3
"""App Store screenshots (6.9", 1320 x 2868) from the snapshot tests' Pro Max pictures, light mode.

Each image: the B2 warm paper background, one short headline on top in the image's language, and the
real screen below inside a thin device outline. Six frames per language, in the App Store's order
(owner, 2026-11-15). No reviews, rankings or other apps' logos: only what the app's own screens show.

Usage: store_screenshots.py <raw snapshots dir> <output dir>   ->   <output>/<lang>/01.png ... 06.png
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

WIDTH, HEIGHT = 1320, 2868
PAPER = (0xF7, 0xF4, 0xEF)      # Theme.background, light
INK = (0x1F, 0x1B, 0x16)        # Theme.primary, light
OUTLINE = (0x1F, 0x1B, 0x16)    # Theme.deviceFrame, light

# (snapshot name, headline per language). Headlines: owner's OK, 2026-11-15; no "Instagram" in them, and
# no "Reels" (App Review 4.1(c), 2026-11-23: short videos instead).
FRAMES = [
    ("onb-demo-unreel", {
        "en": "Your friends, no endless scroll",
        "bg": "Приятелите ти, без безкраен скрол",
        "de": "Deine Freunde, ohne Dauerscrollen",
        "es": "Tus amigos, sin scroll infinito",
        "fr": "Vos amis, sans scroll infini",
        "pt-BR": "Seus amigos, sem rolagem infinita",
    }),
    (("store-feed-instagram", "store-feed-unreel"), {
        "en": "Short videos vanish from your Feed",
        "bg": "Без кратки видеа във Feed",
        "de": "Keine kurzen Videos im Feed",
        "es": "Adiós a los vídeos cortos",
        "fr": "Les vidéos courtes quittent votre fil",
        "pt-BR": "Os vídeos curtos somem do feed",
    }),
    ("onboarding-pin", {
        "en": "A friend keeps the PIN",
        "bg": "Приятел пази ПИН кода",
        "de": "Ein Freund hat die PIN",
        "es": "Un amigo guarda el PIN",
        "fr": "Un proche garde le code PIN",
        "pt-BR": "Um amigo guarda o PIN",
    }),
    ("store-unreel-tab", {
        "en": "Count your days protected",
        "bg": "Дните ти със защита растат",
        "de": "Zähl deine geschützten Tage",
        "es": "Cuenta tus días protegidos",
        "fr": "Comptez vos jours protégés",
        "pt-BR": "Conte seus dias protegidos",
    }),
    ("store-home-feed", {
        "en": "Friends first, or newest first",
        "bg": "Първо приятелите или най-новото",
        "de": "Freunde zuerst oder Neueste zuerst",
        "es": "Primero amigos o novedades",
        "fr": "Amis d’abord, ou plus récents",
        "pt-BR": "Amigos primeiro ou mais recentes",
    }),
    ("onb-end-pin-answered", {
        "en": "Quitting takes 48 hours",
        "bg": "Спирането отнема 48 часа",
        "de": "Aufhören dauert 48 Stunden",
        "es": "Dejarlo lleva 48 horas",
        "fr": "Arrêter prend 48 heures",
        "pt-BR": "Parar leva 48 horas",
    }),
]
LANGS = ["en", "bg", "de", "es", "fr", "pt-BR"]

MARGIN = 96                 # the headline's side margins
HEADLINE_TOP = 170
HEADLINE_SIZE = 96
LINE_GAP = 18
PHONE_GAP = 88              # headline to phone
BOTTOM = 96
BEZEL = 10                  # the thin device outline
SCREEN_RADIUS = 55 * 3      # the Pro Max display's corner radius at 3x
PAIR_MARGIN = 48 + BEZEL    # two phones: 48 px from the edges to the outline (owner, 2026-11-15)
PAIR_GAP = 48               # two phones: the gap between them
CAPTION_SIZE = 60           # under each of the two phones
CAPTION_GAP = 32
# The feed frame's snapshot (ScreenSnapshotTests.testStoreFeed): the mock alone at the window's top left,
# this many points of a 440-point-wide window.
FEED_POINTS = (220, 478)
CATALOG = Path(__file__).resolve().parents[2] / "Unreel/Resources/Localizable.xcstrings"


def headline_font(size=HEADLINE_SIZE):
    # The system font (SF Pro) on the macOS runner, bold like Theme.title; Helvetica if it's missing.
    for path in ["/System/Library/Fonts/SFNS.ttf", "/System/Library/Fonts/Helvetica.ttc"]:
        try:
            font = ImageFont.truetype(path, size)
        except OSError:
            continue
        try:
            axes = font.get_variation_axes()
            values = []
            for axis in axes:
                name = axis.get("name", b"")
                name = name.decode() if isinstance(name, bytes) else str(name)
                if name.lower().startswith("weight"):
                    values.append(700)
                elif name.lower().startswith("optical"):
                    values.append(axis["maximum"])
                else:
                    values.append(axis.get("default", axis["minimum"]))
            font.set_variation_by_axes(values)
        except (OSError, AttributeError):
            pass
        return font
    return ImageFont.load_default()


def wrap(draw, text, font, width):
    """One line if it fits, else two lines: after a comma when both fit, else the most balanced split."""
    if draw.textlength(text, font=font) <= width:
        return [text]
    words = text.split()
    splits = [(" ".join(words[:i]), " ".join(words[i:])) for i in range(1, len(words))]
    for a, b in splits:
        if a.endswith(",") and max(draw.textlength(a, font=font), draw.textlength(b, font=font)) <= width:
            return [a, b]
    return list(min(splits, key=lambda ab: max(draw.textlength(ab[0], font=font), draw.textlength(ab[1], font=font))))


def compose(screen_paths, headline: str, font, captions=None) -> Image.Image:
    canvas = Image.new("RGB", (WIDTH, HEIGHT), PAPER)
    draw = ImageDraw.Draw(canvas)
    lines = wrap(draw, headline, font, WIDTH - 2 * MARGIN)
    assert all(draw.textlength(line, font=font) <= WIDTH - 2 * MARGIN for line in lines), headline
    # Room for two lines on every frame, so the phone is the same size on all six; one line is centered in it.
    block = 2 * HEADLINE_SIZE + LINE_GAP
    used = len(lines) * HEADLINE_SIZE + (len(lines) - 1) * LINE_GAP
    y = HEADLINE_TOP + (block - used) / 2
    for line in lines:
        w = draw.textlength(line, font=font)
        draw.text(((WIDTH - w) / 2, y), line, font=font, fill=INK)
        y += HEADLINE_SIZE + LINE_GAP
    top = HEADLINE_TOP + block + PHONE_GAP

    phone_h = HEIGHT - top - BOTTOM
    if len(screen_paths) == 1:
        # One phone takes the rest of the height.
        phone(canvas, draw, Image.open(screen_paths[0]).convert("RGB"), phone_h, WIDTH // 2, top)
    else:
        # The feed frame: two phones side by side, each as wide as fits, with a caption under it. Two phones
        # this wide are shorter than the space, so the right one sits lower (a stagger) to fill its height.
        caption_font = headline_font(CAPTION_SIZE)
        width = (WIDTH - 2 * PAIR_MARGIN - PAIR_GAP) // 2
        screens = [feed_screen(path) for path in screen_paths]
        height = round(width * screens[0].height / screens[0].width) + 2 * BEZEL
        block = height + CAPTION_GAP + CAPTION_SIZE
        stagger = (phone_h - block) // 2
        for i, (screen, caption) in enumerate(zip(screens, captions)):
            centre = PAIR_MARGIN + width // 2 + i * (width + PAIR_GAP)
            y = top + i * stagger + (phone_h - block - stagger) // 2
            phone(canvas, draw, screen, height, centre, y)
            w = draw.textlength(caption, font=caption_font)
            draw.text((centre - w / 2, y + height + CAPTION_GAP), caption, font=caption_font, fill=INK)
    return canvas


def feed_screen(path: Path) -> Image.Image:
    """The feed mock's part of its snapshot (at the window's top left, FEED_POINTS of a 440-point window)."""
    raw = Image.open(path).convert("RGB")
    scale = raw.width / 440
    return raw.crop((0, 0, round(FEED_POINTS[0] * scale), round(FEED_POINTS[1] * scale)))


def caption_texts(lang):
    """The demo switch's own words: "Instagram" and the catalog's "With Unreel" in this language."""
    if lang == "en":
        return ["Instagram", "With Unreel"]
    strings = json.loads(CATALOG.read_text(encoding="utf-8"))["strings"]
    return ["Instagram", strings["With Unreel"]["localizations"][lang]["stringUnit"]["value"]]


def phone(canvas, draw, screen: Image.Image, height, centre_x, top):
    """The screen, scaled to `height` with its outline, centered on centre_x."""
    scale = (height - 2 * BEZEL) / screen.height
    sw, sh = round(screen.width * scale), round(screen.height * scale)
    screen = screen.resize((sw, sh), Image.LANCZOS)
    radius = round(SCREEN_RADIUS * scale)
    x = centre_x - sw // 2

    # The outline: a rounded rectangle BEZEL wider than the screen, then the screen clipped to its corners.
    draw.rounded_rectangle([x - BEZEL, top, x + sw + BEZEL - 1, top + sh + 2 * BEZEL - 1],
                           radius=radius + BEZEL, fill=OUTLINE)
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw - 1, sh - 1], radius=radius, fill=255)
    canvas.paste(screen, (x, top + BEZEL), mask)


def main():
    raw, out = Path(sys.argv[1]), Path(sys.argv[2])
    font = headline_font()
    missing = []
    for lang in LANGS:
        (out / lang).mkdir(parents=True, exist_ok=True)
        for number, (names, headlines) in enumerate(FRAMES, 1):
            names = names if isinstance(names, tuple) else (names,)
            sources = [raw / f"{name}__{lang}-light.png" for name in names]
            absent = [s.name for s in sources if not s.exists()]
            if absent:
                missing += absent
                continue
            image = compose(sources, headlines[lang], font, caption_texts(lang))
            assert image.size == (WIDTH, HEIGHT)
            image.save(out / lang / f"{number:02d}.png", optimize=True)
    print(f"store screenshots: {len(LANGS) * len(FRAMES) - len(missing)} written")
    if missing:
        print("missing:", ", ".join(missing))
        sys.exit(1)


main()
