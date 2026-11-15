#!/usr/bin/env python3
"""fastlane deliver's metadata and screenshots folders from docs/APPSTORE.md and Design/store/.

docs/APPSTORE.md is the single source of truth for the App Store texts (owner, 2026-11-15); this only
copies them into the files deliver reads, and checks Apple's limits again. Bulgarian is skipped (not an
App Store language). English goes to en-US, en-GB, en-AU and en-CA. Spain's Spanish goes to es-ES, the Latin American version (its own section) to
es-MX; both use Design/store/es. What's New is left out: App Store Connect takes none for a first version.

Usage: appstore_metadata.py <repo root> <output dir>
  -> <output>/metadata/<locale>/*.txt, <output>/metadata/*.txt, <output>/metadata/review_information/*.txt
  -> <output>/screenshots/<locale>/01.png ... 06.png
"""
import re
import shutil
import sys
from pathlib import Path

SITE = "https://unreelapp.vercel.app"
# (docs/APPSTORE.md's section heading, App Store locale, the site's language folder, Design/store folder).
# English goes to every English storefront App Store Connect has for the app (owner, 2026-11-15).
LOCALES = [
    ("English (U.S.)", "en-US", "", "en"),
    ("English (U.S.)", "en-GB", "", "en"),
    ("English (U.S.)", "en-AU", "", "en"),
    ("English (U.S.)", "en-CA", "", "en"),
    ("German", "de-DE", "/de", "de"),
    ("Spanish (Spain)", "es-ES", "/es", "es"),
    ("Spanish (Mexico)", "es-MX", "/es", "es"),
    ("French (France)", "fr-FR", "/fr", "fr"),
    ("Portuguese (Brazil)", "pt-BR", "/pt-BR", "pt-BR"),
]
LIMITS = {"name": 30, "subtitle": 30, "promotional_text": 170, "keywords": 100, "description": 4000}
FIELDS = {"Name": "name", "Subtitle": "subtitle", "Promotional text": "promotional_text",
          "Keywords": "keywords", "Description": "description"}


def sections(text):
    """'## Heading' -> its body."""
    parts = re.split(r"^## (.+)$", text, flags=re.M)
    return {parts[i].strip(): parts[i + 1] for i in range(1, len(parts), 2)}


def fields(body):
    """**Label** (n/limit) ✓: `inline`, or a '> quote' line, or a ``` block on the next lines."""
    out = {}
    pattern = re.compile(r"^\*\*(.+?)\*\* \(\d+/\d+\) ✓:(?: `(.*)`)?$", re.M)
    for match in pattern.finditer(body):
        label, inline = match.group(1), match.group(2)
        if inline is not None:
            value = inline
        else:
            rest = body[match.end():].lstrip("\n")
            if rest.startswith("```"):
                value = rest[3:].split("\n", 1)[1].split("\n```", 1)[0]
            elif rest.startswith("> "):
                value = rest[2:].split("\n", 1)[0]
            else:
                sys.exit(f"Can't read the field {label}")
        out[label] = value
    return out


def write(path: Path, value: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    # No trailing newline: it could count against a field's limit (en-US keywords are 100/100).
    path.write_text(value, encoding="utf-8")


def main():
    root, out = Path(sys.argv[1]), Path(sys.argv[2])
    doc = sections((root / "docs/APPSTORE.md").read_text(encoding="utf-8"))
    metadata, screenshots = out / "metadata", out / "screenshots"
    shutil.rmtree(out, ignore_errors=True)

    for heading, locale, site_lang, store_lang in LOCALES:
        body = next((b for h, b in doc.items() if h.startswith(heading)), None)
        if body is None:
            print(f"{locale}: no '{heading}' section in docs/APPSTORE.md, skipped")
            continue
        values = fields(body)
        for label, key in FIELDS.items():
            value = values[label]
            assert len(value) <= LIMITS[key], (locale, key, len(value))
            write(metadata / locale / f"{key}.txt", value)
        write(metadata / locale / "support_url.txt", f"{SITE}{site_lang}/support")
        write(metadata / locale / "marketing_url.txt", f"{SITE}{site_lang}" if site_lang else SITE)
        write(metadata / locale / "privacy_url.txt", f"{SITE}{site_lang}/privacy")
        shots = sorted((root / "Design/store" / store_lang).glob("0[1-6].png"))
        assert len(shots) == 6, (store_lang, len(shots))
        for shot in shots:
            target = screenshots / locale / shot.name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(shot, target)
        print(f"{locale}: " + ", ".join(f"{k} {len(values[l])}" for l, k in FIELDS.items()) + f", {len(shots)} screenshots")

    write(metadata / "copyright.txt", "2026 Adalbert Bonev")
    write(metadata / "primary_category.txt", "PRODUCTIVITY")
    write(metadata / "secondary_category.txt", "SOCIAL_NETWORKING")

    # App Review: the contact from the doc; the phone and the demo account come from the workflow's secrets.
    review = fields(doc["App Review Information"])
    write(metadata / "review_information/first_name.txt", "Adalbert")
    write(metadata / "review_information/last_name.txt", "Bonev")
    write(metadata / "review_information/email_address.txt", "supportunreel@gmail.com")
    write(metadata / "review_information/notes.txt", review["Notes"])
    print(f"review notes {len(review['Notes'])}")


main()
