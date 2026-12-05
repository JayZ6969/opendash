package `in`.abhijithvijayan.opendash

import org.junit.Assert.assertEquals
import org.junit.Test

class TechPackFileTest {
    @Test
    fun `the data copy wins, as stock reads it`() {
        val r = TechPackFile.read({ true }) { "{\"from\":\"$it\"}" }
        assertEquals("/data/ola/config/tech_pack_config.json", r["path"])
    }

    @Test
    fun `the vendor copy when there is no data copy`() {
        val r = TechPackFile.read({ it.startsWith("/vendor") }) { "{}" }
        assertEquals("/vendor/etc/config/tech_pack_config.json", r["path"])
        assertEquals("{}", r["text"])
    }

    @Test
    fun `a copy this app may not read is reported, not skipped for the other`() {
        val r = TechPackFile.read({ true }) { throw SecurityException("EACCES") }
        assertEquals(mapOf("path" to "/data/ola/config/tech_pack_config.json", "denied" to true), r)
    }

    @Test
    fun `neither copy`() {
        assertEquals(emptyMap<String, Any?>(), TechPackFile.read({ false }) { "" })
    }
}
