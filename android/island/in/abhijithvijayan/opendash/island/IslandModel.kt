package `in`.abhijithvijayan.opendash.island

import org.json.JSONArray
import org.json.JSONObject

/// The island's model as it crosses from OpenDash to OpenDash Helper: the
/// map Dart sends (strings, numbers, booleans, nulls, lists and maps), as
/// JSON in one Bundle string.
object IslandModel {
    fun encode(model: Map<String, Any?>): String = JSONObject(model).toString()

    fun decode(json: String): Map<String, Any?> {
        val model = JSONObject(json)
        // A newly installed helper can still be paired with an older dashboard.
        when (model.optString("state")) {
            "expanded" -> model.put("state", "panel")
            "collapsed" -> model.put("state", if (model.optBoolean("ghost")) "controls" else "compact")
        }
        return map(model)
    }

    private fun map(o: JSONObject): Map<String, Any?> = buildMap {
        for (key in o.keys()) put(key, value(o.opt(key)))
    }

    private fun value(v: Any?): Any? = when (v) {
        null, JSONObject.NULL -> null
        is JSONObject -> map(v)
        is JSONArray -> List(v.length()) { value(v.opt(it)) }
        else -> v
    }
}
