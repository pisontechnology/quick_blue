package com.example.quick_blue

import android.bluetooth.BluetoothDevice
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
