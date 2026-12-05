package `in`.abhijithvijayan.opendash

import java.io.File

/// `tech_pack_config.json` as every stock dashboard finds it
/// (`TechPackConfigManager.readTechPackData`): the data copy when it
/// exists, else the vendor one. Only read; the OTA app writes it.
object TechPackFile {
    val PATHS = listOf("/data/ola/config/tech_pack_config.json", "/vendor/etc/config/tech_pack_config.json")
    private const val MAX_BYTES = 256 * 1024

    /// `{path, text}`, `{path, denied: true}` when it exists and this app
    /// may not read it, or `{}` when neither exists.
    fun read(exists: (String) -> Boolean, text: (String) -> String): Map<String, Any?> {
        val path = PATHS.firstOrNull(exists) ?: return emptyMap()
        return try {
            mapOf("path" to path, "text" to text(path))
        } catch (_: Exception) {
            mapOf("path" to path, "denied" to true)
        }
    }

    fun readDevice(): Map<String, Any?> = read({ File(it).exists() }) { path ->
        val f = File(path)
        require(f.length() <= MAX_BYTES) { "too large" }
        f.readText()
    }
}
