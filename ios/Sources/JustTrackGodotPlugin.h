// JustTrackGodotPlugin.h
//
// Declaration of the Godot `Object` singleton that exposes the justtrack SDK
// to GDScript on iOS. This header follows the same pattern as the reference
// Godot iOS plugins (e.g. `godot-ios-plugins/inappstore`): class decl in a
// header so the registration translation unit
// (`justtrack_plugin_module.cpp`) can see `GDCLASS` + method bindings.
//
// Method names and signal names MUST remain in lock-step with the Android
// plugin (`android/src/main/kotlin/io/justtrack/godot/JusttrackGodotPlugin.kt`)
// and the GDScript wrapper (`addon/addons/justtrack_sdk/justtrack_sdk.gd`).

#ifndef JUSTTRACK_GODOT_PLUGIN_H
#define JUSTTRACK_GODOT_PLUGIN_H

#include "core/config/engine.h"
#include "core/object/class_db.h"
#include "core/object/object.h"
#include "core/variant/dictionary.h"
#include "core/variant/variant.h"

class JustTrackSdkGodot : public Object {
	GDCLASS(JustTrackSdkGodot, Object);

	static JustTrackSdkGodot *instance;
	int request_id_counter = 0;

protected:
	static void _bind_methods();

public:
	static JustTrackSdkGodot *get_singleton();

	JustTrackSdkGodot();
	~JustTrackSdkGodot();

	void initialize(const String &api_token, bool manual_start,
			bool is_logging_enabled, const String &user_id,
			const String &server_url, const String &package_name);
	void start();
	void stop();
	bool is_running();
	void anonymize();
	int track(const String &event_name, const Dictionary &dimensions);
	int forward_ad_impression(const Dictionary &impression);
	void get_attribution();
	void get_advertiser_id_info();
	void get_install_instance_id();
	void request_tracking_authorization();
};

#endif // JUSTTRACK_GODOT_PLUGIN_H
