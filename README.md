# justtrack Godot SDK

Official [justtrack](https://justtrack.io) marketing / MMP SDK wrapper for
Godot 4.x.

- **Godot version:** 4.3+
- **Platforms:** Android (`minSdk 24`) and iOS (13.0+)

---

## Installation

### 1. Download

Download `justtrack-sdk-godot-<version>.zip` from
[GitHub Releases](../../releases) and unzip it into the root of your Godot
project. You should end up with:

```
res://addons/justtrack_sdk/
```

### 2. Enable the plugin

In the Godot editor: **Project → Project Settings → Plugins** → enable
**justtrack SDK**. This registers the `JustTrackSdk` autoload so you can call
`JustTrackSdk.initialize(...)` from anywhere in GDScript.

### 3. Android setup

Enable **Use Gradle Build** in the Android export preset.

---

## Usage

Here's an example usage of the SDK:

```gdscript
func _ready() -> void:
    JustTrackSdk.initialized.connect(_on_sdk_initialized)
    JustTrackSdk.initialize("<your-api-token>")

func _on_sdk_initialized() -> void:
    var event := JustTrackSdk.JtProgression.new("start", "world_1", "level_1")
    JustTrackSdk.track(event)
```

---

## Support

If you have any problems or issues with the SDK, feel free to reach out directly via [support@justtrack.io](mailto:support@justtrack.io).

## License

This project is licensed under the MIT License. See the [LICENSE](LICENSE) file for details.
