# Builds Unreel's website into site/ (owner, 2026-11-15): Home, Privacy and Support in six languages,
# English at the root and the others under /bg/, /de/, /es/, /fr/, /pt-BR/. Plain HTML and CSS, no
# JavaScript, cookies, analytics or external fonts. Lines the app already says (the hero, How it works,
# the disclaimer) come from the String Catalog; the rest is in content.py.
#
#   python Design/site/build.py [path to a full screenshots run's raw/ folder]
#
# With a screenshots folder it also writes site/img/<lang>-<n>.jpg (light, iPhone Pro Max size).

import html
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(__file__))
from content import (APPLE_PRIVACY, EMAIL, INSTAGRAM_PRIVACY, LANGS, NAMES, PRIVACY, REFUNDS, SUBSCRIPTIONS,
                     SUPPORT, UI)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
SITE = os.path.join(ROOT, 'site')
BASE = 'https://unreelapp.vercel.app'
EULA = 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/'
SHOTS = ['onb-story', 'onb-demo-unreel', 'unreel-tab-on-7d']

catalog = json.load(open(os.path.join(ROOT, 'Unreel/Resources/Localizable.xcstrings'), encoding='utf-8'))['strings']


def t(key, lang):
    """The app's own line for this key, in this language."""
    if lang == 'en':
        assert key in catalog, key
        return key
    return catalog[key]['localizations'][lang]['stringUnit']['value']


def french(s):
    # Narrow no-break space before : ; ? ! and inside « » (French typography).
    s = re.sub(r' ([:;?!])', ' \\1', s)
    s = s.replace('« ', '« ').replace(' »', ' »')
    return s


def inline(s, lang):
    """Escapes text, then links [[text|KEY]] and the support email."""
    links = {'IGP': INSTAGRAM_PRIVACY, 'APP': APPLE_PRIVACY, 'SUBS': SUBSCRIPTIONS, 'REFUND': REFUNDS}
    if lang == 'fr':
        s = french(s)
    s = html.escape(s, quote=False)
    s = re.sub(r'\[\[(.+?)\|(\w+)\]\]', lambda m: f'<a href="{links[m.group(2)]}">{m.group(1)}</a>', s)
    s = s.replace('EMAIL', f'<a href="mailto:{EMAIL}">{EMAIL}</a>')
    return s


def text(key, lang):
    return inline(t(key, lang), lang)


def path(lang, page):
    prefix = '' if lang == 'en' else f'/{lang}'
    if page == 'index':
        return prefix or '/'  # /bg, not /bg/: trailingSlash is false in vercel.json
    return f'{prefix}/{page}'


SHIELD = ('<svg class="mark" viewBox="0 0 620 730" aria-hidden="true"><path d="M310 32 C404 88 498 110 588 118 '
          'L588 352 C588 526 470 642 310 698 C150 642 32 526 32 352 L32 118 C122 110 216 88 310 32 Z" fill="none" '
          'stroke="currentColor" stroke-width="64" stroke-linejoin="round"/></svg>')


def page(lang, name, title, body, description):
    alternates = '\n'.join(
        f'<link rel="alternate" hreflang="{l}" href="{BASE}{path(l, name)}">' for l in LANGS)
    alternates += f'\n<link rel="alternate" hreflang="x-default" href="{BASE}{path("en", name)}">'
    switch = ' '.join(
        f'<a href="{path(l, name)}" hreflang="{l}" lang="{l}"' + (' aria-current="true"' if l == lang else '') +
        f'>{NAMES[l]}</a>' for l in LANGS)
    nav = (f'<a href="{path(lang, "privacy")}">{text("Privacy Policy", lang)}</a>'
           f'<a href="{path(lang, "support")}">{text("Support", lang)}</a>'
           f'<a href="{EULA}">{text("Terms of Use", lang)}</a>')
    full_title = 'Unreel' if name == 'index' else f'{html.escape(title)} · Unreel'
    return f'''<!doctype html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{full_title}</title>
<meta name="description" content="{html.escape(description)}">
<meta name="color-scheme" content="light dark">
<link rel="canonical" href="{BASE}{path(lang, name)}">
{alternates}
<link rel="icon" href="/icon.png">
<link rel="apple-touch-icon" href="/icon.png">
<link rel="stylesheet" href="/style.css">
</head>
<body>
<header class="top"><a class="brand" href="{path(lang, "index")}"><img src="/icon.png" alt="" width="36" height="36">Unreel</a></header>
<main>
{body}
</main>
<footer>
<nav class="links">{nav}</nav>
<nav class="languages" aria-label="{html.escape(UI[lang]["language"])}">{switch}</nav>
<p>{text("Unreel is not affiliated with Instagram or Meta.", lang)}</p>
<p>© 2026 Adalbert Bonev</p>
</footer>
</body>
</html>
'''


def home(lang, shots):
    steps = [("Tap Instagram", "On your Home Screen, as always."),
             ("Unreel opens instead", "It takes about a second. A Shortcuts automation does it."),
             ("Instagram without the endless scroll", "You scroll your Feed and chat with friends inside Unreel.")]
    features = [("The Instagram app locks", "After a minute of use, Screen Time locks it until the automation is back."),
                ("instagram.com is blocked", "Safari and other browsers can't open it while you're out of Unreel."),
                ("Changes wait 48 hours", "This covers turning anything back on and stopping protection."),
                ("A PIN skips the wait", "It's optional. Someone you trust keeps it.")]
    step_html = '\n'.join(
        f'<li><span class="n" aria-hidden="true">{n}</span><div><h3>{text(a, lang)}</h3><p>{text(b, lang)}</p></div></li>'
        for n, (a, b) in enumerate(steps, 1))
    feature_html = '\n'.join(f'<li><h3>{text(a, lang)}</h3><p>{text(b, lang)}</p></li>' for a, b in features)
    shot_html = ''
    if shots:
        shot_html = '<div class="shots">' + ''.join(
            f'<img src="/img/{lang}-{n}.jpg" width="{w}" height="{h}" alt="{html.escape(alt)}" loading="lazy">'
            for n, ((w, h), alt) in enumerate(zip(shots, UI[lang]['alts']), 1)) + '</div>'
    body = f'''<section class="hero">
<h1>{text("Instagram, without the endless scroll.", lang)}</h1>
<p class="lead">{text("Your friends' posts, Stories and messages stay.", lang)} {text("Short videos, Explore and suggested posts are hidden.", lang)}</p>
<span class="store">{inline(UI[lang]["download"], lang)}</span><!-- The App Store link goes here at launch. -->
</section>
{shot_html}
<section>
<h2>{text("How it works", lang)}</h2>
<ol class="steps">
{step_html}
</ol>
</section>
<section>
<h2 class="label">{SHIELD}{text("So you don't slip back", lang)}</h2>
<ul class="card features">
{feature_html}
</ul>
<p class="note">{text("Calls, Live, Repost and music on posts aren't on Instagram's website, so Unreel doesn't have them either.", lang)}</p>
</section>'''
    description = t("Your friends' posts, Stories and messages stay.", lang) + ' ' + t("Short videos, Explore and suggested posts are hidden.", lang)
    return page(lang, 'index', 'Unreel', body, description)


def privacy(lang):
    c = PRIVACY[lang]
    parts = [f'<h1>{inline(c["title"], lang)}</h1>', f'<p class="muted">{inline(c["updated"], lang)}</p>']
    for heading, paragraphs, bullets in c['sections']:
        parts.append(f'<h2>{inline(heading, lang)}</h2>')
        parts += [f'<p>{inline(p, lang)}</p>' for p in paragraphs]
        if bullets:
            parts.append('<ul>' + ''.join(f'<li>{inline(b, lang)}</li>' for b in bullets) + '</ul>')
    first = c['sections'][0][1][0]
    return page(lang, 'privacy', c['title'], '<article>\n' + '\n'.join(parts) + '\n</article>', first)


def support(lang):
    c = SUPPORT[lang]
    parts = [f'<h1>{inline(c["title"], lang)}</h1>',
             f'<p class="card contact"><a href="mailto:{EMAIL}">{EMAIL}</a><br>{inline(c["reply"], lang)}</p>']
    for heading, paragraphs in c['sections']:
        parts.append(f'<h2>{inline(heading, lang)}</h2>')
        parts += [f'<p>{inline(p, lang)}</p>' for p in paragraphs]
    return page(lang, 'support', c['title'], '<article>\n' + '\n'.join(parts) + '\n</article>', c['reply'])


def screenshots(raw):
    """Light screenshots per language, about 600 px wide, as JPEG. Returns their sizes."""
    from PIL import Image
    os.makedirs(os.path.join(SITE, 'img'), exist_ok=True)
    sizes = {}
    for lang in LANGS:
        sizes[lang] = []
        for n, shot in enumerate(SHOTS, 1):
            image = Image.open(os.path.join(raw, f'{shot}__{lang}-light.png')).convert('RGB')
            w = 600
            h = round(image.height * w / image.width)
            image.resize((w, h), Image.LANCZOS).save(os.path.join(SITE, 'img', f'{lang}-{n}.jpg'), quality=82, optimize=True, progressive=True)
            sizes[lang].append((w, h))
    return sizes


def existing_sizes():
    from PIL import Image
    sizes = {}
    for lang in LANGS:
        files = [os.path.join(SITE, 'img', f'{lang}-{n}.jpg') for n in range(1, len(SHOTS) + 1)]
        if not all(os.path.exists(f) for f in files):
            return None
        sizes[lang] = [Image.open(f).size for f in files]
    return sizes


def write(rel, content):
    full = os.path.join(SITE, rel)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    open(full, 'w', encoding='utf-8', newline='\n').write(content)


def main():
    sizes = screenshots(sys.argv[1]) if len(sys.argv) > 1 else existing_sizes()
    for lang in LANGS:
        folder = '' if lang == 'en' else lang + '/'
        write(folder + 'index.html', home(lang, sizes[lang] if sizes else None))
        write(folder + 'privacy.html', privacy(lang))
        write(folder + 'support.html', support(lang))
    print('site built' + ('' if sizes else ' (no screenshots)'))


main()
