#!/usr/bin/env python3
"""Replace an App Store version's screenshots with the framed sets, through App Store Connect.

Usage:
  scripts/release/upload_app_store_screenshots.py                 # show what would change
  scripts/release/upload_app_store_screenshots.py --apply         # replace the screenshots

A run without --apply only reads: it prints, for each set, the screenshots now
on the version and the files that would replace them. Nothing is submitted for
review either way; the screenshots belong to a version that is still editable.

Credentials are the ones scripts/xcode_cloud_monitor.py uses: a local config
(default ~/.config/plinx/xcode-cloud.env) naming an App Store Connect API key
whose role may edit app metadata (App Manager or Admin). The key, the token
and the Authorization header are never printed.

Each folder under screenshots/app-store-demo is one device's set, in file
order. A folder is uploaded only when its App Store display type is known:
the two built in below, or one given with --set folder=DISPLAY_TYPE.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import sys
import time
from typing import Any
import urllib.error
import urllib.parse
import urllib.request

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from xcode_cloud_monitor import (  # noqa: E402
    API_ORIGIN,
    DEFAULT_CONFIG,
    MonitorError,
    create_jwt,
    resolved_config,
    safe_apple_error,
)

ROOT = Path(__file__).resolve().parents[2]
BUNDLE_ID = "com.bballdavis.plinx"
DEFAULT_SETS = {"iphone-6.9": "APP_IPHONE_67", "ipad-13": "APP_IPAD_PRO_3GEN_129"}
# The states in which App Store Connect lets a version's metadata change.
EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"}
RESOURCE_ID = re.compile(r"[A-Za-z0-9-]+")


class Client:
    """The handful of App Store Connect calls this script makes, and no others."""

    def __init__(self, config: dict[str, str]):
        self._config = config

    def call(self, method: str, path: str, query: dict[str, Any] | None = None, body: dict[str, Any] | None = None) -> dict[str, Any]:
        if not path.startswith("/v1/") or ".." in path:
            raise MonitorError("Refusing an unexpected App Store Connect API path.")
        if method == "DELETE" and not re.fullmatch(r"/v1/appScreenshots/[A-Za-z0-9-]+", path):
            raise MonitorError("Refusing to delete anything but a screenshot.")
        if method not in {"GET", "POST", "PATCH", "DELETE"}:
            raise MonitorError(f"Refusing unsupported App Store Connect method: {method}.")
        url = f"{API_ORIGIN}{path}"
        if query:
            url = f"{url}?{urllib.parse.urlencode(query, doseq=True)}"
        token = create_jwt(self._config["PLINX_ASC_KEY_ID"], self._config["PLINX_ASC_ISSUER_ID"], Path(self._config["PLINX_ASC_KEY_PATH"]))
        headers = {"Authorization": f"Bearer {token}", "Accept": "application/json", "User-Agent": "Plinx-Screenshots/1"}
        data = None
        if body is not None:
            headers["Content-Type"] = "application/json"
            data = json.dumps(body, separators=(",", ":")).encode("utf-8")
        request = urllib.request.Request(url, data=data, headers=headers, method=method)
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                raw = response.read()
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as exc:
            raise MonitorError(safe_apple_error(exc.read(), exc.code)) from exc
        except urllib.error.URLError as exc:
            raise MonitorError(f"Could not reach App Store Connect: {exc.reason}.") from exc

    def all(self, path: str, query: dict[str, Any] | None = None) -> list[dict[str, Any]]:
        return self.call("GET", path, {"limit": 200, **(query or {})}).get("data", [])


def resource_id(resource: dict[str, Any]) -> str:
    value = str(resource.get("id", ""))
    if not RESOURCE_ID.fullmatch(value):
        raise MonitorError("App Store Connect returned an unexpected resource id.")
    return value


def find_version(client: Client, wanted: str | None) -> dict[str, Any]:
    apps = client.all("/v1/apps", {"filter[bundleId]": BUNDLE_ID})
    if len(apps) != 1:
        raise MonitorError(f"Expected one app with bundle id {BUNDLE_ID}; found {len(apps)}.")
    versions = client.all(f"/v1/apps/{resource_id(apps[0])}/appStoreVersions", {"filter[platform]": "IOS"})
    editable = [v for v in versions if v["attributes"].get("appStoreState") in EDITABLE]
    if wanted:
        editable = [v for v in editable if v["attributes"].get("versionString") == wanted]
    if len(editable) != 1:
        seen = ", ".join(f'{v["attributes"].get("versionString")} ({v["attributes"].get("appStoreState")})' for v in versions) or "none"
        raise MonitorError(f"Expected one editable iOS version{f' {wanted}' if wanted else ''}; the app has: {seen}.")
    return editable[0]


def upload(client: Client, set_id: str, file: Path) -> str:
    content = file.read_bytes()
    created = client.call("POST", "/v1/appScreenshots", body={"data": {
        "type": "appScreenshots",
        "attributes": {"fileName": file.name, "fileSize": len(content)},
        "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": set_id}}},
    }})["data"]
    screenshot = resource_id(created)
    for operation in created["attributes"].get("uploadOperations") or []:
        # Apple names where each part goes and with which headers; the part carries no credential of ours.
        target = str(operation["url"])
        if not target.startswith("https://"):
            raise MonitorError("App Store Connect returned an unexpected upload address.")
        part = content[operation["offset"]: operation["offset"] + operation["length"]]
        request = urllib.request.Request(target, data=part, method=operation["method"],
                                         headers={h["name"]: h["value"] for h in operation.get("requestHeaders") or []})
        try:
            urllib.request.urlopen(request, timeout=300).close()
        except urllib.error.URLError as exc:
            raise MonitorError(f"Uploading {file.name} failed: {getattr(exc, 'reason', exc)}.") from exc
    client.call("PATCH", f"/v1/appScreenshots/{screenshot}", body={"data": {
        "type": "appScreenshots", "id": screenshot,
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(content).hexdigest()},
    }})
    return screenshot


def wait_until_processed(client: Client, screenshots: dict[str, str]) -> bool:
    """Whether App Store Connect accepted every uploaded image. `screenshots` maps an id to its file name."""
    pending, ok = dict(screenshots), True
    for _ in range(60):
        for screenshot, name in list(pending.items()):
            state = (client.call("GET", f"/v1/appScreenshots/{screenshot}")["data"]["attributes"].get("assetDeliveryState") or {})
            if state.get("state") == "COMPLETE":
                del pending[screenshot]
            elif state.get("state") == "FAILED":
                errors = "; ".join(str(e.get("description") or e.get("code")) for e in state.get("errors") or []) or "no reason given"
                print(f"  REJECTED {name}: {errors}")
                del pending[screenshot]
                ok = False
        if not pending:
            return ok
        time.sleep(5)
    print(f"  Still processing after five minutes: {', '.join(pending.values())}")
    return False


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--folder", type=Path, default=ROOT / "screenshots/app-store-demo")
    parser.add_argument("--version", help="Version string, when more than one version is editable")
    parser.add_argument("--locale", default="en-US")
    parser.add_argument("--set", action="append", default=[], metavar="FOLDER=DISPLAY_TYPE",
                        help="Upload a folder as this App Store screenshot display type")
    parser.add_argument("--config", type=Path, default=DEFAULT_CONFIG)
    parser.add_argument("--apply", action="store_true", help="Replace the screenshots; without it nothing changes")
    args = parser.parse_args(argv)

    sets = dict(DEFAULT_SETS)
    for pair in args.set:
        folder, _, display = pair.partition("=")
        if not folder or not re.fullmatch(r"[A-Z0-9_]+", display):
            parser.error(f"--set takes FOLDER=DISPLAY_TYPE, not {pair}")
        sets[folder] = display

    try:
        client = Client(resolved_config(args.config))
        version = find_version(client, args.version)
        print(f'Version {version["attributes"]["versionString"]} ({version["attributes"]["appStoreState"]}), locale {args.locale}')
        localizations = [l for l in client.all(f"/v1/appStoreVersions/{resource_id(version)}/appStoreVersionLocalizations")
                         if l["attributes"].get("locale") == args.locale]
        if len(localizations) != 1:
            raise MonitorError(f"The version has no {args.locale} localization.")
        localization = resource_id(localizations[0])
        existing = {s["attributes"]["screenshotDisplayType"]: resource_id(s)
                    for s in client.all(f"/v1/appStoreVersionLocalizations/{localization}/appScreenshotSets")}
        print(f"Display types on the version now: {', '.join(sorted(existing)) or 'none'}")

        ok = True
        for folder in sorted(p for p in args.folder.iterdir() if p.is_dir()):
            files = sorted(folder.glob("*.png"))
            display = sets.get(folder.name)
            if not display:
                print(f"\n{folder.name}: skipped, no display type known (pass --set {folder.name}=DISPLAY_TYPE)")
                continue
            if not 1 <= len(files) <= 10:
                raise MonitorError(f"{folder.name} holds {len(files)} images; a set takes one to ten.")
            set_id = existing.get(display)
            current = client.all(f"/v1/appScreenshotSets/{set_id}/appScreenshots") if set_id else []
            print(f"\n{folder.name} -> {display}: {len(current)} on the version now, {len(files)} to upload")
            for screenshot in current:
                print(f'  remove  {screenshot["attributes"].get("fileName")}')
            for file in files:
                print(f"  add     {file.name}  ({file.stat().st_size / 1_000_000:.1f} MB)")
            if not args.apply:
                continue
            if not set_id:
                set_id = resource_id(client.call("POST", "/v1/appScreenshotSets", body={"data": {
                    "type": "appScreenshotSets",
                    "attributes": {"screenshotDisplayType": display},
                    "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": localization}}},
                }})["data"])
            for screenshot in current:
                client.call("DELETE", f"/v1/appScreenshots/{resource_id(screenshot)}")
            uploaded = {upload(client, set_id, file): file.name for file in files}
            # The set shows its screenshots in this order.
            client.call("PATCH", f"/v1/appScreenshotSets/{set_id}/relationships/appScreenshots",
                        body={"data": [{"type": "appScreenshots", "id": screenshot} for screenshot in uploaded]})
            ok = wait_until_processed(client, uploaded) and ok
            print("  uploaded" if ok else "  uploaded, with problems above")
        if not args.apply:
            print("\nNothing was changed. Run again with --apply to replace the screenshots.")
        return 0 if ok else 1
    except MonitorError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
