package com.example.quick_blue

import org.junit.Assert.assertEquals
import org.junit.Test

class CompanionKnownDevicesTest {
    private val address = "C0:F6:90:25:54:76"

    @Test
    fun `a single-device request for a named device asks for it by address`() {
        assertEquals(
            listOf(address),
            companionKnownDeviceAddresses(
                listOf(PlatformBleCompanionFilter(deviceId = address, serviceUuids = emptyList())),
                singleDevice = true,
            ),
        )
    }

    @Test
    fun `a named device keeps its address when the filter also describes advertisements`() {
        assertEquals(
            listOf(address),
            companionKnownDeviceAddresses(
                listOf(
                    PlatformBleCompanionFilter(
                        deviceId = address,
                        namePattern = "Band.*",
                        serviceUuids = listOf("180d"),
                        manufacturerData = mapOf(0x0059L to byteArrayOf(1)),
                    ),
                ),
                singleDevice = true,
            ),
        )
    }

    @Test
    fun `filters without a device id ask for no address`() {
        assertEquals(
            emptyList<String>(),
            companionKnownDeviceAddresses(
                listOf(
                    PlatformBleCompanionFilter(serviceUuids = listOf("180d")),
                    PlatformBleCompanionFilter(namePattern = "Band.*", serviceUuids = emptyList()),
                ),
                singleDevice = true,
            ),
        )
        assertEquals(
            emptyList<String>(),
            companionKnownDeviceAddresses(emptyList(), singleDevice = true),
        )
    }

    @Test
    fun `a request for several devices asks for no address`() {
        assertEquals(
            emptyList<String>(),
            companionKnownDeviceAddresses(
                listOf(PlatformBleCompanionFilter(deviceId = address, serviceUuids = emptyList())),
                singleDevice = false,
            ),
        )
    }

    @Test
    fun `each named device is asked for once`() {
        val otherAddress = "C0:F6:90:25:54:77"

        assertEquals(
            listOf(address, otherAddress),
            companionKnownDeviceAddresses(
                listOf(
                    PlatformBleCompanionFilter(deviceId = address, serviceUuids = emptyList()),
                    PlatformBleCompanionFilter(deviceId = otherAddress, serviceUuids = emptyList()),
                    PlatformBleCompanionFilter(deviceId = address, serviceUuids = listOf("180d")),
                ),
                singleDevice = true,
            ),
        )
    }
}
