#!/usr/bin/env python3
"""The App Store upload's dry run: what fastlane deliver would change, read-only.

Reads version 1.0's current metadata, screenshots, categories and review details from the App Store
Connect API and compares them with the folders appstore_metadata.py made. Prints one line per field:
same, changes, or new. Never writes anything. Secrets (the review phone, the demo account) are shown
only as set or empty.

Usage: appstore_dry_run.py <deliver dir>        Env: ASC_KEY_PATH, ASC_KEY_ID, ASC_ISSUER_ID.
"""
import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt

API = "https://api.appstoreconnect.apple.com/v1"
BUNDLE_ID = "com.adi.unreel"
VERSION = "1.0"
SCREENSHOT_TYPE = "APP_IPHONE_67"
# deliver's file -> the API's attribute (version localization, or app info localization).
VERSION_FIELDS = {"description": "description", "keywords": "keywords", "promotional_text": "promotionalText",
                  "support_url": "supportUrl", "marketing_url": "marketingUrl"}
INFO_FIELDS = {"name": "name", "subtitle": "subtitle", "privacy_url": "privacyPolicyUrl"}
SECRET_FIELDS = {"phone_number.txt": "contactPhone", "demo_user.txt": "demoAccountName", "demo_password.txt": "demoAccountPassword"}
REVIEW_FIELDS = {"first_name.txt": "contactFirstName", "last_name.txt": "contactLastName",
                 "email_address.txt": "contactEmail", "notes.txt": "notes"}


def token():
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"},
        pathlib.Path(os.environ["ASC_KEY_PATH"]).read_text(), algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


TOKEN = token()


def get(path, params=None, missing_ok=False):
    url = API + path + ("?" + urllib.parse.urlencode(params) if params else "")
    request = urllib.request.Request(url, headers={"Authorization": "Bearer " + TOKEN})
    try:
        with urllib.request.urlopen(request) as response:
            return json.loads(response.read())
    except urllib.error.HTTPError as error:
        if missing_ok and error.code == 404:
            return {"data": None}
        sys.exit(f"GET {path} failed: {error.code} {error.read().decode()[:300]}")


def short(value, n=60):
    value = (value or "").replace("\n", " ")
    return value if len(value) <= n else value[:n - 1] + "…"


def compare(label, old, new):
    old = old or ""
    if old == new:
        return f"  {label}: same"
    if not old:
        return f"  {label}: new ({len(new)} chars) \"{short(new)}\""
    return f"  {label}: changes \"{short(old)}\" -> \"{short(new)}\""


def main():
    out = pathlib.Path(sys.argv[1])
    meta = out / "metadata"
    read = lambda path: path.read_text(encoding="utf-8") if path.exists() else ""

    app = get("/apps", {"filter[bundleId]": BUNDLE_ID})["data"][0]
    versions = get(f"/apps/{app['id']}/appStoreVersions", {"filter[platform]": "IOS", "filter[versionString]": VERSION})["data"]
    if not versions:
        print(f"Version {VERSION} doesn't exist yet: deliver would create it.")
        return
    version = versions[0]
    print(f"App {app['attributes']['name']}, version {VERSION} ({version['attributes']['appStoreState']})")
    print(compare("copyright", version["attributes"].get("copyright"), read(meta / "copyright.txt")))

    infos = get(f"/apps/{app['id']}/appInfos", {"include": "primaryCategory,secondaryCategory"})["data"]
    info = next((i for i in infos if i["attributes"].get("appStoreState") != "READY_FOR_SALE"), infos[0])
    rel = info.get("relationships", {})
    primary = (rel.get("primaryCategory", {}).get("data") or {}).get("id")
    secondary = (rel.get("secondaryCategory", {}).get("data") or {}).get("id")
    print(compare("primary category", primary, read(meta / "primary_category.txt")))
    print(compare("secondary category", secondary, read(meta / "secondary_category.txt")))

    version_locs = {l["attributes"]["locale"]: l for l in get(f"/appStoreVersions/{version['id']}/appStoreVersionLocalizations")["data"]}
    info_locs = {l["attributes"]["locale"]: l for l in get(f"/appInfos/{info['id']}/appInfoLocalizations")["data"]}
    print("Languages on App Store Connect now: " + ", ".join(sorted(version_locs)))

    for folder in sorted(p for p in meta.iterdir() if p.is_dir() and p.name != "review_information"):
        locale = folder.name
        vloc, iloc = version_locs.get(locale), info_locs.get(locale)
        print(f"{locale}" + ("" if vloc else " (new language)"))
        for file, attr in INFO_FIELDS.items():
            print(compare(file.replace("_", " "), iloc["attributes"].get(attr) if iloc else "", read(folder / f"{file}.txt")))
        for file, attr in VERSION_FIELDS.items():
            print(compare(file.replace("_", " "), vloc["attributes"].get(attr) if vloc else "", read(folder / f"{file}.txt")))
        now = 0
        if vloc:
            for shot_set in get(f"/appStoreVersionLocalizations/{vloc['id']}/appScreenshotSets")["data"]:
                if shot_set["attributes"]["screenshotDisplayType"] == SCREENSHOT_TYPE:
                    now = len(get(f"/appScreenshotSets/{shot_set['id']}/appScreenshots")["data"])
        new = len(list((out / "screenshots" / locale).glob("*.png")))
        print(f"  screenshots {SCREENSHOT_TYPE}: {now} now -> {new} (replaced)")

    review = get(f"/appStoreVersions/{version['id']}/appStoreReviewDetail", missing_ok=True).get("data")
    attrs = (review or {}).get("attributes", {})
    print("App Review information" + ("" if review else " (none yet)"))
    for file, attr in REVIEW_FIELDS.items():
        print(compare(file[:-4].replace("_", " "), attrs.get(attr), read(meta / "review_information" / file)))
    for file, attr in SECRET_FIELDS.items():
        new = read(meta / "review_information" / file)
        state = "set" if attrs.get(attr) else "empty"
        print(f"  {file[:-4].replace('_', ' ')}: {state} now -> " + ("set from the secret" if new else "unchanged (no secret)"))
    print("Nothing was uploaded (dry run).")


main()
