#!/usr/bin/env python3
"""Small App Store Connect submission helper for XiaoXiao Music.

This script intentionally keeps credentials out of the repository. Provide the
API key id, issuer id, and p8 path at runtime.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import mimetypes
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass
from pathlib import Path
from typing import Any


BASE_URL = "https://api.appstoreconnect.apple.com/v1"


class AscError(RuntimeError):
    def __init__(self, method: str, url: str, status: int, body: str):
        super().__init__(f"{method} {url} failed with HTTP {status}: {body}")
        self.method = method
        self.url = url
        self.status = status
        self.body = body


@dataclass(frozen=True)
class ScreenshotTarget:
    localization_id: str
    display_type: str
    files: tuple[Path, ...]


class AscClient:
    def __init__(self, token: str):
        self.token = token

    def request(
        self,
        method: str,
        path_or_url: str,
        body: dict[str, Any] | None = None,
        *,
        authorized: bool = True,
        raw_body: bytes | None = None,
        headers: dict[str, str] | None = None,
    ) -> tuple[int, dict[str, Any] | None, bytes]:
        url = path_or_url if path_or_url.startswith("http") else f"{BASE_URL}{path_or_url}"
        data: bytes | None
        request_headers = dict(headers or {})
        if body is not None:
            data = json.dumps(body, ensure_ascii=False).encode("utf-8")
            request_headers.setdefault("Content-Type", "application/json")
        else:
            data = raw_body
        if authorized:
            request_headers["Authorization"] = f"Bearer {self.token}"

        req = urllib.request.Request(url, data=data, headers=request_headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=120) as response:
                payload = response.read()
                parsed = json.loads(payload.decode("utf-8")) if payload else None
                return response.status, parsed, payload
        except urllib.error.HTTPError as exc:
            error_body = exc.read().decode("utf-8", errors="replace")
            raise AscError(method, url, exc.code, error_body) from exc

    def get(self, path: str) -> dict[str, Any]:
        _, parsed, _ = self.request("GET", path)
        return parsed or {}

    def post(self, path: str, body: dict[str, Any]) -> dict[str, Any]:
        _, parsed, _ = self.request("POST", path, body)
        return parsed or {}

    def patch(self, path: str, body: dict[str, Any]) -> dict[str, Any]:
        _, parsed, _ = self.request("PATCH", path, body)
        return parsed or {}

    def put_upload(self, url: str, payload: bytes, headers: dict[str, str]) -> None:
        self.request("PUT", url, authorized=False, raw_body=payload, headers=headers)


def generate_jwt(api_key: str, issuer_id: str, p8_path: Path) -> str:
    command = [
        "/usr/bin/xcrun",
        "altool",
        "--generate-jwt",
        "--apiKey",
        api_key,
        "--apiIssuer",
        issuer_id,
        "--p8-file-path",
        str(p8_path),
    ]
    completed = subprocess.run(command, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=True)
    for line in completed.stdout.splitlines():
        if line.count(".") == 2 and all(part for part in line.split(".")):
            return line.strip()
    raise RuntimeError("Could not parse App Store Connect JWT from xcrun output.")


def resource(resource_type: str, resource_id: str) -> dict[str, str]:
    return {"type": resource_type, "id": resource_id}


def update_app_declarations(client: AscClient, app_id: str, app_info_id: str) -> None:
    client.patch(
        f"/apps/{app_id}",
        {
            "data": {
                "type": "apps",
                "id": app_id,
                "attributes": {
                    "contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT",
                },
            }
        },
    )
    print("content rights: set")

    client.patch(
        f"/appInfos/{app_info_id}",
        {
            "data": {
                "type": "appInfos",
                "id": app_info_id,
                "relationships": {
                    "primaryCategory": {"data": resource("appCategories", "MUSIC")},
                },
            }
        },
    )
    print("primary category: MUSIC")

    none_fields = {
        "alcoholTobaccoOrDrugUseOrReferences": "NONE",
        "contests": "NONE",
        "gamblingSimulated": "NONE",
        "gunsOrOtherWeapons": "NONE",
        "medicalOrTreatmentInformation": "NONE",
        "profanityOrCrudeHumor": "NONE",
        "sexualContentGraphicAndNudity": "NONE",
        "sexualContentOrNudity": "NONE",
        "horrorOrFearThemes": "NONE",
        "matureOrSuggestiveThemes": "NONE",
        "violenceCartoonOrFantasy": "NONE",
        "violenceRealisticProlongedGraphicOrSadistic": "NONE",
        "violenceRealistic": "NONE",
        "ageRatingOverrideV2": "NONE",
        "koreaAgeRatingOverride": "NONE",
    }
    false_fields = {
        "advertising": False,
        "gambling": False,
        "healthOrWellnessTopics": False,
        "lootBox": False,
        "messagingAndChat": False,
        "parentalControls": False,
        "ageAssurance": False,
        "socialMedia": False,
        "socialMediaAgeRestricted": False,
        "unrestrictedWebAccess": False,
        "userGeneratedContent": False,
    }
    client.patch(
        f"/ageRatingDeclarations/{app_info_id}",
        {
            "data": {
                "type": "ageRatingDeclarations",
                "id": app_info_id,
                "attributes": {
                    **none_fields,
                    **false_fields,
                    "kidsAgeBand": None,
                    "developerAgeRatingInfoUrl": None,
                },
            }
        },
    )
    print("age rating declaration: set")


def update_build_encryption(client: AscClient, build_ids: list[str]) -> None:
    for build_id in build_ids:
        try:
            client.patch(
                f"/builds/{build_id}",
                {
                    "data": {
                        "type": "builds",
                        "id": build_id,
                        "attributes": {"usesNonExemptEncryption": False},
                    }
                },
            )
            print(f"build encryption: {build_id} false")
        except AscError as exc:
            if exc.status == 409 and "already set" in exc.body:
                print(f"build encryption: {build_id} already set")
                continue
            raise


def review_detail_payload(version_id: str, email: str, phone: str) -> dict[str, Any]:
    return {
        "data": {
            "type": "appStoreReviewDetails",
            "attributes": {
                "contactFirstName": "XF",
                "contactLastName": "Studio",
                "contactPhone": phone,
                "contactEmail": email,
                "demoAccountName": None,
                "demoAccountPassword": None,
                "demoAccountRequired": False,
                "notes": (
                    "No sign-in or demo account is required. Open the app and search a music keyword "
                    "to review search, playback, playlist, lyrics, queue, and share features."
                ),
            },
            "relationships": {
                "appStoreVersion": {"data": resource("appStoreVersions", version_id)},
            },
        }
    }


def review_detail_demo_not_required_payload(detail_id: str) -> dict[str, Any]:
    return {
        "data": {
            "type": "appStoreReviewDetails",
            "id": detail_id,
            "attributes": {
                "demoAccountName": None,
                "demoAccountPassword": None,
                "demoAccountRequired": False,
                "notes": (
                    "No sign-in or demo account is required. Open the app and search a music keyword "
                    "to review search, playback, playlist, lyrics, queue, and share features."
                ),
            },
        }
    }


def upsert_review_detail(client: AscClient, version_id: str, email: str, phone: str) -> None:
    version = client.get(f"/appStoreVersions/{version_id}?include=appStoreReviewDetail")
    detail_ref = version["data"].get("relationships", {}).get("appStoreReviewDetail", {}).get("data")
    if detail_ref and detail_ref.get("id"):
        payload = review_detail_payload(version_id, email, phone)
        payload["data"]["id"] = detail_ref["id"]
        payload["data"].pop("relationships", None)
        client.patch(f"/appStoreReviewDetails/{detail_ref['id']}", payload)
        print(f"review detail: updated {version_id}")
        return
    client.post("/appStoreReviewDetails", review_detail_payload(version_id, email, phone))
    print(f"review detail: created {version_id}")


def update_existing_review_detail_without_contact(client: AscClient, version_id: str) -> bool:
    version = client.get(f"/appStoreVersions/{version_id}?include=appStoreReviewDetail")
    detail_ref = version["data"].get("relationships", {}).get("appStoreReviewDetail", {}).get("data")
    if not detail_ref or not detail_ref.get("id"):
        return False
    client.patch(
        f"/appStoreReviewDetails/{detail_ref['id']}",
        review_detail_demo_not_required_payload(detail_ref["id"]),
    )
    print(f"review detail: updated demo flag {version_id}")
    return True


def get_or_create_screenshot_set(client: AscClient, localization_id: str, display_type: str) -> str:
    encoded_include = urllib.parse.urlencode(
        {"include": "appScreenshots", "limit": "50", "limit[appScreenshots]": "50"}
    )
    current = client.get(f"/appStoreVersionLocalizations/{localization_id}/appScreenshotSets?{encoded_include}")
    for item in current.get("data", []):
        if item.get("attributes", {}).get("screenshotDisplayType") == display_type:
            return item["id"]

    payload = {
        "data": {
            "type": "appScreenshotSets",
            "attributes": {"screenshotDisplayType": display_type},
            "relationships": {
                "appStoreVersionLocalization": {
                    "data": resource("appStoreVersionLocalizations", localization_id)
                }
            },
        }
    }
    created = client.post("/appScreenshotSets", payload)
    screenshot_set_id = created["data"]["id"]
    print(f"screenshot set: created {display_type}")
    return screenshot_set_id


def upload_screenshot(client: AscClient, screenshot_set_id: str, path: Path) -> str:
    data = path.read_bytes()
    create_payload = {
        "data": {
            "type": "appScreenshots",
            "attributes": {"fileSize": len(data), "fileName": path.name},
            "relationships": {
                "appScreenshotSet": {"data": resource("appScreenshotSets", screenshot_set_id)}
            },
        }
    }
    created = client.post("/appScreenshots", create_payload)
    screenshot_id = created["data"]["id"]
    operations = created["data"].get("attributes", {}).get("uploadOperations") or []
    if not operations:
        raise RuntimeError(f"No upload operations returned for {path}")

    for operation in operations:
        offset = int(operation.get("offset") or 0)
        length = int(operation.get("length") or len(data))
        chunk = data[offset : offset + length]
        headers = {header["name"]: header["value"] for header in operation.get("requestHeaders", [])}
        headers.setdefault("Content-Type", mimetypes.guess_type(path.name)[0] or "image/png")
        headers.setdefault("Content-Length", str(len(chunk)))
        client.put_upload(operation["url"], chunk, headers)

    checksum = hashlib.md5(data).hexdigest()
    client.patch(
        f"/appScreenshots/{screenshot_id}",
        {
            "data": {
                "type": "appScreenshots",
                "id": screenshot_id,
                "attributes": {"sourceFileChecksum": checksum, "uploaded": True},
            }
        },
    )
    print(f"screenshot: uploaded {path.name}")
    return screenshot_id


def upload_screenshot_targets(client: AscClient, targets: list[ScreenshotTarget], replace: bool) -> None:
    for target in targets:
        screenshot_set_id = get_or_create_screenshot_set(
            client, target.localization_id, target.display_type
        )
        if replace:
            current = client.get(f"/appScreenshotSets/{screenshot_set_id}/appScreenshots?limit=50")
            for screenshot in current.get("data", []):
                client.request("DELETE", f"/appScreenshots/{screenshot['id']}")
                print(f"screenshot: deleted {screenshot['id']}")
        for file_path in target.files:
            upload_screenshot(client, screenshot_set_id, file_path)


def poll_screenshots(client: AscClient, targets: list[ScreenshotTarget], timeout_seconds: int) -> None:
    deadline = time.time() + timeout_seconds
    set_ids = [
        get_or_create_screenshot_set(client, target.localization_id, target.display_type)
        for target in targets
    ]
    while True:
        states: list[str] = []
        for set_id in set_ids:
            listing = client.get(f"/appScreenshotSets/{set_id}/appScreenshots?limit=50")
            for screenshot in listing.get("data", []):
                state = (
                    screenshot.get("attributes", {})
                    .get("assetDeliveryState", {})
                    .get("state", "UNKNOWN")
                )
                states.append(state)
        if states and all(state == "COMPLETE" for state in states):
            print("screenshots: complete")
            return
        if time.time() >= deadline:
            print(f"screenshots: still processing {states}")
            return
        time.sleep(10)


def find_free_price_point(client: AscClient, app_id: str, territory: str) -> str:
    query = urllib.parse.urlencode({"filter[territory]": territory, "limit": "200"})
    price_points = client.get(f"/apps/{app_id}/appPricePoints?{query}")
    for item in price_points.get("data", []):
        if float(item.get("attributes", {}).get("customerPrice", "1")) == 0:
            return item["id"]
    raise RuntimeError(f"Could not find free price point for {territory}")


def set_free_price(client: AscClient, app_id: str, territory: str) -> None:
    price_point_id = find_free_price_point(client, app_id, territory)
    inline_price_id = "${xxmusic-free-price}"
    payload = {
        "data": {
            "type": "appPriceSchedules",
            "relationships": {
                "app": {"data": resource("apps", app_id)},
                "baseTerritory": {"data": resource("territories", territory)},
                "manualPrices": {"data": [resource("appPrices", inline_price_id)]},
            },
        },
        "included": [
            {
                "type": "appPrices",
                "id": inline_price_id,
                "attributes": {"startDate": None, "endDate": None},
                "relationships": {
                    "appPricePoint": {"data": resource("appPricePoints", price_point_id)}
                },
            }
        ],
    }
    try:
        client.post("/appPriceSchedules", payload)
        print("price: free")
    except AscError as exc:
        if exc.status == 409:
            summary = "existing schedule kept"
            try:
                errors = json.loads(exc.body).get("errors", [])
                if errors:
                    summary = f"{errors[0].get('code')}: {errors[0].get('detail')}"
            except json.JSONDecodeError:
                pass
            print(f"price: {summary}")
            return
        raise


def get_review_submission(client: AscClient, app_id: str, platform: str) -> str:
    query = urllib.parse.urlencode({"include": "items", "limit": "20"})
    current = client.get(f"/apps/{app_id}/reviewSubmissions?{query}")
    for item in current.get("data", []):
        attrs = item.get("attributes", {})
        if attrs.get("platform") == platform and attrs.get("state") == "READY_FOR_REVIEW":
            return item["id"]

    payload = {
        "data": {
            "type": "reviewSubmissions",
            "attributes": {"platform": platform},
            "relationships": {"app": {"data": resource("apps", app_id)}},
        }
    }
    created = client.post("/reviewSubmissions", payload)
    submission_id = created["data"]["id"]
    print(f"review submission: created {platform}")
    return submission_id


def add_review_item(client: AscClient, submission_id: str, version_id: str) -> None:
    current = client.get(f"/reviewSubmissions/{submission_id}/items?limit=20")
    for item in current.get("data", []):
        rel = item.get("relationships", {}).get("appStoreVersion", {}).get("data")
        attrs = item.get("attributes", {})
        if rel and rel.get("id") == version_id and not attrs.get("removed"):
            print(f"review item: already present {version_id}")
            return
    payload = {
        "data": {
            "type": "reviewSubmissionItems",
            "relationships": {
                "reviewSubmission": {"data": resource("reviewSubmissions", submission_id)},
                "appStoreVersion": {"data": resource("appStoreVersions", version_id)},
            },
        }
    }
    client.post("/reviewSubmissionItems", payload)
    print(f"review item: added {version_id}")


def submit_review(client: AscClient, submission_id: str) -> None:
    payload = {
        "data": {
            "type": "reviewSubmissions",
            "id": submission_id,
            "attributes": {"submitted": True},
        }
    }
    client.patch(f"/reviewSubmissions/{submission_id}", payload)
    print(f"review submission: submitted {submission_id}")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--api-key", required=True)
    parser.add_argument("--issuer-id", required=True)
    parser.add_argument("--p8-path", required=True, type=Path)
    parser.add_argument("--app-id", required=True)
    parser.add_argument("--app-info-id", required=True)
    parser.add_argument("--review-email", required=True)
    parser.add_argument("--review-phone", default="")
    parser.add_argument("--ios-version-id", required=True)
    parser.add_argument("--mac-version-id", required=True)
    parser.add_argument("--ios-build-id", required=True)
    parser.add_argument("--mac-build-id", required=True)
    parser.add_argument("--ios-localization-id", required=True)
    parser.add_argument("--mac-localization-id", required=True)
    parser.add_argument("--screenshots-dir", required=True, type=Path)
    parser.add_argument("--replace-screenshots", action="store_true")
    parser.add_argument("--set-price", action="store_true")
    parser.add_argument("--skip-declarations", action="store_true")
    parser.add_argument("--skip-screenshots", action="store_true")
    parser.add_argument("--stage-review-items", action="store_true")
    parser.add_argument("--submit", action="store_true")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    token = generate_jwt(args.api_key, args.issuer_id, args.p8_path)
    client = AscClient(token)

    if not args.skip_declarations:
        update_app_declarations(client, args.app_id, args.app_info_id)
        update_build_encryption(client, [args.ios_build_id, args.mac_build_id])
    if args.review_phone:
        upsert_review_detail(client, args.ios_version_id, args.review_email, args.review_phone)
        upsert_review_detail(client, args.mac_version_id, args.review_email, args.review_phone)
    else:
        ios_updated = update_existing_review_detail_without_contact(client, args.ios_version_id)
        mac_updated = update_existing_review_detail_without_contact(client, args.mac_version_id)
        if not (ios_updated and mac_updated):
            print("review detail: skipped because review phone is missing")
    if args.set_price:
        set_free_price(client, args.app_id, "USA")

    screenshots = args.screenshots_dir
    targets = [
        ScreenshotTarget(
            args.ios_localization_id,
            "APP_IPHONE_65",
            (
                screenshots / "iphone-6-5-01-full.png",
                screenshots / "iphone-6-5-02-queue.png",
                screenshots / "iphone-6-5-03-minimal.png",
            ),
        ),
        ScreenshotTarget(
            args.ios_localization_id,
            "APP_IPAD_PRO_3GEN_129",
            (screenshots / "ipad-12-9-01-full.png",),
        ),
        ScreenshotTarget(
            args.mac_localization_id,
            "APP_DESKTOP",
            (screenshots / "macos-01-full.png",),
        ),
    ]
    missing = [path for target in targets for path in target.files if not path.exists()]
    if missing:
        raise FileNotFoundError("Missing screenshots: " + ", ".join(str(path) for path in missing))
    if not args.skip_screenshots:
        upload_screenshot_targets(client, targets, args.replace_screenshots)
        poll_screenshots(client, targets, timeout_seconds=300)

    if args.stage_review_items or args.submit:
        ios_submission = get_review_submission(client, args.app_id, "IOS")
        mac_submission = get_review_submission(client, args.app_id, "MAC_OS")
        add_review_item(client, ios_submission, args.ios_version_id)
        add_review_item(client, mac_submission, args.mac_version_id)
    if args.submit:
        submit_review(client, ios_submission)
        submit_review(client, mac_submission)

    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except AscError as exc:
        print(str(exc), file=sys.stderr)
        raise SystemExit(1)
