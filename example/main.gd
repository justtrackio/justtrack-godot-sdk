extends Control

# API tokens are loaded at runtime from `res://example_config.json`. Copy
# `example_config.json.template` to `example_config.json` and fill in your
# tokens. The real config file is gitignored.
const _CONFIG_PATH := "res://example_config.json"

var _android_api_token: String = ""
var _ios_api_token: String = ""
var serverUrl = null
var bundleId = null

@onready var log_label: RichTextLabel = $VBox/Log

func _ready() -> void:
    _load_config()
    _connect_signals()

func _load_config() -> void:
    if not FileAccess.file_exists(_CONFIG_PATH):
        push_warning("%s not found. Copy example_config.json.template and fill in tokens." % _CONFIG_PATH)
        return
    var file := FileAccess.open(_CONFIG_PATH, FileAccess.READ)
    if file == null:
        push_warning("Failed to open %s" % _CONFIG_PATH)
        return
    var parsed = JSON.parse_string(file.get_as_text())
    if typeof(parsed) != TYPE_DICTIONARY:
        push_warning("%s is not a valid JSON object" % _CONFIG_PATH)
        return
    _android_api_token = parsed.get("android_api_token", "")
    _ios_api_token = parsed.get("ios_api_token", "")
    if _android_api_token.is_empty() or _ios_api_token.is_empty():
        push_warning("API tokens missing in %s" % _CONFIG_PATH)

func _connect_signals() -> void:
    JustTrackSdk.initialized.connect(func(): _log("[color=green]SDK initialized[/color]"))
    JustTrackSdk.initialize_failed.connect(
        func(c, m): _log("[color=red]init failed: %s - %s[/color]" % [c, m]))
    JustTrackSdk.attribution_received.connect(
        func(a): _log("attribution: %s" % JSON.stringify(a)))
    JustTrackSdk.attribution_failed.connect(
        func(c, m): _log("[color=red]attribution failed: %s - %s[/color]" % [c, m]))
    JustTrackSdk.advertiser_id_received.connect(
        func(info): _log("advertiser id: %s" % JSON.stringify(info)))
    JustTrackSdk.advertiser_id_failed.connect(
        func(c, m): _log("[color=red]advertiser id failed: %s - %s[/color]" % [c, m]))
    JustTrackSdk.install_instance_id_received.connect(
        func(id): _log("install instance id: %s" % id))
    JustTrackSdk.install_instance_id_failed.connect(
        func(c, m): _log("[color=red]install id failed: %s - %s[/color]" % [c, m]))
    JustTrackSdk.anonymize_completed.connect(func(): _log("anonymize completed"))
    JustTrackSdk.anonymize_failed.connect(
        func(c, m): _log("[color=red]anonymize failed: %s - %s[/color]" % [c, m]))
    JustTrackSdk.track_completed.connect(func(id): _log("track #%d ok" % id))
    JustTrackSdk.track_failed.connect(
        func(id, c, m): _log("[color=red]track #%d failed: %s - %s[/color]" % [id, c, m]))
    JustTrackSdk.ad_impression_completed.connect(
        func(id): _log("ad impression #%d ok" % id))
    JustTrackSdk.ad_impression_failed.connect(
        func(id, c, m): _log("[color=red]ad impression #%d failed: %s - %s[/color]"
            % [id, c, m]))
    JustTrackSdk.tracking_authorization_result.connect(
        func(granted): _log("ATT granted: %s" % str(granted)))

# Button handlers -----------------------------------------------------------

func _on_request_att_pressed() -> void:
    JustTrackSdk.request_tracking_authorization()

func _on_initialize_pressed() -> void:
    var token := _ios_api_token if OS.get_name() == "iOS" else _android_api_token
    if token.is_empty():
        _log("[color=red]No API token configured. See example_config.json.template[/color]")
        return
    JustTrackSdk.initialize(token, false, true, "example-user", serverUrl, bundleId)

func _on_start_pressed() -> void:
    JustTrackSdk.start()
    _log("start() called")

func _on_stop_pressed() -> void:
    JustTrackSdk.stop()
    _log("stop() called")

func _on_is_running_pressed() -> void:
    _log("is_running: %s" % str(JustTrackSdk.is_running()))

func _on_track_event_pressed() -> void:
    var event := JustTrackSdk.JtProgression.new("start", "world_1", "level_3")
    JustTrackSdk.track(event)

func _on_get_attribution_pressed() -> void:
    JustTrackSdk.get_attribution()

func _on_get_advertiser_id_pressed() -> void:
    JustTrackSdk.get_advertiser_id_info()

func _on_get_install_id_pressed() -> void:
    JustTrackSdk.get_install_instance_id()

func _on_anonymize_pressed() -> void:
    JustTrackSdk.anonymize()

func _on_forward_ad_impression_pressed() -> void:
    var impression := JustTrackSdk.AdImpression.new()
    impression.ad_unit = JustTrackSdk.AdImpression.AD_UNIT_BANNER
    impression.sdk_name = "max"
    impression.network = "meta"
    impression.revenue = {"value": 0.015, "currency": "USD"}
    JustTrackSdk.forward_ad_impression(impression)

# Helpers -------------------------------------------------------------------

func _log(msg: String) -> void:
    log_label.append_text(msg + "\n")
    print(msg)
