package io.justtrack.godot

import io.justtrack.attribution.AdvertiserIdInfo
import io.justtrack.attribution.Attribution
import org.godotengine.godot.Dictionary

/** Serialization of attribution-related native types into Godot [Dictionary]. */
internal object AttributionCodec {

    fun attributionToDictionary(attribution: Attribution): Dictionary {
        val dict = Dictionary()
        dict["userType"] = attribution.userType
        dict["type"] = attribution.type
        dict["isRedownload"] = attribution.isRedownload
        dict["createdAt"] = attribution.createdAt.time

        val campaign = Dictionary()
        campaign["id"] = attribution.campaign.id
        campaign["name"] = attribution.campaign.name
        campaign["type"] = attribution.campaign.type
        campaign["isOrganic"] = attribution.campaign.isOrganic
        dict["campaign"] = campaign

        val channel = Dictionary()
        channel["id"] = attribution.channel.id
        channel["name"] = attribution.channel.name
        channel["isIncent"] = attribution.channel.isIncent
        dict["channel"] = channel

        val partner = Dictionary()
        partner["id"] = attribution.partner.id
        partner["name"] = attribution.partner.name
        dict["partner"] = partner

        attribution.sourceId?.let { dict["sourceId"] = it }
        attribution.sourceBundleId?.let { dict["sourceBundleId"] = it }
        attribution.sourcePlacement?.let { dict["sourcePlacement"] = it }
        attribution.adsetId?.let { dict["adsetId"] = it }

        return dict
    }

    fun advertiserIdInfoToDictionary(info: AdvertiserIdInfo): Dictionary {
        val dict = Dictionary()
        dict["advertiserId"] = info.advertiserId ?: ""
        dict["isLimitedAdTracking"] = info.isLimitedAdTracking
        return dict
    }
}
