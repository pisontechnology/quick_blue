package com.example.quick_blue

import PlatformCompanionPresence
import android.companion.AssociationInfo
import android.companion.CompanionDeviceManager
import android.companion.CompanionDeviceService
import android.companion.DevicePresenceEvent
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.annotation.RequiresApi
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.view.FlutterCallbackInformation

object QuickBlueCompanion {
    /**
     * Called with the engine started to deliver companion presence while no
     * app engine listens, before its Dart entry point runs. Register the app's
     * own platform channels here: GeneratedPluginRegistrant only covers
     * plugins.
     */
    @JvmStatic
    var onBackgroundEngineCreated: ((FlutterEngine) -> Unit)? = null
}

internal enum class PresenceSource { BLE, BLUETOOTH, SELF_MANAGED, COMBINED }

/**
 * Sends companion presence changes to the engine that listens for them: an
 * app engine if one does, otherwise a background engine started from the
 * registered entry point. Everything here runs on the main thread.
 */
internal object CompanionPresenceDispatcher {
    private const val TAG = "QuickBlueCompanion"
    private const val PREFERENCES = "com.pison.quick_blue.companion_presence"
    private const val ENTRY_POINT_KEY = "entry_point_handle"

    private val mainHandler = Handler(Looper.getMainLooper())

    // Android 16 reports BLE sightings and Bluetooth connections separately;
    // a device counts as present while any source still sees it.
    private val presentSources = mutableMapOf<Int, MutableSet<PresenceSource>>()

    private var appListener: QuickBluePlugin? = null
    private var backgroundEngine: FlutterEngine? = null
    private var backgroundListener: QuickBluePlugin? = null
    private val pendingForBackground = mutableListOf<PlatformCompanionPresence>()

    fun setEntryPoint(context: Context, callbackHandle: Long?) {
        val editor = preferences(context).edit()
        if (callbackHandle == null) {
            editor.remove(ENTRY_POINT_KEY)
        } else {
            editor.putLong(ENTRY_POINT_KEY, callbackHandle)
        }
        editor.apply()
    }

    fun listen(plugin: QuickBluePlugin) {
        val engine = backgroundEngine
        if (engine != null && engine.plugins.get(QuickBluePlugin::class.java) === plugin) {
            backgroundListener = plugin
            pendingForBackground.forEach(plugin::sendCompanionPresence)
            pendingForBackground.clear()
            return
        }

        appListener = plugin
        // Two engines would each hold their own GATT connection to the same
        // device, so the app engine takes over from the background one.
        stopBackgroundEngine()
        presentSources.filterValues { it.isNotEmpty() }.keys.forEach { associationId ->
            plugin.sendCompanionPresence(presence(plugin.context, associationId, null, true))
        }
    }

    fun detach(plugin: QuickBluePlugin) {
        if (appListener === plugin) appListener = null
        if (backgroundListener === plugin) backgroundListener = null
    }

    fun stopBackgroundEngine() {
        val engine = backgroundEngine ?: return
        backgroundEngine = null
        backgroundListener = null
        pendingForBackground.clear()
        // Posted so a stop requested by the engine itself can reply first.
        mainHandler.post { engine.destroy() }
    }

    fun onSourceChanged(
        context: Context,
        associationId: Int,
        deviceId: String?,
        source: PresenceSource,
        appeared: Boolean,
    ) {
        val sources = presentSources.getOrPut(associationId) { mutableSetOf() }
        val wasPresent = sources.isNotEmpty()
        if (appeared) sources.add(source) else sources.remove(source)
        val present = sources.isNotEmpty()
        if (wasPresent && present) return
        deliver(context, presence(context, associationId, deviceId, present))
    }

    fun onAssociationRemoved(context: Context, associationId: Int) {
        presentSources.remove(associationId)
        deliver(context, presence(context, associationId, null, false))
    }

    private fun deliver(context: Context, presence: PlatformCompanionPresence) {
        val listener = appListener ?: backgroundListener
        if (listener != null) {
            listener.sendCompanionPresence(presence)
            return
        }
        if (backgroundEngine == null) {
            if (!presence.present) return
            startBackgroundEngine(context)
            if (backgroundEngine == null) return
        }
        pendingForBackground.add(presence)
    }

    private fun startBackgroundEngine(context: Context) {
        val callbackHandle = preferences(context).getLong(ENTRY_POINT_KEY, 0L)
        val callback = if (callbackHandle == 0L) null else {
            FlutterCallbackInformation.lookupCallbackInformation(callbackHandle)
        }
        if (callback == null) {
            Log.w(TAG, "No entry point registered for companion presence")
            return
        }

        val applicationContext = context.applicationContext
        val engine = FlutterEngine(applicationContext)
        backgroundEngine = engine
        QuickBlueCompanion.onBackgroundEngineCreated?.invoke(engine)
        engine.dartExecutor.executeDartCallback(
            DartExecutor.DartCallback(
                applicationContext.assets,
                FlutterInjector.instance().flutterLoader().findAppBundlePath(),
                callback,
            )
        )
    }

    private fun presence(
        context: Context,
        associationId: Int,
        deviceId: String?,
        present: Boolean,
    ) = PlatformCompanionPresence(
        associationId = associationId.toLong(),
        deviceId = deviceId ?: macAddressOf(context, associationId),
        present = present,
    )

    private fun macAddressOf(context: Context, associationId: Int): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return null
        val manager = context.getSystemService(Context.COMPANION_DEVICE_SERVICE) as CompanionDeviceManager
        return manager.myAssociations
            .firstOrNull { it.id == associationId }
            ?.deviceMacAddress
            ?.toString()
    }

    private fun preferences(context: Context) =
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
}

/**
 * Bound by the system while an observed companion device is present, which
 * also starts the app's process if it isn't running.
 */
@RequiresApi(Build.VERSION_CODES.TIRAMISU)
class QuickBlueCompanionService : CompanionDeviceService() {
    @RequiresApi(Build.VERSION_CODES.BAKLAVA)
    override fun onDevicePresenceEvent(event: DevicePresenceEvent) {
        val associationId = event.associationId
        val (source, appeared) = when (event.event) {
            DevicePresenceEvent.EVENT_BLE_APPEARED -> PresenceSource.BLE to true
            DevicePresenceEvent.EVENT_BLE_DISAPPEARED -> PresenceSource.BLE to false
            DevicePresenceEvent.EVENT_BT_CONNECTED -> PresenceSource.BLUETOOTH to true
            DevicePresenceEvent.EVENT_BT_DISCONNECTED -> PresenceSource.BLUETOOTH to false
            DevicePresenceEvent.EVENT_SELF_MANAGED_APPEARED -> PresenceSource.SELF_MANAGED to true
            DevicePresenceEvent.EVENT_SELF_MANAGED_DISAPPEARED -> PresenceSource.SELF_MANAGED to false
            else -> {
                CompanionPresenceDispatcher.onAssociationRemoved(this, associationId)
                return
            }
        }
        CompanionPresenceDispatcher.onSourceChanged(this, associationId, null, source, appeared)
    }

    // Android 16 may still call these alongside onDevicePresenceEvent, which
    // already covers them there.
    @Deprecated("Replaced by onDevicePresenceEvent on Android 16")
    override fun onDeviceAppeared(associationInfo: AssociationInfo) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) return
        CompanionPresenceDispatcher.onSourceChanged(
            this,
            associationInfo.id,
            associationInfo.deviceMacAddress?.toString(),
            PresenceSource.COMBINED,
            true,
        )
    }

    @Deprecated("Replaced by onDevicePresenceEvent on Android 16")
    override fun onDeviceDisappeared(associationInfo: AssociationInfo) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) return
        CompanionPresenceDispatcher.onSourceChanged(
            this,
            associationInfo.id,
            associationInfo.deviceMacAddress?.toString(),
            PresenceSource.COMBINED,
            false,
        )
    }
}
