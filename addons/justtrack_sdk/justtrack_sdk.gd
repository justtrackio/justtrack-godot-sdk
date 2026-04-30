## justtrack Godot SDK - public GDScript facade.
##
## Exposed as an autoload named `JustTrackSdk` after enabling the plugin in
## `Project Settings -> Plugins`. Call from anywhere:
##
##     JustTrackSdk.initialize("YOUR_API_TOKEN", false, true, "user-123")
##     JustTrackSdk.attribution_received.connect(func(a): print(a))
##     JustTrackSdk.get_attribution()
##
## On unsupported platforms (desktop editor, web builds) every method is a
## no-op so scripts remain runnable for development.
extends Node

signal initialized
signal initialize_failed(code: String, message: String)

signal attribution_received(attribution: Dictionary)
signal attribution_failed(code: String, message: String)

signal advertiser_id_received(info: Dictionary)
signal advertiser_id_failed(code: String, message: String)

signal install_instance_id_received(id: String)
signal install_instance_id_failed(code: String, message: String)

signal anonymize_completed
signal anonymize_failed(code: String, message: String)

signal track_completed(request_id: int)
signal track_failed(request_id: int, code: String, message: String)

signal ad_impression_completed(request_id: int)
signal ad_impression_failed(request_id: int, code: String, message: String)

signal tracking_authorization_result(granted: bool)

const _SINGLETON_NAME := "JustTrackSdk"
const _LOG_PREFIX := "[JustTrackSdk] "

var _native: Object = null

func _ready() -> void:
    if Engine.has_singleton(_SINGLETON_NAME):
        _native = Engine.get_singleton(_SINGLETON_NAME)
        _connect_native_signals()
    else:
        push_warning(_LOG_PREFIX + "native plugin not available on this platform (%s)"
            % OS.get_name())

# ---------------------------------------------------------------- public API --

func initialize(api_token: String,
                manual_start: bool = false,
                is_logging_enabled: bool = false,
                user_id: String = "",
                server_url = null,
                package_name = null) -> void:
    if _native == null:
        emit_signal("initialize_failed", "UNSUPPORTED_PLATFORM",
            "justtrack SDK is only available on Android and iOS")
        return
    _native.initialize(
        api_token,
        manual_start,
        is_logging_enabled,
        user_id,
        server_url if server_url != null else "",
        package_name if package_name != null else "",
    )

func start() -> void:
    if _native: _native.start()

func stop() -> void:
    if _native: _native.stop()

func is_running() -> bool:
    return _native.is_running() if _native else false

func anonymize() -> void:
    if _native == null:
        emit_signal("anonymize_failed", "UNSUPPORTED_PLATFORM", "no native plugin")
        return
    _native.anonymize()

func track(event) -> int:
    assert(event != null, "track() requires an AppEvent")
    return track_event(event.event_name, event.dimensions)

func track_event(name: String, dimensions: Dictionary = {}) -> int:
    if _native == null:
        emit_signal("track_failed", 0, "UNSUPPORTED_PLATFORM", "no native plugin")
        return 0
    return int(_native.track(name, dimensions))

func forward_ad_impression(impression) -> int:
    if _native == null:
        emit_signal("ad_impression_failed", 0, "UNSUPPORTED_PLATFORM", "no native plugin")
        return 0
    return int(_native.forward_ad_impression(impression.to_dictionary()))

func get_attribution() -> void:
    if _native == null:
        emit_signal("attribution_failed", "UNSUPPORTED_PLATFORM", "no native plugin")
        return
    _native.get_attribution()

func get_advertiser_id_info() -> void:
    if _native == null:
        emit_signal("advertiser_id_failed", "UNSUPPORTED_PLATFORM", "no native plugin")
        return
    _native.get_advertiser_id_info()

func get_install_instance_id() -> void:
    if _native == null:
        emit_signal("install_instance_id_failed", "UNSUPPORTED_PLATFORM", "no native plugin")
        return
    _native.get_install_instance_id()

## On iOS displays the ATT prompt. On Android fires `tracking_authorization_result(true)`
## immediately.
func request_tracking_authorization() -> void:
    if _native == null:
        emit_signal("tracking_authorization_result", false)
        return
    _native.request_tracking_authorization()

# ---------------------------------------------------------------- internals --

func _connect_native_signals() -> void:
    _try_connect("initialized", _on_initialized)
    _try_connect("initialize_failed", _on_initialize_failed)
    _try_connect("attribution_received", _on_attribution_received)
    _try_connect("attribution_failed", _on_attribution_failed)
    _try_connect("advertiser_id_received", _on_advertiser_id_received)
    _try_connect("advertiser_id_failed", _on_advertiser_id_failed)
    _try_connect("install_instance_id_received", _on_install_instance_id_received)
    _try_connect("install_instance_id_failed", _on_install_instance_id_failed)
    _try_connect("anonymize_completed", _on_anonymize_completed)
    _try_connect("anonymize_failed", _on_anonymize_failed)
    _try_connect("track_completed", _on_track_completed)
    _try_connect("track_failed", _on_track_failed)
    _try_connect("ad_impression_completed", _on_ad_impression_completed)
    _try_connect("ad_impression_failed", _on_ad_impression_failed)
    _try_connect("tracking_authorization_result", _on_tracking_authorization_result)

func _try_connect(sig: String, callable: Callable) -> void:
    if _native != null and _native.has_signal(sig):
        _native.connect(sig, callable)

func _on_initialized() -> void: emit_signal("initialized")
func _on_initialize_failed(code, message) -> void:
    emit_signal("initialize_failed", str(code), str(message))
func _on_attribution_received(attribution) -> void:
    emit_signal("attribution_received", attribution)
func _on_attribution_failed(code, message) -> void:
    emit_signal("attribution_failed", str(code), str(message))
func _on_advertiser_id_received(info) -> void:
    emit_signal("advertiser_id_received", info)
func _on_advertiser_id_failed(code, message) -> void:
    emit_signal("advertiser_id_failed", str(code), str(message))
func _on_install_instance_id_received(id) -> void:
    emit_signal("install_instance_id_received", str(id))
func _on_install_instance_id_failed(code, message) -> void:
    emit_signal("install_instance_id_failed", str(code), str(message))
func _on_anonymize_completed() -> void: emit_signal("anonymize_completed")
func _on_anonymize_failed(code, message) -> void:
    emit_signal("anonymize_failed", str(code), str(message))
func _on_track_completed(request_id) -> void:
    emit_signal("track_completed", int(request_id))
func _on_track_failed(request_id, code, message) -> void:
    emit_signal("track_failed", int(request_id), str(code), str(message))
func _on_ad_impression_completed(request_id) -> void:
    emit_signal("ad_impression_completed", int(request_id))
func _on_ad_impression_failed(request_id, code, message) -> void:
    emit_signal("ad_impression_failed", int(request_id), str(code), str(message))
func _on_tracking_authorization_result(granted) -> void:
    emit_signal("tracking_authorization_result", bool(granted))

# ------------------------------------------------------------------ models --

class AppEvent:
    extends RefCounted
    var event_name: String
    var dimensions: Dictionary = {}

    func _init(name: String = "", dims: Dictionary = {}) -> void:
        event_name = name
        dimensions = dims.duplicate()

    func add_dimension(key: String, value) -> AppEvent:
        dimensions[key] = str(value)
        return self

class JtLogin:
    extends AppEvent
    const ACTION_SUCCESS := "success"
    const ACTION_FAIL := "fail"

    func _init(jt_action: String, jt_method: String = "") -> void:
        super("jt_login")
        add_dimension("jt_action", jt_action)
        if jt_method != "":
            add_dimension("jt_method", jt_method)

class JtProgression:
    extends AppEvent
    const ACTION_START := "start"
    const ACTION_COMPLETE := "complete"
    const ACTION_FAIL := "fail"

    func _init(jt_action: String,
               jt_progression_1: String = "",
               jt_progression_2: String = "",
               jt_progression_3: String = "") -> void:
        super("jt_progression")
        add_dimension("jt_action", jt_action)
        if jt_progression_1 != "": add_dimension("jt_progression_1", jt_progression_1)
        if jt_progression_2 != "": add_dimension("jt_progression_2", jt_progression_2)
        if jt_progression_3 != "": add_dimension("jt_progression_3", jt_progression_3)

class JtPurchase:
    extends AppEvent

    func _init(jt_action: String, jt_product_id: String,
               jt_token: String = "", jt_product_type: String = "") -> void:
        super("jt_purchase")
        add_dimension("jt_action", jt_action)
        add_dimension("jt_product_id", jt_product_id)
        if jt_token != "": add_dimension("jt_token", jt_token)
        if jt_product_type != "": add_dimension("jt_product_type", jt_product_type)

class JtResource:
    extends AppEvent

    func _init(jt_action: String, jt_item_type: String = "",
               jt_item_name: String = "", jt_item_id: String = "") -> void:
        super("jt_resource")
        add_dimension("jt_action", jt_action)
        if jt_item_type != "": add_dimension("jt_item_type", jt_item_type)
        if jt_item_name != "": add_dimension("jt_item_name", jt_item_name)
        if jt_item_id != "": add_dimension("jt_item_id", jt_item_id)

class JtAd:
    extends AppEvent

    func _init(jt_action: String,
               jt_ad_bundle_id: String = "",
               jt_ad_instance_name: String = "",
               jt_ad_network: String = "",
               jt_ad_placement: String = "",
               jt_ad_sdk: String = "",
               jt_ad_segment: String = "",
               jt_ad_unit: String = "",
               jt_ad_test_group: String = "") -> void:
        super("jt_ad")
        add_dimension("jt_action", jt_action)
        if jt_ad_bundle_id != "": add_dimension("jt_ad_bundle_id", jt_ad_bundle_id)
        if jt_ad_instance_name != "": add_dimension("jt_ad_instance_name", jt_ad_instance_name)
        if jt_ad_network != "": add_dimension("jt_ad_network", jt_ad_network)
        if jt_ad_placement != "": add_dimension("jt_ad_placement", jt_ad_placement)
        if jt_ad_sdk != "": add_dimension("jt_ad_sdk", jt_ad_sdk)
        if jt_ad_segment != "": add_dimension("jt_ad_segment", jt_ad_segment)
        if jt_ad_unit != "": add_dimension("jt_ad_unit", jt_ad_unit)
        if jt_ad_test_group != "": add_dimension("jt_ad_test_group", jt_ad_test_group)

class AdImpression:
    extends RefCounted

    const AD_UNIT_BANNER := "banner"
    const AD_UNIT_INTERSTITIAL := "interstitial"
    const AD_UNIT_REWARDED := "rewarded"
    const AD_UNIT_REWARDED_INTERSTITIAL := "rewarded_interstitial"
    const AD_UNIT_NATIVE := "native"
    const AD_UNIT_APP_OPEN := "app_open"

    var ad_unit: String = AD_UNIT_BANNER
    var sdk_name: String = ""
    var network: String = ""
    var placement: String = ""
    var test_group: String = ""
    var segment_name: String = ""
    var instance_name: String = ""
    var bundle_id: String = ""
    ## `{ "value": <float>, "currency": <ISO 4217 uppercase> }` or empty.
    var revenue: Dictionary = {}

    func to_dictionary() -> Dictionary:
        var dict := {
            "adUnit": ad_unit,
            "sdkName": sdk_name,
        }
        if network != "": dict["network"] = network
        if placement != "": dict["placement"] = placement
        if test_group != "": dict["testGroup"] = test_group
        if segment_name != "": dict["segmentName"] = segment_name
        if instance_name != "": dict["instanceName"] = instance_name
        if bundle_id != "": dict["bundleId"] = bundle_id
        if not revenue.is_empty(): dict["revenue"] = revenue
        return dict

class Dimension:
    const JT_ACTION := "jt_action"
    const JT_CATEGORY := "jt_category"
    const JT_CONTEXT := "jt_context"
    const JT_DETAIL := "jt_detail"
    const JT_ITEM_ID := "jt_item_id"
    const JT_ITEM_NAME := "jt_item_name"
    const JT_ITEM_TYPE := "jt_item_type"
    const JT_LOCATION := "jt_location"
    const JT_METHOD := "jt_method"
    const JT_PRODUCT_ID := "jt_product_id"
    const JT_PRODUCT_TYPE := "jt_product_type"
    const JT_PROGRESSION_1 := "jt_progression_1"
    const JT_PROGRESSION_2 := "jt_progression_2"
    const JT_PROGRESSION_3 := "jt_progression_3"
    const JT_STATE := "jt_state"
    const JT_TOKEN := "jt_token"
    const JT_TRIGGER := "jt_trigger"
    const JT_URL := "jt_url"
