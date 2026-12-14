package com.example.quick_blue

/**
 * The devices a single-device association request names that are already
 * bonded or connected, as the addresses Android reports for them.
 *
 * A BLE scan filter only matches advertisements, and a connected device has
 * usually stopped advertising. Android looks among bonded and connected
 * devices only for a single-device request that carries a
 * `BluetoothDeviceFilter` with an address, and compares that address
 * case-sensitively, so the caller builds one from each address returned here.
 */
fun companionKnownDeviceAddresses(
    filters: List<PlatformBleCompanionFilter>,
    singleDevice: Boolean,
    bondedOrConnectedAddresses: Collection<String>,
): List<String> {
    if (!singleDevice) return emptyList()
    val requestedAddresses = filters.mapNotNull { it.deviceId }
    return bondedOrConnectedAddresses
        .filter { known -> requestedAddresses.any { it.equals(known, ignoreCase = true) } }
        .distinct()
}
