#!/usr/bin/env bash
# Build the justtrack Godot iOS plugin.
#
# Pipeline:
#   1. Ensure Godot source headers are present (shallow clone if missing).
#   2. Bootstrap a CocoaPods install so JustTrackSDK.xcframework is on disk
#      (required so swiftc can resolve `import JustTrackSDK` while emitting
#      the ObjC umbrella header).
#   3. Run scons for each (target, arch, simulator) combo (6 builds total:
#      release+debug x arm64-device/arm64-sim/x86_64-sim).
#   4. xcodebuild -create-xcframework twice: one per target.
#   5. Copy .gdip + both .xcframeworks into the addon directory.
#   6. Sync the example project's addon mirror.
#
# Requirements: xcode command line tools, cocoapods, scons, git.
set -euo pipefail

# CocoaPods requires UTF-8.
export LANG="${LANG:-en_US.UTF-8}"
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
IOS_DIR="$REPO_ROOT/ios"
BUILD_DIR="$IOS_DIR/.build"
GODOT_DIR="$BUILD_DIR/godot"
PODS_DIR="$BUILD_DIR/pods"

GODOT_REF="${GODOT_REF:-4.5-stable}"

cd "$IOS_DIR"

# ---- 1. Godot source ------------------------------------------------------
if [ ! -d "$GODOT_DIR/core" ]; then
    echo "==> Cloning Godot $GODOT_REF headers"
    mkdir -p "$BUILD_DIR"
    git clone --depth 1 --branch "$GODOT_REF" \
        https://github.com/godotengine/godot.git "$GODOT_DIR"
fi

# Generated headers (core/version_generated.gen.h etc.) are required. If they
# are missing we kick off a scons run of Godot itself long enough to produce
# them, then kill it before it links the engine.
if [ ! -f "$GODOT_DIR/core/version_generated.gen.h" ]; then
    echo "==> Generating Godot headers (this takes a few minutes)"
    (
        cd "$GODOT_DIR"
        scons platform=ios target=template_release arch=arm64 -j1 >/dev/null &
        SCONS_PID=$!
        # Poll for the header; once it's there we're safe to stop.
        while [ ! -f "core/version_generated.gen.h" ]; do
            if ! kill -0 "$SCONS_PID" 2>/dev/null; then
                echo "ERROR: Godot header generation failed"; exit 1
            fi
            sleep 2
        done
        # Let a little more compilation happen so .gen.inc files settle, then kill.
        sleep 30
        kill "$SCONS_PID" 2>/dev/null || true
        wait "$SCONS_PID" 2>/dev/null || true
    )
fi

# ---- 2. CocoaPods bootstrap (for JustTrackSDK.xcframework on disk) --------
if [ ! -d "$PODS_DIR/Pods/JustTrackSDK" ]; then
    echo "==> Bootstrapping CocoaPods install"
    mkdir -p "$PODS_DIR"
    cat > "$PODS_DIR/Podfile" <<'PODFILE'
platform :ios, '13.0'
use_frameworks!
install! 'cocoapods', :integrate_targets => false
target 'jt_bootstrap' do
  pod 'JustTrackSDK', '7.1.0'
end
PODFILE
    ( cd "$PODS_DIR" && pod install --no-repo-update )
fi

XCF="$PODS_DIR/Pods/JustTrackSDK/JustTrackSDK.xcframework"
if [ ! -d "$XCF" ]; then
    echo "ERROR: JustTrackSDK.xcframework not found at $XCF"
    exit 1
fi

DEVICE_SLICE="$(ls -d "$XCF"/ios-arm64 2>/dev/null || true)"
SIM_SLICE="$(ls -d "$XCF"/ios-*-simulator 2>/dev/null | head -1 || true)"
if [ -z "$DEVICE_SLICE" ] || [ -z "$SIM_SLICE" ]; then
    echo "ERROR: could not locate JustTrackSDK slices under $XCF"
    exit 1
fi

# ---- 3. Build all slices via scons ---------------------------------------
build_slice() {
    local target="$1" arch="$2" simulator="$3" slice_dir="$4"
    echo "==> scons target=$target arch=$arch simulator=$simulator"
    SWIFT_SDK_SEARCH="$slice_dir" \
        scons platform=ios target="$target" arch="$arch" simulator="$simulator" \
              godot_headers="$GODOT_DIR" -j4
}

# Build one xcframework (debug or release) by compiling the 3 slices for that
# target, lipo-ing simulator arm64+x86_64 into a fat lib, and xcodebuild-creating
# the xcframework at the requested output path.
build_xcframework() {
    local target="$1" xcf_out="$2"
    local suffix="${target#template_}"
    build_slice "$target" arm64  no  "$DEVICE_SLICE"
    build_slice "$target" arm64  yes "$SIM_SLICE"
    build_slice "$target" x86_64 yes "$SIM_SLICE"

    local dev_lib="bin/libjusttrack_godot_arm64_ios_${suffix}.a"
    local sim_arm="bin/libjusttrack_godot_arm64_simulator_${suffix}.a"
    local sim_x86="bin/libjusttrack_godot_x86_64_simulator_${suffix}.a"
    for lib in "$dev_lib" "$sim_arm" "$sim_x86"; do
        [ -f "$lib" ] || { echo "ERROR: missing $lib"; exit 1; }
    done

    local sim_fat="bin/libjusttrack_godot_simulator_${suffix}.a"
    lipo -create "$sim_arm" "$sim_x86" -output "$sim_fat"

    rm -rf "$xcf_out"
    xcodebuild -create-xcframework \
        -library "$dev_lib" \
        -library "$sim_fat" \
        -output "$xcf_out"
}

RELEASE_XCF="$IOS_DIR/bin/JustTrackGodot.release.xcframework"
DEBUG_XCF="$IOS_DIR/bin/JustTrackGodot.debug.xcframework"

build_xcframework template_release "$RELEASE_XCF"
build_xcframework template_debug   "$DEBUG_XCF"

# ---- 5. Stage into addon --------------------------------------------------
ADDON_DIR="$REPO_ROOT/addons/justtrack_sdk/ios"
rm -rf "$ADDON_DIR"
mkdir -p "$ADDON_DIR"
cp "$IOS_DIR/justtrack_godot.gdip" "$ADDON_DIR/"
cp -R "$RELEASE_XCF" "$ADDON_DIR/"
cp -R "$DEBUG_XCF"   "$ADDON_DIR/"
# Bundle JustTrackSDK.xcframework so apps don't need CocoaPods. Godot will
# embed + sign it into the final .ipa per the `embedded=` entry in .gdip.
cp -R "$XCF" "$ADDON_DIR/"

echo "==> iOS plugin staged in $ADDON_DIR"

# NOTE: We intentionally do NOT stage into example/ios/plugins/ here.
# Consumer apps (including our example) rely on JustTrackIOSExportPlugin in
# plugin.gd to copy the bundle from res://addons/justtrack_sdk/ios/ to
# res://ios/plugins/ at export time. Staging here would duplicate files in
# the repo and hide that the export plugin is actually doing its job.

# ---- 6. Sync example -----------------------------------------------------
"$SCRIPT_DIR/sync-example.sh"
