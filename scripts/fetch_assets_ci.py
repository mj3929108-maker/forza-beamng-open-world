#!/usr/bin/env python3
"""Streams large .glb/.gltf assets listed in assets_manifest.json directly inside GitHub Actions CI."""
import json
import os
import shutil
import urllib.request
from pathlib import Path

MANIFEST_CANDIDATES = [Path("assets_manifest.json"), Path("assets/ASSET_MANIFEST.json")]
TOKEN = os.environ.get("SKETCHFAB_API_TOKEN", "").strip()
ROOT = Path(".").resolve()

def is_safe_asset_path(res_path: str) -> Path | None:
    if not isinstance(res_path, str) or not res_path.startswith("res://assets/"):
        return None
    rel = res_path.replace("res://", "").replace("\\", "/")
    if ".." in rel or rel.startswith("/"):
        return None
    out = (ROOT / rel).resolve()
    if not str(out).startswith(str(ROOT) + os.sep):
        return None
    return out

def stream_download(url: str, dest: Path, headers: dict | None = None) -> bool:
    if not isinstance(url, str) or not url.startswith("https://"):
        return False
    tmp = dest.with_suffix(dest.suffix + ".part")
    try:
        req = urllib.request.Request(url, headers=headers or {"User-Agent": "OmniGame-Godot4-CI/1.0"})
        with urllib.request.urlopen(req, timeout=180) as resp, open(tmp, "wb") as f:
            shutil.copyfileobj(resp, f, length=1024 * 1024)
        if tmp.stat().st_size < 12:
            tmp.unlink(missing_ok=True)
            return False
        if dest.suffix.lower() == ".glb":
            with open(tmp, "rb") as f:
                if f.read(4) != b"glTF":
                    tmp.unlink(missing_ok=True)
                    return False
        tmp.replace(dest)
        return True
    except Exception as exc:
        print(f"Download error for {dest}: {exc}")
        tmp.unlink(missing_ok=True)
        return False

def main() -> None:
    manifest = next((p for p in MANIFEST_CANDIDATES if p.exists()), None)
    if not manifest:
        print("assets_manifest.json not found; skipping remote GLB download.")
        return

    data = json.loads(manifest.read_text(encoding="utf-8", errors="ignore"))
    assets = data.get("assets", [])
    print(f"Reading {len(assets)} assets from {manifest}...")
    sf_headers = {"Authorization": f"Token {TOKEN}", "User-Agent": "OmniGame-Godot4-CI/1.0"} if TOKEN else {}

    downloaded = 0
    for item in assets:
        dest = is_safe_asset_path(item.get("targetResPath", ""))
        if not dest:
            continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        if dest.exists() and dest.stat().st_size > 1024:
            continue

        # 1. Prefer direct HTTPS downloadUrl (zero token needed, fast CI streaming)
        direct_url = item.get("downloadUrl") or item.get("url") or ""
        if isinstance(direct_url, str) and direct_url.startswith("https://"):
            if stream_download(direct_url, dest):
                downloaded += 1
                print(f"[OK direct] {dest.name} ({dest.stat().st_size} bytes)")
                continue

        # 2. Fallback to Sketchfab API v3 using UID + fallbackUids when secret token is available
        if item.get("source") == "sketchfab" and TOKEN:
            candidates = [item.get("uid")] + list(item.get("fallbackUids") or [])
            for uid in [u for u in candidates if isinstance(u, str) and len(u) >= 16][:3]:
                meta_url = f"https://api.sketchfab.com/v3/models/{uid}/download"
                try:
                    req = urllib.request.Request(meta_url, headers=sf_headers)
                    with urllib.request.urlopen(req, timeout=30) as resp:
                        payload = json.loads(resp.read().decode("utf-8"))
                    glb_url = (payload.get("glb") or {}).get("url")
                    if glb_url and stream_download(glb_url, dest):
                        downloaded += 1
                        print(f"[OK sketchfab] {dest.name} ({dest.stat().st_size} bytes)")
                        break
                except Exception as exc:
                    print(f"[SKIP] {uid}: {exc}")

    print(f"Asset streaming complete: {downloaded} GLB files downloaded directly in CI.")

if __name__ == "__main__":
    main()
