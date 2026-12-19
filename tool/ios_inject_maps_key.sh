#!/bin/sh
# Last iOS build phase. Writes the Maps key into the built Info.plist only.
# The value is not printed. A missing key leaves the plist empty.
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
exec python3 "$root/tool/ios_inject_maps_key.py"
