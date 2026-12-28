package com.example.quick_blue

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

/** Process-wide presence routing shared by the plugin and the service. */
internal object CompanionPresenceDispatcher {
    private const val TAG = "QuickBlueCompanion"

    // Kept stable so an entry point stored by an earlier app version still
    // wakes the updated app.
    private const val PREFERENCES = "com.pison.quick_blue.companion_presence"
    private const val ENTRY_POINT_KEY = "entry_point_handle"
    private const val PRESENT_SOURCES_KEY = "present_sources"

    private lateinit var applicationContext: Context

    private val router = CompanionPresenceRouter(
        backgroundEngine = FlutterPresenceEngine(),
        send = { plugin: QuickBluePlugin, presence -> plugin.sendCompanionPresence(presence) },
        addressOf = ::associatedMacAddress,
        post = { action -> Handler(Looper.getMainLooper()).post(action) },
        postDelayed = { delayMillis, action ->
            Handler(Looper.getMainLooper()).postDelayed(action, delayMillis)
        },
        load = {
            preferences(applicationContext).getStringSet(PRESENT_SOURCES_KEY, null).orEmpty()
        },
        save = { sources ->
            preferences(applicationContext).edit().putStringSet(PRESENT_SOURCES_KEY, sources).apply()
        },
        isConnected = AndroidGattBroker::isConnected,
    )

    fun router(context: Context): CompanionPresenceRouter<QuickBluePlugin> {
        applicationContext = context.applicationContext
        return router
    }

    fun onConnected(deviceId: String) = router.onConnected(deviceId)

    fun setEntryPoint(context: Context, callbackHandle: Long?) {
        val editor = preferences(context).edit()
        if (callbackHandle == null) {
            editor.remove(ENTRY_POINT_KEY)
        } else {
            editor.putLong(ENTRY_POINT_KEY, callbackHandle)
        }
        editor.apply()
    }

    private fun associatedMacAddress(associationId: Int): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return null
        val manager = applicationContext.getSystemService(Context.COMPANION_DEVICE_SERVICE)
            as CompanionDeviceManager
        return manager.myAssociations
            .firstOrNull { it.id == associationId }
            ?.deviceMacAddress
            ?.toString()
    }

    private fun preferences(context: Context) =
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)

    private class FlutterPresenceEngine : BackgroundPresenceEngine<QuickBluePlugin> {
        private var engine: FlutterEngine? = null

        override val canStart: Boolean
            get() = preferences(applicationContext).contains(ENTRY_POINT_KEY)

        override fun start(): Boolean {
            val context = applicationContext
            val callbackHandle = preferences(context).getLong(ENTRY_POINT_KEY, 0L)
            if (callbackHandle == 0L) {
                Log.w(TAG, "No entry point registered for companion presence")
                return false
            }

            // In a process started for the service, nothing has loaded
            // Flutter's native library yet, which the callback lookup needs.
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(context)
            loader.ensureInitializationComplete(context, null)

            val callback = FlutterCallbackInformation.lookupCallbackInformation(callbackHandle)
            if (callback == null) {
                Log.w(TAG, "The companion presence entry point no longer exists")
                return false
            }

            val engine = FlutterEngine(context)
            this.engine = engine
            QuickBlueCompanion.onBackgroundEngineCreated?.invoke(engine)
            engine.dartExecutor.executeDartCallback(
                DartExecutor.DartCallback(context.assets, loader.findAppBundlePath(), callback)
            )
            return true
        }

        override fun owns(listener: QuickBluePlugin): Boolean =
            engine?.plugins?.get(QuickBluePlugin::class.java) === listener

        override fun destroy() {
            // An app engine taking over attaches to the links this one leaves.
            (engine?.plugins?.get(QuickBluePlugin::class.java) as? QuickBluePlugin)
                ?.keepsLinksOnDetach = true
            engine?.destroy()
            engine = null
        }
    }
}

internal class CompanionPresenceListener(
    private val startListening: () -> Unit,
    private val stopListening: () -> Unit,
) : CompanionPresenceStreamHandler() {
    private var eventSink: PigeonEventSink<PlatformCompanionPresence>? = null

    override fun onListen(p0: Any?, sink: PigeonEventSink<PlatformCompanionPresence>) {
        eventSink = sink
        startListening()
    }

    override fun onCancel(p0: Any?) {
        eventSink = null
        stopListening()
    }

    fun onCompanionPresence(presence: PlatformCompanionPresence) {
        eventSink?.success(presence)
    }

    fun onEventsDone() {
        eventSink?.endOfStream()
        eventSink = null
        stopListening()
    }
}

/**
 * Bound by the system while an observed companion device is present, which
 * also starts the app's process if it isn't running.
 */
@RequiresApi(Build.VERSION_CODES.TIRAMISU)
class QuickBlueCompanionService : CompanionDeviceService() {
    private companion object {
        // DevicePresenceEvent.EVENT_ASSOCIATION_REMOVED, added in API 36.1.
        const val EVENT_ASSOCIATION_REMOVED = 6
    }

    private val router get() = CompanionPresenceDispatcher.router(this)

    override fun onCreate() {
        super.onCreate()
        router.onServiceCreated()
    }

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
            EVENT_ASSOCIATION_REMOVED -> {
                router.onAssociationRemoved(associationId)
                return
            }
            else -> return
        }
        router.onSourceChanged(associationId, null, source, appeared)
    }

    // Android 16 may still call these alongside onDevicePresenceEvent, which
    // already covers them there.
    @Deprecated("Replaced by onDevicePresenceEvent on Android 16")
    override fun onDeviceAppeared(associationInfo: AssociationInfo) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) return
        router.onSourceChanged(
            associationInfo.id,
            associationInfo.deviceMacAddress?.toString(),
            PresenceSource.COMBINED,
            true,
        )
    }

    @Deprecated("Replaced by onDevicePresenceEvent on Android 16")
    override fun onDeviceDisappeared(associationInfo: AssociationInfo) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) return
        router.onSourceChanged(
            associationInfo.id,
            associationInfo.deviceMacAddress?.toString(),
            PresenceSource.COMBINED,
            false,
        )
    }
}
