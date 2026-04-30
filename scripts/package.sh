#!/usr/bin/env bash
# Package the justtrack Godot SDK addon into a distributable zip.
#
# Usage:
#   ./scripts/package.sh [--output <dir>]
#
# Reads the version from addons/justtrack_sdk/plugin.cfg and produces:
#   justtrack-sdk-godot-<version>.zip
#
# The zip contains a single top-level addons/ folder ready to be dropped
# into a Godot project:
#   addons/justtrack_sdk/
#     plugin.cfg
#     plugin.gd
#     justtrack_sdk.gd
#     android/JustTrackSdkGodotPlugin.aar
#     ios/justtrack_godot.gdip
#     ios/JustTrackGodot.debug.xcframework/
#     ios/JustTrackGodot.release.xcframework/
#     ios/JustTrackSDK.xcframework/
#
# Requires pre-built artifacts (run build-android.sh and build-ios.sh first).
# Does NOT build anything itself.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ADDON_SRC="$REPO_ROOT/addons/justtrack_sdk"

# --- Parse arguments --------------------------------------------------------
OUTPUT_DIR="$REPO_ROOT"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --output)
            OUTPUT_DIR="$2"; shift 2 ;;
        *)
            echo "Unknown argument: $1" >&2; exit 1 ;;
    esac
done

# --- Read version from plugin.cfg -------------------------------------------
PLUGIN_CFG="$ADDON_SRC/plugin.cfg"
VERSION="$(grep '^version=' "$PLUGIN_CFG" | cut -d= -f2 | tr -d '\"[:space:]')"
if [ -z "$VERSION" ]; then
    echo "ERROR: Could not read version from $PLUGIN_CFG" >&2
    exit 1
fi

# --- Assert required build artifacts exist ----------------------------------
check() {
    local path="$1" label="$2"
    if [ ! -e "$path" ]; then
        echo "ERROR: Missing $label" >&2
        echo "       Expected: $path" >&2
        echo "       Run build-android.sh and/or build-ios.sh first." >&2
        exit 1
    fi
}

check "$ADDON_SRC/android/JustTrackSdkGodotPlugin.aar"             "Android AAR"
check "$ADDON_SRC/ios/justtrack_godot.gdip"                        "iOS plugin descriptor (.gdip)"
check "$ADDON_SRC/ios/JustTrackGodot.debug.xcframework"            "iOS debug xcframework"
check "$ADDON_SRC/ios/JustTrackGodot.release.xcframework"          "iOS release xcframework"
check "$ADDON_SRC/ios/JustTrackSDK.xcframework"                    "JustTrackSDK xcframework"

# --- Stage and zip ----------------------------------------------------------
ZIP_NAME="justtrack-sdk-godot-${VERSION}.zip"
ZIP_PATH="$OUTPUT_DIR/$ZIP_NAME"

STAGING_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGING_DIR"' EXIT

STAGING_ADDON="$STAGING_DIR/addons/justtrack_sdk"
mkdir -p "$STAGING_ADDON/android" "$STAGING_ADDON/ios"

# GDScript files (exclude .uid sidecars — Godot regenerates them)
for f in plugin.cfg plugin.gd justtrack_sdk.gd; do
    [ -f "$ADDON_SRC/$f" ] && cp "$ADDON_SRC/$f" "$STAGING_ADDON/$f"
done

# Android
cp "$ADDON_SRC/android/JustTrackSdkGodotPlugin.aar" "$STAGING_ADDON/android/"

# iOS
cp "$ADDON_SRC/ios/justtrack_godot.gdip" "$STAGING_ADDON/ios/"
cp -R "$ADDON_SRC/ios/JustTrackGodot.debug.xcframework"   "$STAGING_ADDON/ios/"
cp -R "$ADDON_SRC/ios/JustTrackGodot.release.xcframework" "$STAGING_ADDON/ios/"
cp -R "$ADDON_SRC/ios/JustTrackSDK.xcframework"           "$STAGING_ADDON/ios/"

# Create zip (paths relative to staging dir so the zip root is addons/)
mkdir -p "$OUTPUT_DIR"
( cd "$STAGING_DIR" && zip -r --quiet "$ZIP_PATH" addons/ )

echo "Packaged: $ZIP_PATH"
