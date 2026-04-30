// JustTrackGodotPlugin.mm
//
// Implementation of the `JustTrackSdkGodot` Godot `Object` singleton. The
// class itself is declared in `JustTrackGodotPlugin.h`. Registration with the
// engine happens in `justtrack_plugin_module.cpp` via the
// `register_justtrack_types()` entry point named by `justtrack_godot.gdip`.
//
// This file is ObjC++ because it bridges the Godot C++ runtime to the Swift
// `JustTrackBridge` via its generated `-Swift.h` umbrella header.

#import "JustTrackGodotPlugin.h"

#import <Foundation/Foundation.h>

// Swift-generated header. SCons places it in the build include path via
// `-I<build>/swift` (see SConstruct). When compiled under CocoaPods the
// framework-qualified form wins.
#if __has_include(<justtrack_godot_sdk/justtrack_godot_sdk-Swift.h>)
#import <justtrack_godot_sdk/justtrack_godot_sdk-Swift.h>
#else
#import "justtrack_godot_sdk-Swift.h"
#endif

JustTrackSdkGodot *JustTrackSdkGodot::instance = nullptr;

JustTrackSdkGodot *JustTrackSdkGodot::get_singleton() {
	return instance;
}

JustTrackSdkGodot::JustTrackSdkGodot() {
	ERR_FAIL_COND_MSG(instance != nullptr,
			"JustTrackSdkGodot singleton already exists.");
	instance = this;
}

JustTrackSdkGodot::~JustTrackSdkGodot() {
	if (instance == this) {
		instance = nullptr;
	}
}

// ---- Helpers --------------------------------------------------------------

static String ns_to_gstring(NSString *s) {
	if (s == nil) {
		return String();
	}
	return String::utf8([s UTF8String]);
}

static Variant ns_to_variant(id value);

static Dictionary ns_dictionary_to_variant(NSDictionary *d) {
	Dictionary out;
	if (d == nil) {
		return out;
	}
	for (NSString *key in d) {
		String k = String::utf8([key UTF8String]);
		out[k] = ns_to_variant(d[key]);
	}
	return out;
}

static Variant ns_to_variant(id value) {
	if (value == nil || value == [NSNull null]) {
		return Variant();
	}
	if ([value isKindOfClass:[NSString class]]) {
		return ns_to_gstring(value);
	}
	if ([value isKindOfClass:[NSNumber class]]) {
		NSNumber *n = value;
		const char *t = [n objCType];
		if (strcmp(t, @encode(BOOL)) == 0) {
			return Variant((bool)[n boolValue]);
		}
		if (strcmp(t, @encode(double)) == 0 || strcmp(t, @encode(float)) == 0) {
			return Variant((double)[n doubleValue]);
		}
		return Variant((int64_t)[n longLongValue]);
	}
	if ([value isKindOfClass:[NSDictionary class]]) {
		return ns_dictionary_to_variant(value);
	}
	return Variant();
}

static id variant_to_ns(const Variant &v);

static NSDictionary *dictionary_to_ns(const Dictionary &d) {
	NSMutableDictionary *out = [NSMutableDictionary dictionary];
	Array keys = d.keys();
	for (int i = 0; i < keys.size(); i++) {
		String key = keys[i];
		NSString *nsKey = [NSString stringWithUTF8String:key.utf8().get_data()];
		Variant value = d[keys[i]];
		out[nsKey] = variant_to_ns(value);
	}
	return out;
}

static id variant_to_ns(const Variant &v) {
	switch (v.get_type()) {
		case Variant::STRING:
			return [NSString stringWithUTF8String:String(v).utf8().get_data()];
		case Variant::INT:
			return @((int64_t)v);
		case Variant::FLOAT:
			return @((double)v);
		case Variant::BOOL:
			return @((bool)v);
		case Variant::DICTIONARY:
			return dictionary_to_ns(v);
		default:
			return [NSNull null];
	}
}

// ---- Binding --------------------------------------------------------------

void JustTrackSdkGodot::_bind_methods() {
	ClassDB::bind_method(D_METHOD("initialize", "api_token", "manual_start", "is_logging_enabled", "user_id", "server_url", "package_name"),
			&JustTrackSdkGodot::initialize);
	ClassDB::bind_method(D_METHOD("start"), &JustTrackSdkGodot::start);
	ClassDB::bind_method(D_METHOD("stop"), &JustTrackSdkGodot::stop);
	ClassDB::bind_method(D_METHOD("is_running"), &JustTrackSdkGodot::is_running);
	ClassDB::bind_method(D_METHOD("anonymize"), &JustTrackSdkGodot::anonymize);
	ClassDB::bind_method(D_METHOD("track", "event_name", "dimensions"),
			&JustTrackSdkGodot::track);
	ClassDB::bind_method(D_METHOD("forward_ad_impression", "impression"),
			&JustTrackSdkGodot::forward_ad_impression);
	ClassDB::bind_method(D_METHOD("get_attribution"),
			&JustTrackSdkGodot::get_attribution);
	ClassDB::bind_method(D_METHOD("get_advertiser_id_info"),
			&JustTrackSdkGodot::get_advertiser_id_info);
	ClassDB::bind_method(D_METHOD("get_install_instance_id"),
			&JustTrackSdkGodot::get_install_instance_id);
	ClassDB::bind_method(D_METHOD("request_tracking_authorization"),
			&JustTrackSdkGodot::request_tracking_authorization);

	ADD_SIGNAL(MethodInfo("initialized"));
	ADD_SIGNAL(MethodInfo("initialize_failed",
			PropertyInfo(Variant::STRING, "code"),
			PropertyInfo(Variant::STRING, "message")));
	ADD_SIGNAL(MethodInfo("attribution_received",
			PropertyInfo(Variant::DICTIONARY, "attribution")));
	ADD_SIGNAL(MethodInfo("attribution_failed",
			PropertyInfo(Variant::STRING, "code"),
			PropertyInfo(Variant::STRING, "message")));
	ADD_SIGNAL(MethodInfo("advertiser_id_received",
			PropertyInfo(Variant::DICTIONARY, "info")));
	ADD_SIGNAL(MethodInfo("advertiser_id_failed",
			PropertyInfo(Variant::STRING, "code"),
			PropertyInfo(Variant::STRING, "message")));
	ADD_SIGNAL(MethodInfo("install_instance_id_received",
			PropertyInfo(Variant::STRING, "id")));
	ADD_SIGNAL(MethodInfo("install_instance_id_failed",
			PropertyInfo(Variant::STRING, "code"),
			PropertyInfo(Variant::STRING, "message")));
	ADD_SIGNAL(MethodInfo("anonymize_completed"));
	ADD_SIGNAL(MethodInfo("anonymize_failed",
			PropertyInfo(Variant::STRING, "code"),
			PropertyInfo(Variant::STRING, "message")));
	ADD_SIGNAL(MethodInfo("track_completed",
			PropertyInfo(Variant::INT, "request_id")));
	ADD_SIGNAL(MethodInfo("track_failed",
			PropertyInfo(Variant::INT, "request_id"),
			PropertyInfo(Variant::STRING, "code"),
			PropertyInfo(Variant::STRING, "message")));
	ADD_SIGNAL(MethodInfo("ad_impression_completed",
			PropertyInfo(Variant::INT, "request_id")));
	ADD_SIGNAL(MethodInfo("ad_impression_failed",
			PropertyInfo(Variant::INT, "request_id"),
			PropertyInfo(Variant::STRING, "code"),
			PropertyInfo(Variant::STRING, "message")));
	ADD_SIGNAL(MethodInfo("tracking_authorization_result",
			PropertyInfo(Variant::BOOL, "granted")));
}

// ---- Methods --------------------------------------------------------------

void JustTrackSdkGodot::initialize(const String &api_token, bool manual_start,
		bool is_logging_enabled, const String &user_id,
		const String &server_url, const String &package_name) {
	NSString *token = [NSString stringWithUTF8String:api_token.utf8().get_data()];
	NSString *uid = [NSString stringWithUTF8String:user_id.utf8().get_data()];
	NSString *server = [NSString stringWithUTF8String:server_url.utf8().get_data()];
	NSString *package = [NSString stringWithUTF8String:package_name.utf8().get_data()];
	[[JustTrackBridge shared] initializeWithApiToken:token
									 manualStart:manual_start
								isLoggingEnabled:is_logging_enabled
										  userId:uid
									   serverUrl:server
									 packageName:package
									  completion:^(BOOL ok,
												  NSDictionary *payload,
												  NSString *code,
												  NSString *message) {
		if (ok) {
			emit_signal("initialized");
		} else {
			emit_signal("initialize_failed", ns_to_gstring(code), ns_to_gstring(message));
		}
	}];
}

void JustTrackSdkGodot::start() { [[JustTrackBridge shared] start]; }
void JustTrackSdkGodot::stop() { [[JustTrackBridge shared] stop]; }
bool JustTrackSdkGodot::is_running() { return [[JustTrackBridge shared] isRunning]; }

void JustTrackSdkGodot::anonymize() {
	[[JustTrackBridge shared] anonymizeWithCompletion:^(BOOL ok,
			NSDictionary *payload, NSString *code, NSString *message) {
		if (ok) {
			emit_signal("anonymize_completed");
		} else {
			emit_signal("anonymize_failed", ns_to_gstring(code), ns_to_gstring(message));
		}
	}];
}

int JustTrackSdkGodot::track(const String &event_name, const Dictionary &dimensions) {
	int request_id = ++request_id_counter;
	NSMutableDictionary<NSString *, NSString *> *dims = [NSMutableDictionary dictionary];
	Array keys = dimensions.keys();
	for (int i = 0; i < keys.size(); i++) {
		String k = keys[i];
		String v = dimensions[keys[i]];
		dims[[NSString stringWithUTF8String:k.utf8().get_data()]] =
				[NSString stringWithUTF8String:v.utf8().get_data()];
	}
	NSString *name = [NSString stringWithUTF8String:event_name.utf8().get_data()];
	[[JustTrackBridge shared] trackWithEventName:name
									  dimensions:dims
									  completion:^(BOOL ok,
											  NSDictionary *payload,
											  NSString *code,
											  NSString *message) {
		if (ok) {
			emit_signal("track_completed", request_id);
		} else {
			emit_signal("track_failed", request_id,
					ns_to_gstring(code), ns_to_gstring(message));
		}
	}];
	return request_id;
}

int JustTrackSdkGodot::forward_ad_impression(const Dictionary &impression) {
	int request_id = ++request_id_counter;
	NSDictionary *dict = dictionary_to_ns(impression);
	[[JustTrackBridge shared] forwardAdImpressionWithDict:dict
											   completion:^(BOOL ok,
													   NSDictionary *payload,
													   NSString *code,
													   NSString *message) {
		if (ok) {
			emit_signal("ad_impression_completed", request_id);
		} else {
			emit_signal("ad_impression_failed", request_id,
					ns_to_gstring(code), ns_to_gstring(message));
		}
	}];
	return request_id;
}

void JustTrackSdkGodot::get_attribution() {
	[[JustTrackBridge shared] getAttributionWithCompletion:^(BOOL ok,
			NSDictionary *payload, NSString *code, NSString *message) {
		if (ok) {
			emit_signal("attribution_received", ns_dictionary_to_variant(payload));
		} else {
			emit_signal("attribution_failed", ns_to_gstring(code), ns_to_gstring(message));
		}
	}];
}

void JustTrackSdkGodot::get_advertiser_id_info() {
	[[JustTrackBridge shared] getAdvertiserIdInfoWithCompletion:^(BOOL ok,
			NSDictionary *payload, NSString *code, NSString *message) {
		if (ok) {
			emit_signal("advertiser_id_received", ns_dictionary_to_variant(payload));
		} else {
			emit_signal("advertiser_id_failed", ns_to_gstring(code), ns_to_gstring(message));
		}
	}];
}

void JustTrackSdkGodot::get_install_instance_id() {
	[[JustTrackBridge shared] getInstallInstanceIdWithCompletion:^(BOOL ok,
			NSDictionary *payload, NSString *code, NSString *message) {
		if (ok) {
			NSString *id = payload[@"installInstanceId"] ?: @"";
			emit_signal("install_instance_id_received", ns_to_gstring(id));
		} else {
			emit_signal("install_instance_id_failed",
					ns_to_gstring(code), ns_to_gstring(message));
		}
	}];
}

void JustTrackSdkGodot::request_tracking_authorization() {
	[[JustTrackBridge shared] requestTrackingAuthorizationWithCompletion:^(BOOL granted) {
		emit_signal("tracking_authorization_result", (bool)granted);
	}];
}
