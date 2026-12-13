#!/usr/bin/env python3
"""Install HOMIZI's service worker and first-load hints into a web build.

Flutter's generated flutter_service_worker.js unregisters itself and has no
fetch handler, so Chrome will not offer to install the PWA. The loader still
registers that file name. This copies web/homizi_sw.js over it.

It also adds preload hints to index.html: main.dart.js, and on Chromium the
CanvasKit wasm for this build's engine revision, so both download while the
splash shows instead of after flutter_bootstrap.js runs.
"""

import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MARK = "<!-- homizi-preload -->"


def preload_block(revision: str | None) -> str:
    lines = [
        MARK,
        '<link rel="preconnect" href="https://www.gstatic.com" crossorigin>',
        '<link rel="preload" href="main.dart.js" as="script">',
    ]
    if revision:
        wasm = (
            "https://www.gstatic.com/flutter-canvaskit/"
            f"{revision}/chromium/canvaskit.wasm"
        )
        lines.append(
            "<script>(function(){if(!(window.Intl&&Intl.v8BreakIterator))return;"
            "var l=document.createElement('link');l.rel='preload';l.as='fetch';"
            f"l.crossOrigin='anonymous';l.href='{wasm}';"
            "document.head.appendChild(l);})();</script>"
        )
    return "\n  ".join(lines)


def add_preloads(web: Path) -> None:
    index = web / "index.html"
    html = index.read_text(encoding="utf-8")
    if MARK in html:
        return
    bootstrap = web / "flutter_bootstrap.js"
    revision = None
    if bootstrap.is_file():
        found = re.search(
            r'"engineRevision":"([0-9a-f]{40})"',
            bootstrap.read_text(encoding="utf-8"),
        )
        revision = found.group(1) if found else None
    html = html.replace("</head>", "  " + preload_block(revision) + "\n</head>", 1)
    index.write_text(html, encoding="utf-8")
    print(f"Added preload hints to {index} (engine {revision or 'unknown'})")


def main() -> None:
    web = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "build" / "web")
    source = ROOT / "web" / "homizi_sw.js"
    target = web / "flutter_service_worker.js"
    if not source.is_file():
        raise SystemExit(f"missing {source}")
    if not web.is_dir():
        raise SystemExit(f"missing web build {web}")
    shutil.copyfile(source, target)
    print(f"Installed {source.name} as {target}")
    add_preloads(web)


if __name__ == "__main__":
    main()
