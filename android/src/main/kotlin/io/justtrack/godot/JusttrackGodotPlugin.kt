package io.justtrack.godot

import android.content.Intent
import io.justtrack.AppEvent
import io.justtrack.Callback
import io.justtrack.JustTrackSdk
import io.justtrack.JustTrackSdkBuilder
import io.justtrack.Subscription
import io.justtrack.attribution.AdvertiserIdInfo
import io.justtrack.attribution.Attribution
import org.godotengine.godot.Dictionary
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import java.util.concurrent.atomic.AtomicInteger

/**
 * Godot Android Plugin v2 entry point. Exposed to GDScript via
 * `Engine.get_singleton("JustTrackSdk")`.
 *
 * This class owns the lifecycle of the native [JustTrackSdk] handle and
 * marshals all asynchronous results back to GDScript as Godot signals.
 */
class JusttrackGodotPlugin(godot: Godot) : GodotPlugin(godot) {

    private val requestIdGenerator = AtomicInteger(0)

    @Volatile
    private var sdk: JustTrackSdk? = null

    private val subscriptions = mutableListOf<Subscription>()

    override fun getPluginName(): String = PLUGIN_NAME

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo(SIGNAL_INITIALIZED),
        SignalInfo(SIGNAL_INITIALIZE_FAILED, String::class.java, String::class.java),
        SignalInfo(SIGNAL_ATTRIBUTION_RECEIVED, Dictionary::class.java),
        SignalInfo(SIGNAL_ATTRIBUTION_FAILED, String::class.java, String::class.java),
        SignalInfo(SIGNAL_ADVERTISER_ID_RECEIVED, Dictionary::class.java),
        SignalInfo(SIGNAL_ADVERTISER_ID_FAILED, String::class.java, String::class.java),
        SignalInfo(SIGNAL_INSTALL_INSTANCE_ID_RECEIVED, String::class.java),
        SignalInfo(SIGNAL_INSTALL_INSTANCE_ID_FAILED, String::class.java, String::class.java),
        SignalInfo(SIGNAL_ANONYMIZE_COMPLETED),
        SignalInfo(SIGNAL_ANONYMIZE_FAILED, String::class.java, String::class.java),
        SignalInfo(SIGNAL_TRACK_COMPLETED, Integer::class.java),
        SignalInfo(SIGNAL_TRACK_FAILED, Integer::class.java, String::class.java, String::class.java),
        SignalInfo(SIGNAL_AD_IMPRESSION_COMPLETED, Integer::class.java),
        SignalInfo(SIGNAL_AD_IMPRESSION_FAILED, Integer::class.java, String::class.java, String::class.java),
        SignalInfo(SIGNAL_TRACKING_AUTHORIZATION_RESULT, java.lang.Boolean::class.java),
    )

    override fun onMainDestroy() {
        shutdownInternal()
        super.onMainDestroy()
    }

    override fun onMainActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        // nothing to forward yet
    }

    // ---------------------------------------------------------------- API ----

    @UsedByGodot
    fun initialize(
        apiToken: String,
        manualStart: Boolean,
        isLoggingEnabled: Boolean,
        userId: String,
        serverUrl: String,
        packageName: String,
    ) {
        val currentActivity = activity
        if (currentActivity == null) {
            emitInitializeFailed("NO_ACTIVITY", "initialize called before Godot activity was attached")
            return
        }
        runOnUiThread {
            try {
                val rootBuilder = JustTrackSdkBuilder(currentActivity, apiToken)
                    .runCallbacksSerially()
                val builder = rootBuilder
                    .setManualStart(manualStart)
                    .setLoggingEnabled(isLoggingEnabled)
                if (userId.isNotEmpty()) {
                    builder.setUserId(userId)
                }
                if (serverUrl.isNotEmpty()) {
                    builder.setServerUrl(serverUrl)
                }
                if (packageName.isNotEmpty()) {
                    builder.setPackageName(packageName)
                }
                sdk = builder.build()
                emitSignal(SIGNAL_INITIALIZED)
            } catch (t: Throwable) {
                emitInitializeFailed(t::class.java.simpleName, t.message ?: "unknown error")
            }
        }
    }

    @UsedByGodot
    fun start() {
        requireSdk()?.start()
    }

    @UsedByGodot
    fun stop() {
        requireSdk()?.stop()
    }

    @UsedByGodot
    fun `is_running`(): Boolean = sdk?.isRunning ?: false

    @UsedByGodot
    fun anonymize() {
        val s = requireSdk() ?: return
        s.anonymize()?.registerCallback(object : Callback<Boolean> {
            override fun resolve(response: Boolean) {
                emitSignal(SIGNAL_ANONYMIZE_COMPLETED)
            }
            override fun reject(exception: Throwable) {
                emitSignal(SIGNAL_ANONYMIZE_FAILED, errorCode(exception), errorMessage(exception))
            }
        })
    }

    @UsedByGodot
    fun track(eventName: String, dimensions: Dictionary): Int {
        val requestId = requestIdGenerator.incrementAndGet()
        val s = sdk
        if (s == null) {
            emitSignal(SIGNAL_TRACK_FAILED, requestId, "SDK_NOT_INITIALIZED", "initialize must be called first")
            return requestId
        }
        val event = try {
            val appEvent = AppEvent(eventName)
            for ((k, v) in EventCodec.dimensionsFrom(dimensions)) {
                appEvent.addDimension(k, v)
            }
            appEvent
        } catch (t: Throwable) {
            emitSignal(SIGNAL_TRACK_FAILED, requestId, "INVALID_ARGUMENTS", t.message ?: "invalid event")
            return requestId
        }
        s.publishEvent(event).registerCallback(object : VoidCallback() {
            override fun resolveVoid() {
                emitSignal(SIGNAL_TRACK_COMPLETED, requestId)
            }
            override fun reject(exception: Throwable) {
                emitSignal(SIGNAL_TRACK_FAILED, requestId, errorCode(exception), errorMessage(exception))
            }
        })
        return requestId
    }

    @UsedByGodot
    fun `forward_ad_impression`(impressionDict: Dictionary): Int {
        val requestId = requestIdGenerator.incrementAndGet()
        val s = sdk
        if (s == null) {
            emitSignal(
                SIGNAL_AD_IMPRESSION_FAILED, requestId,
                "SDK_NOT_INITIALIZED", "initialize must be called first",
            )
            return requestId
        }
        val impression = try {
            EventCodec.adImpressionFrom(impressionDict)
        } catch (t: Throwable) {
            emitSignal(
                SIGNAL_AD_IMPRESSION_FAILED, requestId,
                "INVALID_ARGUMENTS", t.message ?: "invalid ad impression",
            )
            return requestId
        }
        s.forwardAdImpression(impression).registerCallback(object : VoidCallback() {
            override fun resolveVoid() {
                emitSignal(SIGNAL_AD_IMPRESSION_COMPLETED, requestId)
            }
            override fun reject(exception: Throwable) {
                emitSignal(
                    SIGNAL_AD_IMPRESSION_FAILED, requestId,
                    errorCode(exception), errorMessage(exception),
                )
            }
        })
        return requestId
    }

    @UsedByGodot
    fun `get_attribution`() {
        val s = requireSdkOr {
            emitSignal(SIGNAL_ATTRIBUTION_FAILED, "SDK_NOT_INITIALIZED", "initialize must be called first")
        } ?: return
        s.attribution.registerCallback(object : Callback<Attribution> {
            override fun resolve(response: Attribution) {
                emitSignal(SIGNAL_ATTRIBUTION_RECEIVED, AttributionCodec.attributionToDictionary(response))
            }
            override fun reject(exception: Throwable) {
                emitSignal(SIGNAL_ATTRIBUTION_FAILED, errorCode(exception), errorMessage(exception))
            }
        })
    }

    @UsedByGodot
    fun `get_advertiser_id_info`() {
        val s = requireSdkOr {
            emitSignal(SIGNAL_ADVERTISER_ID_FAILED, "SDK_NOT_INITIALIZED", "initialize must be called first")
        } ?: return
        s.advertiserIdInfo.registerCallback(object : Callback<AdvertiserIdInfo> {
            override fun resolve(response: AdvertiserIdInfo) {
                emitSignal(
                    SIGNAL_ADVERTISER_ID_RECEIVED,
                    AttributionCodec.advertiserIdInfoToDictionary(response),
                )
            }
            override fun reject(exception: Throwable) {
                emitSignal(SIGNAL_ADVERTISER_ID_FAILED, errorCode(exception), errorMessage(exception))
            }
        })
    }

    @UsedByGodot
    fun `get_install_instance_id`() {
        val s = requireSdkOr {
            emitSignal(
                SIGNAL_INSTALL_INSTANCE_ID_FAILED,
                "SDK_NOT_INITIALIZED", "initialize must be called first",
            )
        } ?: return
        s.installInstanceId.registerCallback(object : Callback<String> {
            override fun resolve(response: String) {
                emitSignal(SIGNAL_INSTALL_INSTANCE_ID_RECEIVED, response)
            }
            override fun reject(exception: Throwable) {
                emitSignal(
                    SIGNAL_INSTALL_INSTANCE_ID_FAILED,
                    errorCode(exception), errorMessage(exception),
                )
            }
        })
    }

    /** Android has no ATT prompt — emit immediately with `true`. */
    @UsedByGodot
    fun `request_tracking_authorization`() {
        emitSignal(SIGNAL_TRACKING_AUTHORIZATION_RESULT, true)
    }

    // -------------------------------------------------------------- helpers --

    private fun requireSdk(): JustTrackSdk? = sdk

    private inline fun requireSdkOr(onMissing: () -> Unit): JustTrackSdk? {
        val s = sdk
        if (s == null) onMissing()
        return s
    }

    private fun emitInitializeFailed(code: String, message: String) {
        emitSignal(SIGNAL_INITIALIZE_FAILED, code, message)
    }

    private fun shutdownInternal() {
        subscriptions.forEach { runCatching { it.unsubscribe() } }
        subscriptions.clear()
        runCatching { sdk?.shutdown() }
        sdk = null
    }

    private fun errorCode(t: Throwable): String = t::class.java.simpleName

    private fun errorMessage(t: Throwable): String = t.message ?: t::class.java.simpleName

    companion object {
        private const val PLUGIN_NAME = "JustTrackSdk"

        private const val SIGNAL_INITIALIZED = "initialized"
        private const val SIGNAL_INITIALIZE_FAILED = "initialize_failed"
        private const val SIGNAL_ATTRIBUTION_RECEIVED = "attribution_received"
        private const val SIGNAL_ATTRIBUTION_FAILED = "attribution_failed"
        private const val SIGNAL_ADVERTISER_ID_RECEIVED = "advertiser_id_received"
        private const val SIGNAL_ADVERTISER_ID_FAILED = "advertiser_id_failed"
        private const val SIGNAL_INSTALL_INSTANCE_ID_RECEIVED = "install_instance_id_received"
        private const val SIGNAL_INSTALL_INSTANCE_ID_FAILED = "install_instance_id_failed"
        private const val SIGNAL_ANONYMIZE_COMPLETED = "anonymize_completed"
        private const val SIGNAL_ANONYMIZE_FAILED = "anonymize_failed"
        private const val SIGNAL_TRACK_COMPLETED = "track_completed"
        private const val SIGNAL_TRACK_FAILED = "track_failed"
        private const val SIGNAL_AD_IMPRESSION_COMPLETED = "ad_impression_completed"
        private const val SIGNAL_AD_IMPRESSION_FAILED = "ad_impression_failed"
        private const val SIGNAL_TRACKING_AUTHORIZATION_RESULT = "tracking_authorization_result"
    }
}
