package com.example.quick_blue

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class RandomAddressesTest {
    @Test
    fun `only addresses with both high bits set are static random`() {
        assertTrue(isStaticRandom("C0:11:22:33:44:55"))
        assertTrue(isStaticRandom("FF:11:22:33:44:55"))
        assertFalse(isStaticRandom("BF:11:22:33:44:55"))
        assertFalse(isStaticRandom("4A:11:22:33:44:55"))
        assertFalse(isStaticRandom("not an address"))
    }
}
