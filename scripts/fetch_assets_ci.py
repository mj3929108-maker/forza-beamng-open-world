#!/usr/bin/env python3
"""Downloads real high-poly .glb assets listed in assets/ASSET_MANIFEST.json during GitHub Actions APK build."""
import json
import os
import urllib.request
from pathlib import Path

MANIFEST = Path("assets/ASSET_MANIFEST.json")
TOKEN = os.environ.get("SKETCHFAB_API_TOKEN", "").strip()

def main() -> None:
    if not MANIFEST.exists():
        print("ASSET_MANIFEST.json not found; skipping asset download.")
        return
    if not TOKEN:
        print("SKETCHFAB_API_TOKEN secret not set; skipping remote GLB download.")
        return

    data = json.loads(MANIFEST.read_text(encoding="utf-8"))
    assets = data.get("assets", [])
    headers = {"Authorization": f"Token {TOKEN}", "User-Agent": "OmniGame-Godot4-CI/1.0"}

    for item in assets:
        if item.get("source") != "sketchfab" or not item.get("uid"):
            continue
        res_path = item.get("targetResPath", "")
        if not res_path.startswith("res://assets/"):
            continue
        rel_out = Path(res_path.replace("res://", ""))
        rel_out.parent.mkdir(parents=True, exist_ok=True)
        if rel_out.exists() and rel_out.stat().st_size > 1024:
            continue
        uid = item["uid"]
        meta_url = f"https://api.sketchfab.com/v3/models/{uid}/download"
        try:
            req = urllib.request.Request(meta_url, headers=headers)
            with urllib.request.urlopen(req, timeout=20) as resp:
                payload = json.loads(resp.read().decode("utf-8"))
            glb_url = (payload.get("glb") or {}).get("url")
            if not glb_url:
                print(f"No GLB URL for {uid}")
                continue
            urllib.request.urlretrieve(glb_url, str(rel_out))
            print(f"Downloaded {rel_out} ({rel_out.stat().st_size} bytes)")
        except Exception as exc:
            print(f"Failed {uid}: {exc}")

if __name__ == "__main__":
    main()
