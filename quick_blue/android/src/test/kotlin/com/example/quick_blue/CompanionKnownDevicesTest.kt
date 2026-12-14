package com.example.quick_blue

import org.junit.Assert.assertEquals
import org.junit.Test

class CompanionKnownDevicesTest {
    private val address = "C0:F6:90:25:54:76"
    private val otherAddress = "C0:F6:90:25:54:77"

    private fun filterFor(deviceId: String?) =
        PlatformBleCompanionFilter(deviceId = deviceId, serviceUuids = emptyList())

    @Test
    fun `a named device that is bonded or connected is known`() {
        assertEquals(
            listOf(address),
            companionKnownDeviceAddresses(
                listOf(filterFor(address)),
                singleDevice = true,
                bondedOrConnectedAddresses = listOf(otherAddress, address),
            ),
        )
    }

    @Test
    fun `a named device that is neither bonded nor connected is not known`() {
        assertEquals(
            emptyList<String>(),
            companionKnownDeviceAddresses(
                listOf(filterFor(address)),
                singleDevice = true,
                bondedOrConnectedAddresses = listOf(otherAddress),
            ),
        )
        assertEquals(
            emptyList<String>(),
            companionKnownDeviceAddresses(
                listOf(filterFor(address)),
                singleDevice = true,
                bondedOrConnectedAddresses = emptyList(),
            ),
        )
    }

    @Test
    fun `a known device is returned as Android spells its address`() {
        assertEquals(
            listOf(address),
            companionKnownDeviceAddresses(
                listOf(filterFor(address.lowercase())),
                singleDevice = true,
                bondedOrConnectedAddresses = listOf(address),
            ),
        )
    }

    @Test
    fun `a known device stays known when its filter also describes advertisements`() {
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
                bondedOrConnectedAddresses = listOf(address),
            ),
        )
    }

    @Test
    fun `filters without a device id know no device`() {
        assertEquals(
            emptyList<String>(),
            companionKnownDeviceAddresses(
                listOf(
                    PlatformBleCompanionFilter(serviceUuids = listOf("180d")),
                    PlatformBleCompanionFilter(namePattern = "Band.*", serviceUuids = emptyList()),
                ),
                singleDevice = true,
                bondedOrConnectedAddresses = listOf(address),
            ),
        )
        assertEquals(
            emptyList<String>(),
            companionKnownDeviceAddresses(
                emptyList(),
                singleDevice = true,
                bondedOrConnectedAddresses = listOf(address),
            ),
        )
    }

    @Test
    fun `a request for several devices knows no device`() {
        assertEquals(
            emptyList<String>(),
            companionKnownDeviceAddresses(
                listOf(filterFor(address)),
                singleDevice = false,
                bondedOrConnectedAddresses = listOf(address),
            ),
        )
    }

    @Test
    fun `a device that is both bonded and connected is known once`() {
        assertEquals(
            listOf(address, otherAddress),
            companionKnownDeviceAddresses(
                listOf(filterFor(address), filterFor(otherAddress), filterFor(address)),
                singleDevice = true,
                bondedOrConnectedAddresses = listOf(address, otherAddress, address),
            ),
        )
    }
}
