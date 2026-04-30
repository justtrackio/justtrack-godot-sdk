#!/usr/bin/env bash
# Sync the canonical addon into the example project's addons/ folder so the
# example always runs against the latest GDScript + built native binaries.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/addons/justtrack_sdk/"
DST="$ROOT/example/addons/justtrack_sdk/"
mkdir -p "$DST"
rsync -a --delete "$SRC" "$DST"
echo "Synced $SRC -> $DST"
