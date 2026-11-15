#!/usr/bin/env python3
"""Can this App Store Connect API key edit Unreel's App Store metadata (App Manager or Admin)?

Apple's API doesn't say a key's role, so this tries a write that changes nothing: it sets the en-US
promotional text of the editable iOS version to the value it already has. A 403 means the key's role
can't edit metadata. If there's no editable version yet, it tries the same on the app info's en-US name.
Nothing visible changes either way.

Env: ASC_KEY_PATH, ASC_KEY_ID, ASC_ISSUER_ID (from the repo secrets, as in testflight.yml).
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
EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"}


def token():
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"},
        pathlib.Path(os.environ["ASC_KEY_PATH"]).read_text(),
        algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"},
    )


TOKEN = token()


def call(method, path, params=None, body=None):
    url = API + path + ("?" + urllib.parse.urlencode(params) if params else "")
    request = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body else None,
                                     headers={"Authorization": "Bearer " + TOKEN, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request) as response:
            data = response.read()
            return response.status, json.loads(data) if data else None
    except urllib.error.HTTPError as error:
        return error.code, error.read().decode()


def fail(message):
    print(message)
    sys.exit(1)


status, apps = call("GET", "/apps", {"filter[bundleId]": BUNDLE_ID})
if status != 200 or not apps["data"]:
    fail(f"Can't find the app {BUNDLE_ID}: {status} {apps}")
app = apps["data"][0]
print(f"App: {app['attributes']['name']} ({app['id']})")

status, versions = call("GET", f"/apps/{app['id']}/appStoreVersions", {"filter[platform]": "IOS"})
if status != 200:
    fail(f"Can't read the app's versions: {status} {versions}")
for v in versions["data"]:
    print(f"Version {v['attributes']['versionString']}: {v['attributes']['appStoreState']}")
editable = [v for v in versions["data"] if v["attributes"]["appStoreState"] in EDITABLE]

if editable:
    version = editable[0]
    status, localizations = call("GET", f"/appStoreVersions/{version['id']}/appStoreVersionLocalizations")
    en = next((l for l in localizations["data"] if l["attributes"]["locale"] == "en-US"), None) if status == 200 else None
    if en is None:
        fail(f"No en-US localization on version {version['attributes']['versionString']}: {status}")
    target = f"/appStoreVersionLocalizations/{en['id']}"
    body = {"data": {"type": "appStoreVersionLocalizations", "id": en["id"],
                     "attributes": {"promotionalText": en["attributes"].get("promotionalText")}}}
else:
    status, infos = call("GET", f"/apps/{app['id']}/appInfos")
    info = infos["data"][0]
    status, localizations = call("GET", f"/appInfos/{info['id']}/appInfoLocalizations")
    en = next(l for l in localizations["data"] if l["attributes"]["locale"] == "en-US")
    target = f"/appInfoLocalizations/{en['id']}"
    body = {"data": {"type": "appInfoLocalizations", "id": en["id"], "attributes": {"name": en["attributes"]["name"]}}}

status, answer = call("PATCH", target, body=body)
if status == 200:
    print("OK: the key can edit App Store metadata (a write that changes nothing went through).")
elif status == 403:
    fail("The key can't edit App Store metadata (403). In App Store Connect → Users and Access → "
         "Integrations → App Store Connect API, give the key the App Manager role (or Admin). " + str(answer)[:300])
else:
    fail(f"Unexpected answer to the test write: {status} {str(answer)[:500]}")
