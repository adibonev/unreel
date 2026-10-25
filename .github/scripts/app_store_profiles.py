#!/usr/bin/env python3
"""Installs one App Store provisioning profile per target for the CI distribution certificate.

Profiles are named "Unreel CI <bundle id>" (project.yml and ExportOptions.plist refer to these
names). An existing active profile that already contains the certificate is reused; otherwise
it is (re)created through the App Store Connect API.

Env: ASC_KEY_PATH, ASC_KEY_ID, ASC_ISSUER_ID, DIST_CERT_P12_BASE64, DIST_CERT_PASSWORD.
"""
import base64
import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt
from cryptography.hazmat.primitives.serialization import pkcs12

API = "https://api.appstoreconnect.apple.com/v1"
BUNDLE_IDS = ["com.adi.unreel", "com.adi.unreel.monitor", "com.adi.unreel.shieldconfig", "com.adi.unreel.shieldaction"]
PROFILE_DIRS = [
    pathlib.Path.home() / "Library/MobileDevice/Provisioning Profiles",
    pathlib.Path.home() / "Library/Developer/Xcode/UserData/Provisioning Profiles",
]


def make_token():
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"},
        pathlib.Path(os.environ["ASC_KEY_PATH"]).read_text(),
        algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"},
    )


TOKEN = make_token()


def call(method, path, params=None, body=None):
    url = API + path + ("?" + urllib.parse.urlencode(params) if params else "")
    request = urllib.request.Request(
        url,
        method=method,
        data=json.dumps(body).encode() if body else None,
        headers={"Authorization": "Bearer " + TOKEN, "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(request) as response:
            data = response.read()
            return json.loads(data) if data else None
    except urllib.error.HTTPError as error:
        sys.exit(f"{method} {path} failed: {error.code} {error.read().decode()}")


def certificate_id():
    p12 = base64.b64decode(os.environ["DIST_CERT_P12_BASE64"])
    _, certificate, _ = pkcs12.load_key_and_certificates(p12, os.environ["DIST_CERT_PASSWORD"].encode())
    serial = format(certificate.serial_number, "X")
    for item in call("GET", "/certificates", {"limit": 200})["data"]:
        if item["attributes"]["serialNumber"].upper().lstrip("0") == serial.lstrip("0"):
            return item["id"]
    sys.exit(f"Distribution certificate with serial {serial} not found in App Store Connect")


def bundle_id_id(identifier):
    for item in call("GET", "/bundleIds", {"filter[identifier]": identifier, "limit": 200})["data"]:
        if item["attributes"]["identifier"] == identifier:
            return item["id"]
    sys.exit(f"Bundle id {identifier} not found")


def profile_for(identifier, cert_id):
    name = f"Unreel CI {identifier}"
    for item in call("GET", "/profiles", {"filter[name]": name, "limit": 200})["data"]:
        certificates = call("GET", f"/profiles/{item['id']}/relationships/certificates")["data"]
        if item["attributes"]["profileState"] == "ACTIVE" and any(c["id"] == cert_id for c in certificates):
            print(f"Reusing {name}")
            return item["attributes"]
        call("DELETE", f"/profiles/{item['id']}")
    print(f"Creating {name}")
    created = call("POST", "/profiles", body={"data": {
        "type": "profiles",
        "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
        "relationships": {
            "bundleId": {"data": {"type": "bundleIds", "id": bundle_id_id(identifier)}},
            "certificates": {"data": [{"type": "certificates", "id": cert_id}]},
        },
    }})
    return created["data"]["attributes"]


def main():
    cert_id = certificate_id()
    for directory in PROFILE_DIRS:
        directory.mkdir(parents=True, exist_ok=True)
    for identifier in BUNDLE_IDS:
        profile = profile_for(identifier, cert_id)
        content = base64.b64decode(profile["profileContent"])
        for directory in PROFILE_DIRS:
            (directory / f"{profile['uuid']}.mobileprovision").write_bytes(content)


main()
