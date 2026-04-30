# Changelog

## 1.0.0

### Added
- Initial Godot 4.x wrapper around the native justtrack SDKs.
- Android plugin (Godot Android Plugin v2) depending on
  `io.justtrack:justtrack-android-sdk:7.1.0`.
- iOS plugin depending on CocoaPod `JustTrackSDK` 7.1.0.
- Public GDScript API:
  `initialize`, `start`, `stop`, `is_running`, `anonymize`, `track`,
  `track_event`, `get_attribution`, `get_advertiser_id_info`,
  `get_install_instance_id`, `forward_ad_impression`, and (iOS only)
  `request_tracking_authorization`.
- Signal-based async results.
- Minimal example project under `example/`.
