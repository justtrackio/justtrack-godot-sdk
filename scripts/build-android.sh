#!/usr/bin/env bash
# Builds the Android plugin AAR and copies it into addons/justtrack_sdk/android/.
# Requires a local gradle installation (or use ./gradlew once it's generated).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR/../android"

if [ ! -x ./gradlew ]; then
    # Fall back to system-installed gradle; the user can run
    # `gradle wrapper --gradle-version 8.7` once locally to generate a wrapper.
    GRADLE="${GRADLE:-gradle}"
else
    GRADLE="./gradlew"
fi

$GRADLE --no-daemon clean :assembleRelease :copyAarToAddon
echo "Android AAR built and copied to addons/justtrack_sdk/android/"

# Refresh the example project's addon mirror so it picks up the new AAR.
"$SCRIPT_DIR/sync-example.sh"
