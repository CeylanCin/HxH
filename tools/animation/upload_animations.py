#!/usr/bin/env python3
"""Upload the exported combat animations through the Roblox Open Cloud Assets API.

    python tools/animation/upload_animations.py                       # DRY RUN: shows what would be uploaded
    python tools/animation/upload_animations.py --slot Weave --scale 1.0 --upload   # upload one animation
    python tools/animation/upload_animations.py --upload              # upload everything that changed

SECRET HANDLING: the API key is read ONLY from the ROBLOX_API_KEY environment variable, sent in the
x-api-key header of the HTTPS request, and never printed, logged, written to a file or put in a
command line. Error output never includes request headers.

Idempotent: tools/animation/animation_ids_<creator type>_<creator id>.json (no secrets, one per creator of
animation_config.json, because an animation only plays in experiences of the same owner) records slot, bucket,
assetId and the SHA-256 of the generated file. A file whose hash is already recorded is skipped, and identical
files (scale-independent slots such as the combat idle) share one asset.

Docs: https://create.roblox.com/docs/en-us/cloud/guides/usage-assets
"""

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import export_rbxmx as exporter  # noqa: E402

BASE = "https://apis.roblox.com/assets/v1"
MAX_ATTEMPTS = 6
POLL_SECONDS = 1.5
POLL_TIMEOUT = 180
PENDING = "(pending)"  # dry run: a file that the real run would upload once and share


def get_key():
    key = os.environ.get("ROBLOX_API_KEY", "").strip()
    if not key:
        sys.exit(
            "ROBLOX_API_KEY is not set in the environment. Set it once in your own terminal (the value is not echoed):\n"
            "  PowerShell:  $k = Read-Host 'Roblox API key' -AsSecureString; "
            "[Environment]::SetEnvironmentVariable('ROBLOX_API_KEY', "
            "[Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($k)), 'User')\n"
            "then restart the app that runs this script."
        )
    return key


def load_manifest(path):
    if path.exists():
        return json.loads(path.read_text(encoding="utf-8"))
    return {"version": 1, "entries": []}


def save_manifest(manifest):
    manifest["entries"].sort(key=lambda e: (e["slot"], float(e["bucket"])))
    manifest["path"].write_text(json.dumps({k: v for k, v in manifest.items() if k != "path"}, indent=2) + "\n", encoding="utf-8")


def find_entry(manifest, slot, bucket):
    for e in manifest["entries"]:
        if e["slot"] == slot and e["bucket"] == bucket:
            return e
    return None


def find_by_hash(manifest, sha):
    for e in manifest["entries"]:
        if e["sha256"] == sha and e.get("assetId"):
            return e
    return None


def request(method, url, key, body=None, headers=None):
    """One HTTP call with backoff on 429 and 5xx. Returns (status, parsed JSON). Never logs headers."""
    head = {"x-api-key": key}
    head.update(headers or {})
    delay = 2.0
    for attempt in range(1, MAX_ATTEMPTS + 1):
        req = urllib.request.Request(url, data=body, method=method, headers=head)
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                return resp.status, json.loads(resp.read().decode("utf-8") or "{}")
        except urllib.error.HTTPError as err:
            text = err.read().decode("utf-8", "replace")[:600]
            if err.code == 429 or err.code >= 500:
                wait = float(err.headers.get("Retry-After") or delay)
                print(f"  HTTP {err.code}, retry {attempt}/{MAX_ATTEMPTS} in {wait:.0f}s", flush=True)
                time.sleep(wait)
                delay = min(delay * 2, 60)
                continue
            raise RuntimeError(f"HTTP {err.code} from {method} {url.split('?')[0]}: {text}") from None
        except urllib.error.URLError as err:
            print(f"  network error ({err.reason}), retry {attempt}/{MAX_ATTEMPTS} in {delay:.0f}s", flush=True)
            time.sleep(delay)
            delay = min(delay * 2, 60)
    raise RuntimeError(f"giving up on {method} {url.split('?')[0]} after {MAX_ATTEMPTS} attempts")


def multipart(request_json, filename, content):
    boundary = "----nencombat" + uuid.uuid4().hex
    parts = [
        f'--{boundary}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{request_json}\r\n'.encode(),
        (
            f'--{boundary}\r\nContent-Disposition: form-data; name="fileContent"; filename="{filename}"\r\n'
            f"Content-Type: model/x-rbxm\r\n\r\n"
        ).encode() + content + b"\r\n",
        f"--{boundary}--\r\n".encode(),
    ]
    return b"".join(parts), {"Content-Type": f"multipart/form-data; boundary={boundary}"}


def upload_one(key, cfg, display_name, filename, content):
    creator = cfg["creator"]
    creator_field = {"userId": creator["id"]} if creator["type"] == "user" else {"groupId": creator["id"]}
    request_json = json.dumps({
        "assetType": "Animation",
        "displayName": display_name,
        "description": "Nen combat animation, generated from Config.Combat.Animations (tools/animation).",
        "creationContext": {"creator": creator_field},
    })
    body, head = multipart(request_json, filename, content)
    _, op = request("POST", f"{BASE}/assets", key, body, head)
    path = op.get("path")
    if not path:
        raise RuntimeError(f"unexpected create response: {json.dumps(op)[:300]}")
    started = time.time()
    while time.time() - started < POLL_TIMEOUT:
        _, state = request("GET", f"{BASE}/{path}", key)
        if state.get("done"):
            if "error" in state:
                raise RuntimeError(f"upload rejected by Roblox: {json.dumps(state['error'])[:500]}")
            asset_id = (state.get("response") or {}).get("assetId")
            if not asset_id:
                raise RuntimeError(f"operation done without an assetId: {json.dumps(state)[:500]}")
            return str(asset_id)
        time.sleep(POLL_SECONDS)
    raise RuntimeError(f"operation {path} not done after {POLL_TIMEOUT}s")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--upload", action="store_true", help="actually upload (default is a dry run)")
    ap.add_argument("--slot", help="only this slot")
    ap.add_argument("--scale", type=float, help="only this rig scale")
    ap.add_argument("--force", action="store_true", help="re-upload even when the hash is already recorded")
    args = ap.parse_args()

    cfg = exporter.load_tool_config()
    out_dir = exporter.DEFAULT_OUT
    files = exporter.export_all(out_dir, args.slot, args.scale)
    manifest = load_manifest(exporter.manifest_path(cfg))
    manifest["path"] = exporter.manifest_path(cfg)
    print(f'creator {cfg["creator"]["type"]} {cfg["creator"]["id"]}, manifest {manifest["path"].name}')
    key = get_key() if args.upload else None

    todo, skipped, shared = [], 0, 0
    seen = {}  # sha256 -> assetId uploaded or recorded during this run
    for item in files:
        entry = find_entry(manifest, item["slot"], item["bucket"])
        if entry and entry["sha256"] == item["sha256"] and entry.get("assetId") and not args.force:
            skipped += 1
            seen[item["sha256"]] = entry["assetId"]
            continue
        todo.append(item)

    print(f'{len(files)} files generated: {skipped} already uploaded with the same hash, {len(todo)} to process'
          f'{"" if args.upload else " (DRY RUN, nothing is sent; use --upload)"}')
    done_count = 0
    for item in todo:
        name = f'{cfg["displayNamePrefix"]}_{item["slot"]}_{item["bucket"]}'
        twin = seen.get(item["sha256"]) or (find_by_hash(manifest, item["sha256"]) or {}).get("assetId")
        label = f'{item["slot"]:<16} {item["bucket"]:>5}'
        if twin and not args.force:
            print(f"  {label}  same file as another slot/scale: {'one upload shared' if twin == PENDING else 'reuse asset ' + twin}")
            asset_id = twin
            shared += 1
        elif not args.upload:
            print(f"  {label}  would upload {name} ({item['path'].stat().st_size} bytes)")
            seen[item["sha256"]] = PENDING
            continue
        else:
            print(f"  {label}  uploading {name} ...", flush=True)
            try:
                asset_id = upload_one(key, cfg, name, item["path"].name, item["path"].read_bytes())
            except RuntimeError as err:
                print(f"  FAILED {item['slot']} {item['bucket']}: {err}")
                save_manifest(manifest)
                return 1
            print(f"  {label}  -> asset {asset_id}")
            time.sleep(0.5)
        seen[item["sha256"]] = asset_id
        if args.upload:
            entry = find_entry(manifest, item["slot"], item["bucket"])
            if not entry:
                entry = {"slot": item["slot"], "bucket": item["bucket"]}
                manifest["entries"].append(entry)
            entry.update({"assetId": asset_id, "sha256": item["sha256"]})
            if args.upload:
                save_manifest(manifest)
            done_count += 1
    if args.upload:
        save_manifest(manifest)
    print(f"done: {done_count} recorded ({shared} shared), {skipped} skipped")
    return 0


if __name__ == "__main__":
    sys.exit(main())
