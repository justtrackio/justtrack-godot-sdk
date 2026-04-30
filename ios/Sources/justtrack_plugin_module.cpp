// justtrack_plugin_module.cpp
//
// Registration entry points named by `justtrack_godot.gdip`
// (`initialization` / `deinitialization`). Godot's iOS export platform
// generates CPP glue that calls `register_justtrack_types()` at engine
// startup (after `register_ios_api()`) and
// `unregister_justtrack_types()` at shutdown.
//
// Mirrors the pattern from
// https://github.com/godot-sdk-integrations/godot-ios-plugins/blob/master/plugins/inappstore/in_app_store_module.cpp

#include "JustTrackGodotPlugin.h"

#include "core/config/engine.h"
#include "core/object/class_db.h"
#include "core/object/object.h"

static JustTrackSdkGodot *justtrack_instance = nullptr;

void register_justtrack_types() {
	GDREGISTER_CLASS(JustTrackSdkGodot);
	justtrack_instance = memnew(JustTrackSdkGodot);
	Engine::get_singleton()->add_singleton(
			Engine::Singleton("JustTrackSdk", justtrack_instance));
}

void unregister_justtrack_types() {
	if (justtrack_instance) {
		memdelete(justtrack_instance);
		justtrack_instance = nullptr;
	}
}
