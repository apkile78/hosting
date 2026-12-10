#!/usr/bin/env python3
"""Assemble a self-contained offline Windows ZIP from the checked-out game build."""
from __future__ import annotations
import hashlib
import re
import shutil
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / "dist"
STAGE = DIST / "CDDA-Offline"
VENDOR = STAGE / "vendor"
FONT_CSS_URL = "https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.2.1/css/all.min.css"
LIBRARIES = {
    "screenfull.min.js": "https://cdnjs.cloudflare.com/ajax/libs/screenfull.js/5.2.0/screenfull.min.js",
    "jszip.min.js": "https://cdnjs.cloudflare.com/ajax/libs/jszip/3.10.1/jszip.min.js",
    "FileSaver.min.js": "https://cdnjs.cloudflare.com/ajax/libs/FileSaver.js/2.0.0/FileSaver.min.js",
}
FILES = [
    "index.html", "cataclysm-tiles.js", "cataclysm-tiles.wasm",
    "cataclysm-tiles.data", "cataclysm-tiles.data.js", "error-overlay.js",
    "sw.js", "manifest.webmanifest", "Terminus.ttf", "favicon.ico",
    "icon.png", "icon-192.png", "BUILD_INFO.json",
]

def download(url: str, destination: Path) -> bytes:
    destination.parent.mkdir(parents=True, exist_ok=True)
    request = urllib.request.Request(url, headers={"User-Agent": "CDDA-Offline-Packager/1.0"})
    with urllib.request.urlopen(request, timeout=60) as response:
        data = response.read()
    destination.write_bytes(data)
    return data

def main() -> None:
    if DIST.exists():
        shutil.rmtree(DIST)
    STAGE.mkdir(parents=True)
    for name in FILES:
        source = ROOT / name
        if not source.is_file():
            raise SystemExit(f"Required game file is missing: {name}")
        shutil.copy2(source, STAGE / name)

    for name, url in LIBRARIES.items():
        download(url, VENDOR / name)

    css_path = VENDOR / "fontawesome" / "css" / "all.min.css"
    css = download(FONT_CSS_URL, css_path).decode("utf-8")
    font_urls = sorted(set(re.findall(r"url\((?:['\"])?(\.\./webfonts/[^)'\"]+)", css)))
    for raw_url in font_urls:
        filename = raw_url.split("/")[-1].split("?")[0]
        remote = "https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.2.1/webfonts/" + filename
        download(remote, VENDOR / "fontawesome" / "webfonts" / filename)
    css = re.sub(r"url\((['\"]?)\.\./webfonts/([^)'\"]+)(['\"]?)\)", r"url(../webfonts/\2)", css)
    css_path.write_text(css, encoding="utf-8")

    html_path = STAGE / "index.html"
    html = html_path.read_text(encoding="utf-8")
    replacements = {
        "https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.2.1/css/all.min.css": "vendor/fontawesome/css/all.min.css",
        "https://cdnjs.cloudflare.com/ajax/libs/screenfull.js/5.2.0/screenfull.min.js": "vendor/screenfull.min.js",
        "https://cdnjs.cloudflare.com/ajax/libs/jszip/3.10.1/jszip.min.js": "vendor/jszip.min.js",
        "https://cdnjs.cloudflare.com/ajax/libs/FileSaver.js/2.0.0/FileSaver.min.js": "vendor/FileSaver.min.js",
    }
    for remote, local in replacements.items():
        if remote not in html:
            raise SystemExit(f"Expected CDN reference not found in index.html: {remote}")
        html = html.replace(remote, local)
    html_path.write_text(html, encoding="utf-8")

    sw_path = STAGE / "sw.js"
    sw = sw_path.read_text(encoding="utf-8")
    cache_id = hashlib.sha256((STAGE / "BUILD_INFO.json").read_bytes()).hexdigest()[:12]
    sw = re.sub(r'const CACHE_NAME = "[^"]+";', f'const CACHE_NAME = "cdda-offline-{cache_id}";', sw)
    precache = [
        '"./Terminus.ttf"',
        '"./vendor/screenfull.min.js"',
        '"./vendor/jszip.min.js"',
        '"./vendor/FileSaver.min.js"',
        '"./vendor/fontawesome/css/all.min.css"',
    ]
    precache += [f'"./vendor/fontawesome/webfonts/{p.name}"' for p in sorted((VENDOR / "fontawesome" / "webfonts").glob("*"))]
    marker = '  "./icon-192.png"'
    if marker not in sw:
        raise SystemExit("Could not find service-worker precache insertion point.")
    sw = sw.replace(marker, marker + ",\n  " + ",\n  ".join(precache))
    sw_path.write_text(sw, encoding="utf-8")

    shutil.copy2(ROOT / "offline" / "Start Game.vbs", STAGE / "Start Game.vbs")
    shutil.copy2(ROOT / "offline" / "Stop Game.vbs", STAGE / "Stop Game.vbs")
    shutil.copy2(ROOT / "offline" / "server.ps1", STAGE / "server.ps1")
    shutil.copy2(ROOT / "offline" / "stop.ps1", STAGE / "stop.ps1")
    shutil.copy2(ROOT / "offline" / "README.md", STAGE / "READ ME - Offline.txt")

    archive = DIST / "CDDA-Offline-Windows.zip"
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as zf:
        for path in sorted(STAGE.rglob("*")):
            if path.is_file():
                zf.write(path, path.relative_to(STAGE.parent))
    print(f"Created {archive} ({archive.stat().st_size:,} bytes)")

if __name__ == "__main__":
    main()
