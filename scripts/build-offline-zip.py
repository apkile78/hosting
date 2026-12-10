#!/usr/bin/env python3
"""Assemble a self-contained offline Windows ZIP from the checked-out game build."""
from __future__ import annotations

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
    "index.html", "game.html", "cataclysm-tiles.js", "cataclysm-tiles.wasm",
    "cataclysm-tiles.data", "cataclysm-tiles.data.js", "error-overlay.js",
    "manifest.webmanifest", "Terminus.ttf", "favicon.ico",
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
        destination = STAGE / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, destination)

    for name, url in LIBRARIES.items():
        download(url, VENDOR / name)

    css_path = VENDOR / "fontawesome" / "css" / "all.min.css"
    css = download(FONT_CSS_URL, css_path).decode("utf-8")
    font_urls = sorted(set(re.findall(r"""url\((?:["']?)(\.\./webfonts/[^)"']+)""", css)))
    if not font_urls:
        raise SystemExit("Font Awesome CSS did not expose any local webfont URLs.")
    for raw_url in font_urls:
        filename = raw_url.split("/")[-1].split("?")[0]
        remote = "https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.2.1/webfonts/" + filename
        download(remote, VENDOR / "fontawesome" / "webfonts" / filename)

    game_path = STAGE / "game.html"
    game_html = game_path.read_text(encoding="utf-8")
    replacements = {
        "https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.2.1/css/all.min.css": "vendor/fontawesome/css/all.min.css",
        "https://cdnjs.cloudflare.com/ajax/libs/screenfull.js/5.2.0/screenfull.min.js": "vendor/screenfull.min.js",
        "https://cdnjs.cloudflare.com/ajax/libs/jszip/3.10.1/jszip.min.js": "vendor/jszip.min.js",
        "https://cdnjs.cloudflare.com/ajax/libs/FileSaver.js/2.0.0/FileSaver.min.js": "vendor/FileSaver.min.js",
    }
    for remote, local in replacements.items():
        if remote not in game_html:
            raise SystemExit(f"Expected CDN reference not found in game.html: {remote}")
        game_html = game_html.replace(remote, local)
    if "cdnjs.cloudflare.com" in game_html:
        raise SystemExit("An external CDN reference remains in packaged game.html.")

    # The offline edition is served by the bundled loopback launcher. Avoid
    # registering the hosted PWA worker or caching the huge game payload twice.
    game_html, removed = re.subn(
        r'<script>if\s*\("serviceWorker"\s+in\s+navigator\).*?</script>',
        "",
        game_html,
        count=1,
        flags=re.S,
    )
    if removed != 1:
        raise SystemExit("Could not safely remove the hosted service-worker bootstrap.")
    game_path.write_text(game_html, encoding="utf-8")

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
