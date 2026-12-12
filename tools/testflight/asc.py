#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Small App Store Connect API client for the Tester release workflow (docs/guides/testflight.md).

    asc.py what-to-test --bundle-id app.thingforge --version 0.1.0 --build 12 \
                        --text-file what-to-test.txt [--locale en-US] [--wait-minutes 30]

Waits until App Store Connect has processed the uploaded build, then sets its TestFlight
"What to Test" text. Exit codes: 0 done; 3 the build wasn't processed in time (the caller
warns, the text is still attached to the GitHub release); anything else is an error.

Authentication is a team API key (ASC_KEY_ID, ASC_ISSUER_ID, and ASC_KEY_PATH, the .p8 file),
signed into a short-lived ES256 token with the openssl command-line tool, so this needs only
Python's standard library and openssl (both on GitHub's Linux and macOS runners).
"""
from __future__ import annotations

import argparse
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.appstoreconnect.apple.com/v1"
WHATS_NEW_LIMIT = 4000  # App Store Connect's limit for "What to Test"


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def der_to_raw(der: bytes) -> bytes:
    """An ECDSA signature from openssl (DER: SEQUENCE of two INTEGERs) as JWS wants it: r || s."""
    if der[0] != 0x30:
        raise ValueError("not a DER sequence")
    i = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    parts = []
    for _ in range(2):
        if der[i] != 0x02:
            raise ValueError("not a DER integer")
        length = der[i + 1]
        value = der[i + 2 : i + 2 + length].lstrip(b"\x00")
        parts.append(value.rjust(32, b"\x00"))
        i += 2 + length
    return parts[0] + parts[1]


def token(key_id: str, issuer: str, key_path: str) -> str:
    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    now = int(time.time())
    # Apple accepts at most 20 minutes; a fresh token is made for every request.
    claims = {"iss": issuer, "iat": now, "exp": now + 15 * 60, "aud": "appstoreconnect-v1"}
    signing_input = f"{b64url(json.dumps(header).encode())}.{b64url(json.dumps(claims).encode())}"
    der = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", key_path],
        input=signing_input.encode(), capture_output=True, check=True,
    ).stdout
    return f"{signing_input}.{b64url(der_to_raw(der))}"


class Client:
    def __init__(self, key_id: str, issuer: str, key_path: str):
        self.key = (key_id, issuer, key_path)

    def request(self, method: str, path: str, body: dict | None = None, query: dict | None = None) -> dict:
        url = API + path + ("?" + urllib.parse.urlencode(query) if query else "")
        data = json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(url, data=data, method=method, headers={
            "Authorization": f"Bearer {token(*self.key)}",
            "Content-Type": "application/json",
        })
        try:
            with urllib.request.urlopen(req, timeout=60) as response:
                raw = response.read()
        except urllib.error.HTTPError as error:
            detail = error.read().decode(errors="replace")
            raise SystemExit(f"App Store Connect: {method} {path} failed ({error.code}): {detail}") from None
        return json.loads(raw) if raw else {}


def find_build(client: Client, bundle_id: str, version: str, build: str) -> dict | None:
    apps = client.request("GET", "/apps", query={"filter[bundleId]": bundle_id, "fields[apps]": "bundleId"})["data"]
    app = next((a for a in apps if a["attributes"]["bundleId"] == bundle_id), None)
    if app is None:
        raise SystemExit(f"No app with bundle ID {bundle_id} in App Store Connect: create the app record first")
    builds = client.request("GET", "/builds", query={
        "filter[app]": app["id"],
        "filter[version]": build,
        "filter[preReleaseVersion.version]": version,
        "fields[builds]": "version,processingState",
        "limit": "1",
    })["data"]
    return builds[0] if builds else None


def set_what_to_test(client: Client, build_id: str, locale: str, text: str) -> None:
    localizations = client.request("GET", f"/builds/{build_id}/betaBuildLocalizations")["data"]
    existing = next((l for l in localizations if l["attributes"]["locale"] == locale), None)
    if existing:
        client.request("PATCH", f"/betaBuildLocalizations/{existing['id']}", {"data": {
            "type": "betaBuildLocalizations", "id": existing["id"], "attributes": {"whatsNew": text},
        }})
    else:
        client.request("POST", "/betaBuildLocalizations", {"data": {
            "type": "betaBuildLocalizations",
            "attributes": {"locale": locale, "whatsNew": text},
            "relationships": {"build": {"data": {"type": "builds", "id": build_id}}},
        }})


def what_to_test(args: argparse.Namespace) -> int:
    client = Client(os.environ["ASC_KEY_ID"], os.environ["ASC_ISSUER_ID"], os.environ["ASC_KEY_PATH"])
    with open(args.text_file, encoding="utf-8") as f:
        text = f.read().strip()
    if len(text) > WHATS_NEW_LIMIT:
        text = text[: WHATS_NEW_LIMIT - 1].rstrip() + "…"
    deadline = time.monotonic() + args.wait_minutes * 60
    state = "not found yet"
    while True:
        build = find_build(client, args.bundle_id, args.version, args.build)
        if build:
            state = build["attributes"]["processingState"]
            if state == "VALID":
                set_what_to_test(client, build["id"], args.locale, text)
                print(f"What to Test set on {args.version} ({args.build}).")
                return 0
            if state in ("FAILED", "INVALID"):
                raise SystemExit(f"App Store Connect rejected {args.version} ({args.build}): {state}; its email says why")
        if time.monotonic() >= deadline:
            print(f"{args.version} ({args.build}) is still {state} after {args.wait_minutes} minutes.")
            return 3
        print(f"{args.version} ({args.build}): {state}; checking again in a minute.", flush=True)
        time.sleep(60)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    wtt = commands.add_parser("what-to-test", help="wait for the build, then set its What to Test text")
    wtt.add_argument("--bundle-id", required=True)
    wtt.add_argument("--version", required=True, help="the marketing version (CFBundleShortVersionString)")
    wtt.add_argument("--build", required=True, help="the build number (CFBundleVersion)")
    wtt.add_argument("--text-file", required=True)
    wtt.add_argument("--locale", default="en-US")
    wtt.add_argument("--wait-minutes", type=int, default=30)
    args = parser.parse_args()
    return what_to_test(args)


if __name__ == "__main__":
    sys.exit(main())
