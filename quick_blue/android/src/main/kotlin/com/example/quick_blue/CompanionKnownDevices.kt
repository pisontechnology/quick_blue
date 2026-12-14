package com.example.quick_blue

/**
 * Addresses of the devices a single-device association request names.
 *
 * A BLE scan filter only matches advertisements, and a connected device has
 * usually stopped advertising. Android looks among bonded and connected
 * devices only for a single-device request that carries a
 * `BluetoothDeviceFilter` with an address, so each of these addresses gets one.
 */
fun companionKnownDeviceAddresses(
    filters: List<PlatformBleCompanionFilter>,
    singleDevice: Boolean,
): List<String> {
    if (!singleDevice) return emptyList()
    return filters.mapNotNull { it.deviceId }.distinct()
}
