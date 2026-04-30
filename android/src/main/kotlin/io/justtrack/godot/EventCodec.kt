package io.justtrack.godot

import io.justtrack.ads.AdImpression
import io.justtrack.ads.AdImpressionState
import io.justtrack.ads.AdUnit
import io.justtrack.events.Money
import org.godotengine.godot.Dictionary

/**
 * Conversion helpers between Godot [Dictionary] payloads and native justtrack
 * SDK value types. Kept free of any SDK-runtime state so it can be unit-tested
 * in isolation.
 */
internal object EventCodec {
    private val AD_UNITS: Map<String, AdUnit> = mapOf(
        "banner" to AdUnit.Banner,
        "interstitial" to AdUnit.Interstitial,
        "rewarded" to AdUnit.Rewarded,
        "rewarded_interstitial" to AdUnit.RewardedInterstitial,
        "native" to AdUnit.Native,
        "app_open" to AdUnit.AppOpen,
        "leader" to AdUnit.Leader,
        "medium_rectangle" to AdUnit.MediumRectangle,
    )

    fun dimensionsFrom(raw: Any?): Map<String, String> {
        if (raw !is Dictionary) return emptyMap()
        val result = HashMap<String, String>(raw.size)
        for ((key, value) in raw) {
            if (value != null) {
                result[key.toString()] = value.toString()
            }
        }
        return result
    }

    fun moneyFrom(raw: Any?): Money? {
        if (raw !is Dictionary) return null
        val value = (raw["value"] as? Number)?.toDouble() ?: return null
        val currency = raw["currency"] as? String ?: return null
        return Money(value, currency)
    }

    fun adImpressionFrom(raw: Dictionary): AdImpression {
        val sdkName = raw["sdkName"] as? String
            ?: throw IllegalArgumentException("forwardAdImpression: sdkName is required")
        val unitString = raw["adUnit"] as? String
            ?: throw IllegalArgumentException("forwardAdImpression: adUnit is required")

        val mapped = AD_UNITS[unitString]
        val impression = if (mapped != null) {
            AdImpression(
                unit = mapped,
                sdkName = sdkName,
                network = raw["network"] as? String,
                placement = raw["placement"] as? String,
                testGroup = raw["testGroup"] as? String,
                segmentName = raw["segmentName"] as? String,
                instanceName = raw["instanceName"] as? String,
                bundleId = raw["bundleId"] as? String,
                revenue = moneyFrom(raw["revenue"]),
                state = adImpressionStateFrom(raw["state"] as? String),
            )
        } else {
            AdImpression(
                unit = unitString,
                sdkName = sdkName,
                network = raw["network"] as? String,
                placement = raw["placement"] as? String,
                testGroup = raw["testGroup"] as? String,
                segmentName = raw["segmentName"] as? String,
                instanceName = raw["instanceName"] as? String,
                bundleId = raw["bundleId"] as? String,
                revenue = moneyFrom(raw["revenue"]),
                state = adImpressionStateFrom(raw["state"] as? String),
            )
        }
        return impression
    }

    private fun adImpressionStateFrom(raw: String?): AdImpressionState? = when (raw) {
        "skipped" -> AdImpressionState.SKIPPED
        "completed" -> AdImpressionState.COMPLETED
        else -> null
    }
}
