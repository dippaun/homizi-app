#!/usr/bin/env python3
"""Put the build-time Maps key into the built iOS Info.plist.

The source plist stays empty. The key is read from, in order:
HOMIZI_MAPS_IOS_KEY, HOMIZI_MAPS_API_KEY, MAPS_API_KEY, then MAPS_API_KEY
inside ios/Flutter/Generated.xcconfig (Flutter base64 DART_DEFINES).

Never prints the key. A missing key leaves the plist unchanged and exits 0.
"""

import base64
import os
import plistlib
import sys


def key_from_dart_defines(blob: str) -> str:
    for part in blob.split(","):
        piece = part.strip()
        if not piece:
            continue
        try:
            decoded = base64.b64decode(piece).decode("utf-8")
        except (ValueError, UnicodeDecodeError):
            continue
        name, sep, value = decoded.partition("=")
        if sep and name == "MAPS_API_KEY":
            return value.strip()
    return ""


def key_from_xcconfig(path: str) -> str:
    try:
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
    except OSError:
        return ""
    for line in text.splitlines():
        stripped = line.strip()
        if stripped.startswith("DART_DEFINES="):
            return key_from_dart_defines(stripped.split("=", 1)[1])
    return ""


def resolve_maps_key(environ: dict[str, str] | None = None, xcconfig: str = "") -> str:
    env = os.environ if environ is None else environ
    for name in ("HOMIZI_MAPS_IOS_KEY", "HOMIZI_MAPS_API_KEY", "MAPS_API_KEY"):
        value = env.get(name, "").strip()
        if value:
            return value
    path = xcconfig or os.path.join("ios", "Flutter", "Generated.xcconfig")
    return key_from_xcconfig(path)


def write_plist(path: str, key: str) -> None:
    with open(path, "rb") as handle:
        data = plistlib.load(handle)
    data["MAPS_API_KEY"] = key
    data["GMSApiKey"] = key
    with open(path, "wb") as handle:
        plistlib.dump(data, handle)


def main() -> int:
    if len(sys.argv) == 3 and sys.argv[1] == "--write":
        key = resolve_maps_key()
        if not key:
            print("maps-ios: off")
            return 0
        write_plist(sys.argv[2], key)
        print("maps-ios: on")
        return 0
    built = os.environ.get("TARGET_BUILD_DIR", "").strip()
    plist_name = os.environ.get("INFOPLIST_PATH", "").strip()
    if not built or not plist_name:
        print("maps-ios: off")
        return 0
    plist_path = os.path.join(built, plist_name)
    if not os.path.isfile(plist_path):
        print("maps-ios: off")
        return 0
    key = resolve_maps_key()
    if not key:
        print("maps-ios: off")
        return 0
    write_plist(plist_path, key)
    print("maps-ios: on")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
