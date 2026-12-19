#!/usr/bin/env python3
"""Write a dart-define JSON that contains only MAPS_API_KEY.

Reads HOMIZI_MAPS_API_KEY, then MAPS_API_KEY. Never prints the value.
Prints "maps-define: off" and writes nothing when both are empty.
Prints "maps-define: on" when the file is written.
"""

import json
import os
import sys


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: maps_dart_define.py <output.json>", file=sys.stderr)
        return 2
    key = os.environ.get("HOMIZI_MAPS_API_KEY", "").strip()
    if not key:
        key = os.environ.get("MAPS_API_KEY", "").strip()
    if not key:
        print("maps-define: off")
        return 0
    path = sys.argv[1]
    with open(path, "w", encoding="utf-8") as handle:
        json.dump({"MAPS_API_KEY": key}, handle)
    os.chmod(path, 0o600)
    print("maps-define: on")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
