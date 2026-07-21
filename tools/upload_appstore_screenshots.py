#!/usr/bin/env python3
import hashlib
import json
import pathlib
import subprocess
import sys
import time
import urllib.error
import urllib.request


API = "https://api.appstoreconnect.apple.com/v1"


def api_request(token, method, path, payload=None):
    data = None if payload is None else json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        f"{API}{path}",
        data=data,
        method=method,
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=45) as response:
            body = response.read()
            return json.loads(body.decode("utf-8")) if body else None
    except urllib.error.HTTPError as error:
        body = error.read().decode("utf-8")
        raise RuntimeError(f"{method} {path} failed: {body}") from error


def upload_operation(operation, file_path):
    command = [
        "curl",
        "--connect-timeout",
        "10",
        "--max-time",
        "120",
        "-sS",
        "-X",
        operation["method"],
    ]
    for header in operation.get("requestHeaders") or []:
        command += ["-H", f"{header['name']}: {header['value']}"]
    command += ["--data-binary", f"@{file_path}", operation["url"]]
    subprocess.check_call(command)


def upload_file(token, screenshot_set_id, file_path):
    file_size = file_path.stat().st_size
    created = api_request(
        token,
        "POST",
        "/appScreenshots",
        {
            "data": {
                "type": "appScreenshots",
                "attributes": {
                    "fileName": file_path.name,
                    "fileSize": file_size,
                },
                "relationships": {
                    "appScreenshotSet": {
                        "data": {
                            "type": "appScreenshotSets",
                            "id": screenshot_set_id,
                        }
                    }
                },
            }
        },
    )
    screenshot_id = created["data"]["id"]
    operations = created["data"]["attributes"]["uploadOperations"]
    for operation in operations:
        upload_operation(operation, file_path)

    checksum = hashlib.md5(file_path.read_bytes()).hexdigest()
    try:
        updated = api_request(
            token,
            "PATCH",
            f"/appScreenshots/{screenshot_id}",
            {
                "data": {
                    "type": "appScreenshots",
                    "id": screenshot_id,
                    "attributes": {
                        "sourceFileChecksum": checksum,
                        "uploaded": True,
                    },
                }
            },
        )
    except RuntimeError:
        updated = api_request(
            token,
            "PATCH",
            f"/appScreenshots/{screenshot_id}",
            {
                "data": {
                    "type": "appScreenshots",
                    "id": screenshot_id,
                    "attributes": {
                        "sourceFileChecksum": checksum,
                    },
                }
            },
        )

    print(f"uploaded {file_path.name}: {screenshot_id}")
    return screenshot_id, updated


def main():
    if len(sys.argv) != 4:
        print("usage: upload_appstore_screenshots.py TOKEN_FILE SCREENSHOT_SET_ID SCREENSHOT_DIR", file=sys.stderr)
        return 2

    token = pathlib.Path(sys.argv[1]).read_text().strip()
    screenshot_set_id = sys.argv[2]
    screenshot_dir = pathlib.Path(sys.argv[3])
    files = sorted(screenshot_dir.glob("*.png"))
    if not files:
        raise SystemExit(f"no png files in {screenshot_dir}")

    uploaded_ids = []
    for file_path in files:
        uploaded_ids.append(upload_file(token, screenshot_set_id, file_path)[0])
        time.sleep(1)

    print("ids:", ",".join(uploaded_ids))


if __name__ == "__main__":
    raise SystemExit(main())
