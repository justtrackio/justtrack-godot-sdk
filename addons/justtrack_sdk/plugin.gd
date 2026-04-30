@tool
extends EditorPlugin

## Godot editor plugin for the justtrack SDK.
##
## Responsibilities:
##   1. Registers the `JustTrackSdk` GDScript autoload so any script can call
##      `JustTrackSdk.initialize(...)` without imports.
##   2. Registers an Android `EditorExportPlugin` that wires the AAR + Maven
##      dep into the exported APK (Godot 4.2+ v2 Android plugin mechanism).
##   3. Registers an iOS `EditorExportPlugin` that stages the native plugin
##      bundle into `res://ios/plugins/` at export time and auto-enables it
##      on the preset. This removes the need for consumers to manually copy
##      files or tick checkboxes: dropping the addon in is enough.

const AUTOLOAD_NAME := "JustTrackSdk"
const AUTOLOAD_PATH := "res://addons/justtrack_sdk/justtrack_sdk.gd"

var _android_export_plugin: EditorExportPlugin = null
var _ios_export_plugin: EditorExportPlugin = null

func _enter_tree() -> void:
    add_autoload_singleton(AUTOLOAD_NAME, AUTOLOAD_PATH)
    _android_export_plugin = JustTrackAndroidExportPlugin.new()
    add_export_plugin(_android_export_plugin)
    _ios_export_plugin = JustTrackIOSExportPlugin.new()
    add_export_plugin(_ios_export_plugin)

func _exit_tree() -> void:
    remove_autoload_singleton(AUTOLOAD_NAME)
    if _android_export_plugin != null:
        remove_export_plugin(_android_export_plugin)
        _android_export_plugin = null
    if _ios_export_plugin != null:
        remove_export_plugin(_ios_export_plugin)
        _ios_export_plugin = null


class JustTrackAndroidExportPlugin extends EditorExportPlugin:
    const PLUGIN_NAME := "JustTrackSdk"
    const AAR_PATH := "res://addons/justtrack_sdk/android/JustTrackSdkGodotPlugin.aar"
    const JUSTTRACK_MAVEN_DEP := "io.justtrack:justtrack-android-sdk:7.1.0"
    const JUSTTRACK_MAVEN_REPO := "https://sdk.justtrack.io/maven"

    func _get_name() -> String:
        return PLUGIN_NAME

    func _supports_platform(platform: EditorExportPlatform) -> bool:
        return platform is EditorExportPlatformAndroid

    func _get_android_libraries(_platform: EditorExportPlatform,
                                _debug: bool) -> PackedStringArray:
        return PackedStringArray([AAR_PATH])

    func _get_android_dependencies(_platform: EditorExportPlatform,
                                   _debug: bool) -> PackedStringArray:
        return PackedStringArray([JUSTTRACK_MAVEN_DEP])

    func _get_android_dependencies_maven_repos(_platform: EditorExportPlatform,
                                               _debug: bool) -> PackedStringArray:
        return PackedStringArray([JUSTTRACK_MAVEN_REPO])


## iOS export plugin.
##
## Godot 4.5's iOS exporter hardcodes plugin discovery to `res://ios/plugins/`
## (see editor/export/editor_export_platform_apple_embedded.h::get_plugins).
## Our native plugin lives under `res://addons/justtrack_sdk/ios/` so consumers
## have a single drop-in addon. To keep the consumer's project tree clean we
## stage the native bundle (`.gdip` + both `.xcframework`s) into
## `res://ios/plugins/` in `_export_begin`, auto-enable the plugin on the
## preset, then remove only our own staged entries in `_export_end`.
##
## We still need the `.gdip` (rather than purely using `add_ios_*` helpers)
## because only the `.gdip` pipeline can toggle `use_swift_runtime=true`, which
## is required for `JustTrackBridge.swift` to link and for Swift stdlib dylibs
## to be embedded in the final .ipa.
class JustTrackIOSExportPlugin extends EditorExportPlugin:
    const PLUGIN_NAME := "JustTrackSdk"
    const SRC_DIR := "res://addons/justtrack_sdk/ios"
    const DST_DIR := "res://ios/plugins"
    const FILES := [
        "justtrack_godot.gdip",
        "JustTrackGodot.release.xcframework",
        "JustTrackGodot.debug.xcframework",
        "JustTrackSDK.xcframework",
    ]

    func _get_name() -> String:
        return PLUGIN_NAME

    func _supports_platform(platform: EditorExportPlatform) -> bool:
        return platform is EditorExportPlatformIOS

    func _export_begin(features: PackedStringArray,
                       _is_debug: bool,
                       _path: String,
                       _flags: int) -> void:
        if not features.has("ios"):
            return
        _stage_plugin_files()
        _enable_plugin_on_preset()

    func _export_end() -> void:
        # Remove everything we staged so the consumer never sees an `ios/plugins/`
        # folder in their project tree after the export finishes (or fails).
        _cleanup_staged_files()

    func _stage_plugin_files() -> void:
        DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DST_DIR))
        for name in FILES:
            var src := "%s/%s" % [SRC_DIR, name]
            var dst := "%s/%s" % [DST_DIR, name]
            if not FileAccess.file_exists(src) and not DirAccess.dir_exists_absolute(src):
                push_error("[JustTrackSdk] Missing source in addon: %s" % src)
                continue
            _copy_recursive(src, dst)

    func _copy_recursive(src: String, dst: String) -> void:
        var abs_src := ProjectSettings.globalize_path(src)
        var abs_dst := ProjectSettings.globalize_path(dst)
        if DirAccess.dir_exists_absolute(abs_src):
            # Directory (e.g. .xcframework). Mirror recursively.
            DirAccess.make_dir_recursive_absolute(abs_dst)
            var dir := DirAccess.open(abs_src)
            if dir == null:
                push_error("[JustTrackSdk] Cannot open %s" % abs_src)
                return
            dir.list_dir_begin()
            var entry := dir.get_next()
            while entry != "":
                if entry != "." and entry != "..":
                    _copy_recursive("%s/%s" % [src, entry], "%s/%s" % [dst, entry])
                entry = dir.get_next()
            dir.list_dir_end()
        else:
            # Plain file. Overwrite if present.
            if FileAccess.file_exists(abs_dst):
                DirAccess.remove_absolute(abs_dst)
            var err := DirAccess.copy_absolute(abs_src, abs_dst)
            if err != OK:
                push_error("[JustTrackSdk] Failed to copy %s -> %s (err %d)" % [abs_src, abs_dst, err])

    func _enable_plugin_on_preset() -> void:
        var preset := get_export_preset()
        if preset == null:
            return
        var key := "plugins/%s" % PLUGIN_NAME
        if bool(preset.get(key)) != true:
            preset.set(key, true)

    func _cleanup_staged_files() -> void:
        for name in FILES:
            var abs_path := ProjectSettings.globalize_path("%s/%s" % [DST_DIR, name])
            if DirAccess.dir_exists_absolute(abs_path):
                _remove_recursive(abs_path)
            elif FileAccess.file_exists(abs_path):
                DirAccess.remove_absolute(abs_path)

    func _remove_recursive(abs_path: String) -> void:
        var dir := DirAccess.open(abs_path)
        if dir == null:
            return
        dir.list_dir_begin()
        var entry := dir.get_next()
        while entry != "":
            if entry != "." and entry != "..":
                var child := "%s/%s" % [abs_path, entry]
                if DirAccess.dir_exists_absolute(child):
                    _remove_recursive(child)
                else:
                    DirAccess.remove_absolute(child)
            entry = dir.get_next()
        dir.list_dir_end()
        DirAccess.remove_absolute(abs_path)
