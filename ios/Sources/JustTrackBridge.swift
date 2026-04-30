import AppTrackingTransparency
import Foundation
import JustTrackSDK

/// Result callback payload used by the ObjC++ glue layer.
///
/// The Godot plugin layer (ObjC++) cannot observe Swift generics directly,
/// so we translate every async result into loosely typed callbacks:
///   - `onSuccess(dict)` with a `[String: Any]` payload.
///   - `onFailure(code, message)`.
public typealias JTResultCallback = (
  _ success: Bool,
  _ payload: [String: Any]?,
  _ errorCode: String?,
  _ errorMessage: String?
) -> Void

/// Thin Swift facade over `JustTrackSdk` used by the Godot iOS plugin.
/// All methods are `@objc` so they are reachable from the ObjC++ glue code.
@objcMembers
public final class JustTrackBridge: NSObject {

  public static let shared = JustTrackBridge()

  private var sdk: JustTrackSdk?

  private override init() {
    super.init()
  }

  // MARK: - Lifecycle

  /// Build and retain the SDK. Must be called on the main thread.
  public func initialize(
    apiToken: String,
    manualStart: Bool,
    isLoggingEnabled: Bool,
    userId: String,
    serverUrl: String,
    packageName: String,
    completion: @escaping JTResultCallback
  ) {
    DispatchQueue.main.async {
      do {
        let builder = JustTrackSdkBuilder(apiToken: apiToken)
          .set(manualStart: manualStart)
          .set(isLoggingEnabled: isLoggingEnabled)
          .set(platformType: .native)
        if !userId.isEmpty {
          _ = try builder.set(userId: userId)
        }
        if !serverUrl.isEmpty {
          _ = try builder.set(serverUrl: serverUrl)
        }
        if !packageName.isEmpty {
          _ = try builder.set(bundleId: packageName)
        }
        self.sdk = try builder.build()
        completion(true, nil, nil, nil)
      } catch {
        completion(false, nil, "\(type(of: error))", String(describing: error))
      }
    }
  }

  public func start() { sdk?.start() }
  public func stop() { sdk?.stop() }
  public func isRunning() -> Bool { sdk?.isRunning() ?? false }

  public func anonymize(completion: @escaping JTResultCallback) {
    guard let sdk = requireSdk(completion) else { return }
    sdk.anonymize().observe(on: .main) { result in
      switch result {
      case .success:
        completion(true, nil, nil, nil)
      case .failure(let error):
        completion(false, nil, "\(type(of: error))", String(describing: error))
      }
    }
  }

  // MARK: - Events

  public func track(
    eventName: String,
    dimensions: [String: String],
    completion: @escaping JTResultCallback
  ) {
    guard let sdk = requireSdk(completion) else { return }
    let event = AppEvent(eventName)
    for (key, value) in dimensions {
      _ = event.add(dimension: key, value: value)
    }
    sdk.publish(event: event).observe(on: .main) { result in
      switch result {
      case .success:
        completion(true, nil, nil, nil)
      case .failure(let error):
        completion(false, nil, "\(type(of: error))", String(describing: error))
      }
    }
  }

  public func forwardAdImpression(
    dict: [String: Any],
    completion: @escaping JTResultCallback
  ) {
    guard let sdk = requireSdk(completion) else { return }

    guard let sdkName = dict["sdkName"] as? String,
      let unitString = dict["adUnit"] as? String
    else {
      completion(
        false, nil, "INVALID_ARGUMENTS",
        "forwardAdImpression requires sdkName and adUnit")
      return
    }

    let impression: AdImpression
    if let unit = Self.adUnitMap[unitString] {
      impression = AdImpression(unit: unit, sdkName: sdkName)
    } else {
      impression = AdImpression(unit: unitString, sdkName: sdkName)
    }
    _ = impression.set(network: dict["network"] as? String)
    _ = impression.set(placement: dict["placement"] as? String)
    _ = impression.set(testGroup: dict["testGroup"] as? String)
    _ = impression.set(segmentName: dict["segmentName"] as? String)
    _ = impression.set(instanceName: dict["instanceName"] as? String)
    _ = impression.set(bundleId: dict["bundleId"] as? String)
    if let revenue = dict["revenue"] as? [String: Any],
      let value = (revenue["value"] as? NSNumber)?.doubleValue,
      let currency = revenue["currency"] as? String
    {
      _ = impression.set(revenue: Money(value: value, currency: currency))
    }

    sdk.forward(adImpression: impression).observe(on: .main) { result in
      switch result {
      case .success:
        completion(true, nil, nil, nil)
      case .failure(let error):
        completion(false, nil, "\(type(of: error))", String(describing: error))
      }
    }
  }

  // MARK: - Info getters

  public func getAttribution(completion: @escaping JTResultCallback) {
    guard let sdk = requireSdk(completion) else { return }
    sdk.attribution.observe(on: .main) { result in
      switch result {
      case .success(let response):
        completion(true, Self.attributionDictionary(response), nil, nil)
      case .failure(let error):
        completion(false, nil, "\(type(of: error))", String(describing: error))
      }
    }
  }

  public func getAdvertiserIdInfo(completion: @escaping JTResultCallback) {
    guard let sdk = requireSdk(completion) else { return }
    sdk.getAdvertiserIdInfo().observe(on: .main) { result in
      switch result {
      case .success(let info):
        completion(
          true,
          [
            "advertiserId": info.advertiserId ?? "",
            "isLimitedAdTracking": info.isLimitedAdTracking,
          ], nil, nil)
      case .failure(let error):
        completion(false, nil, "\(type(of: error))", String(describing: error))
      }
    }
  }

  public func getInstallInstanceId(completion: @escaping JTResultCallback) {
    guard let sdk = requireSdk(completion) else { return }
    sdk.getInstallInstanceId().observe(on: .main) { result in
      switch result {
      case .success(let id):
        completion(true, ["installInstanceId": id], nil, nil)
      case .failure(let error):
        completion(false, nil, "\(type(of: error))", String(describing: error))
      }
    }
  }

  // MARK: - ATT

  public func requestTrackingAuthorization(completion: @escaping (Bool) -> Void) {
    JustTrack.requestTrackingAuthorization { granted in
      DispatchQueue.main.async { completion(granted) }
    }
  }

  // MARK: - helpers

  private func requireSdk(_ completion: JTResultCallback) -> JustTrackSdk? {
    if let sdk = sdk { return sdk }
    completion(false, nil, "SDK_NOT_INITIALIZED", "initialize must be called first")
    return nil
  }

  private static let adUnitMap: [String: AdUnit] = [
    "banner": .banner,
    "interstitial": .interstitial,
    "rewarded": .rewarded,
    "rewarded_interstitial": .rewardedInterstitial,
    "native": .native,
    "app_open": .appOpen,
  ]

  private static func attributionDictionary(_ response: AttributionResponse) -> [String: Any] {
    var dict: [String: Any] = [
      "userType": response.userType,
      "type": response.type,
      "isRedownload": response.isRedownload,
      // Align with Android: milliseconds since epoch.
      "createdAt": Int64(response.createdAt.timeIntervalSince1970 * 1000),
      "campaign": [
        "id": response.campaign.id,
        "name": response.campaign.name,
        "type": response.campaign.type,
        "isOrganic": response.campaign.isOrganic,
      ],
      "channel": [
        "id": response.channel.id,
        "name": response.channel.name,
        "isIncent": response.channel.isIncent,
      ],
      "partner": [
        "id": response.partner.id,
        "name": response.partner.name,
      ],
    ]
    if let sourceId = response.sourceId { dict["sourceId"] = sourceId }
    if let sourceBundleId = response.sourceBundleId { dict["sourceBundleId"] = sourceBundleId }
    if let sourcePlacement = response.sourcePlacement { dict["sourcePlacement"] = sourcePlacement }
    if let adsetId = response.adsetId { dict["adsetId"] = adsetId }
    return dict
  }
}
