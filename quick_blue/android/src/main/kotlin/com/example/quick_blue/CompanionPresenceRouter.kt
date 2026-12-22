package com.example.quick_blue

internal enum class PresenceSource { BLE, BLUETOOTH, SELF_MANAGED, COMBINED }

/** The Flutter engine that handles presence while no app engine listens. */
internal interface BackgroundPresenceEngine<Listener> {
    /** Whether an entry point is registered to start. */
    val canStart: Boolean

    /** Starts the engine's Dart entry point; false when none could start. */
    fun start(): Boolean

    fun owns(listener: Listener): Boolean

    fun destroy()
}

/**
 * Sends companion presence changes to the engine that listens for them: an
 * app engine if one does, otherwise a background engine started for them.
 *
 * Not synchronized: production confines every call, and everything [post]
 * runs, to the main thread.
 */
internal class CompanionPresenceRouter<Listener : Any>(
    private val backgroundEngine: BackgroundPresenceEngine<Listener>,
    private val send: (Listener, PlatformCompanionPresence) -> Unit,
    private val addressOf: (associationId: Int) -> String?,
    private val post: (() -> Unit) -> Unit,
) {
    // Android 16 reports BLE sightings and Bluetooth connections separately;
    // a device counts as present while any source still sees it.
    private val presentSources = mutableMapOf<Int, MutableSet<PresenceSource>>()

    // A removed association no longer has an address to look up.
    private val knownAddresses = mutableMapOf<Int, String>()

    private var appListener: Listener? = null
    private var backgroundListener: Listener? = null
    private var backgroundEngineRunning = false
    private var backgroundEngineListened = false
    private var stoppingBackgroundEngine = false
    private val pendingForBackground = mutableListOf<PlatformCompanionPresence>()

    fun listen(listener: Listener) {
        if (backgroundEngineRunning && backgroundEngine.owns(listener)) {
            if (stoppingBackgroundEngine) return
            backgroundListener = listener
            backgroundEngineListened = true
            pendingForBackground.forEach { send(listener, it) }
            pendingForBackground.clear()
            return
        }

        appListener = listener
        // Only one engine handles a present device: the app engine takes over
        // from the background one, which would otherwise keep syncing with it.
        stopBackgroundEngine()
        presentAssociations().forEach { associationId ->
            send(listener, presence(associationId, null, true))
        }
    }

    /** Whether a background engine takes [deviceId] over once [listener] goes away. */
    fun handsOver(listener: Listener, deviceId: String): Boolean =
        appListener === listener && backgroundEngine.canStart &&
            presentAssociations().any { knownAddresses[it].equals(deviceId, ignoreCase = true) }

    /** The listener's Dart stopped listening, or its engine went away. */
    fun stopListening(listener: Listener) {
        if (backgroundListener === listener) backgroundListener = null
        if (appListener !== listener) return
        appListener = null
        // The app engine had the present devices, and Android won't report
        // them again until they leave, so a background engine takes over.
        // Posted so a detaching app engine releases its connections first.
        post {
            if (appListener != null) return@post
            presentAssociations().forEach { associationId ->
                deliver(presence(associationId, null, true))
            }
        }
    }

    fun stopBackgroundEngine() {
        if (!backgroundEngineRunning || stoppingBackgroundEngine) return
        stoppingBackgroundEngine = true
        backgroundListener = null
        // Posted so a stop requested by the engine itself can reply first.
        // Until then presence changes queue in pendingForBackground.
        post {
            backgroundEngine.destroy()
            backgroundEngineRunning = false
            stoppingBackgroundEngine = false
            // A device that came back while the engine wound down would
            // otherwise wait until it leaves and returns again. An engine
            // that never listened failed to start, so it isn't retried.
            val restart = backgroundEngineListened &&
                appListener == null &&
                pendingForBackground.any { it.present }
            backgroundEngineListened = false
            pendingForBackground.clear()
            if (restart) {
                presentAssociations().forEach { associationId ->
                    deliver(presence(associationId, null, true))
                }
            }
        }
    }

    fun onSourceChanged(
        associationId: Int,
        deviceId: String?,
        source: PresenceSource,
        appeared: Boolean,
    ) {
        val sources = presentSources.getOrPut(associationId) { mutableSetOf() }
        val wasPresent = sources.isNotEmpty()
        if (appeared) sources.add(source) else sources.remove(source)
        val present = sources.isNotEmpty()
        // A departure is still delivered when nothing was known present: a
        // process started for it has no record of the earlier arrival.
        if (wasPresent && present) return
        deliver(presence(associationId, deviceId, present))
    }

    fun onAssociationRemoved(associationId: Int) {
        presentSources.remove(associationId)
        deliver(presence(associationId, null, false))
        knownAddresses.remove(associationId)
    }

    private fun presentAssociations() =
        presentSources.filterValues { it.isNotEmpty() }.keys.toList()

    private fun deliver(presence: PlatformCompanionPresence) {
        val listener = appListener ?: backgroundListener
        if (listener != null) {
            send(listener, presence)
            return
        }
        if (!backgroundEngineRunning) {
            if (!presence.present) return
            if (!backgroundEngine.start()) return
            backgroundEngineRunning = true
        }
        pendingForBackground.add(presence)
    }

    private fun presence(
        associationId: Int,
        deviceId: String?,
        present: Boolean,
    ): PlatformCompanionPresence {
        val address = deviceId
            ?: addressOf(associationId)
            ?: knownAddresses[associationId]
        if (address != null) knownAddresses[associationId] = address
        return PlatformCompanionPresence(
            associationId = associationId.toLong(),
            deviceId = address,
            present = present,
        )
    }
}
