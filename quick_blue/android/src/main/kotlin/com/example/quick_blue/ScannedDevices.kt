package com.example.quick_blue

import android.bluetooth.BluetoothDevice
import android.content.Context
import java.util.concurrent.ConcurrentHashMap

/**
 * The devices scans have reported, by address, shared by every engine in the
 * process.
 *
 * A device from a scan result keeps the address type the scan saw. One built
 * from the address alone is taken as a public address whenever the Bluetooth
 * stack doesn't know the device, as after Bluetooth is turned off and on, and
 * a device with a random address then never connects.
 */
internal object ScannedDevices {
    private val devices = ConcurrentHashMap<String, BluetoothDevice>()

    fun remember(device: BluetoothDevice) {
        devices[device.address] = device
    }

    fun forAddress(address: String): BluetoothDevice? = devices[address]
}

/**
 * Devices that connected at a static random address, kept for a process that
 * hasn't scanned them. Other random addresses change, so they aren't kept.
 */
internal object RandomAddresses {
    private const val PREFERENCES = "com.example.quick_blue.random_addresses"

    fun remember(context: Context, address: String) {
        if (isStaticRandom(address)) {
            preferences(context).edit().putBoolean(address, true).apply()
        }
    }

    fun contains(context: Context, address: String): Boolean =
        preferences(context).contains(address)

    private fun preferences(context: Context) =
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
}

/** Whether a random [address] is static: its two highest bits are set. */
internal fun isStaticRandom(address: String): Boolean =
    (address.substringBefore(':').toIntOrNull(16) ?: 0) and 0xC0 == 0xC0
