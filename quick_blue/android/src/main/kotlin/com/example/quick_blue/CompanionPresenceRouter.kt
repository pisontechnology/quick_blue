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
 * A source that sees a device. [unconfirmedCount] is how many restores and
 * checks have passed since Android reported it or it was last connected.
 */
internal data class SavedSource(
    val associationId: Int,
    val source: PresenceSource,
    val unconfirmedCount: Int = 0,
) {
    fun encode(): String = "$associationId:${source.name}:$unconfirmedCount"

    companion object {
        fun decode(encoded: String): SavedSource? {
            val parts = encoded.split(':')
            return SavedSource(
                parts[0].toIntOrNull() ?: return null,
                PresenceSource.entries.find { it.name == parts.getOrNull(1) } ?: return null,
                parts.getOrNull(2)?.toIntOrNull() ?: return null,
            )
        }
    }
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
    private val postDelayed: (delayMillis: Long, () -> Unit) -> Unit,
    private val load: () -> Set<String>,
    private val save: (Set<String>) -> Unit,
    private val isConnected: (deviceId: String) -> Boolean,
) {
    companion object {
        /** Time for an event that restarted the process to arrive first. */
        const val RESTORE_DELAY_MILLIS = 2_000L

        /** How often a restored device Android hasn't reported is checked. */
        const val UNCONFIRMED_CHECK_MILLIS = 5 * 60_000L

        /**
         * Restores and checks without a sign of the device before it counts as
         * gone: 20 minutes after one restart, or a fifth restart in a row.
         */
        const val MAX_UNCONFIRMED_COUNT = 5
    }

    // Android 16 reports BLE sightings and Bluetooth connections separately;
    // a device counts as present while any source still sees it.
    private val presentSources = mutableMapOf<Int, MutableSet<PresenceSource>>()

    // The part of [presentSources] restored from before the process restarted.
    // Android may have dropped a departure meanwhile, so these can be wrong.
    private val unconfirmedSources = mutableMapOf<Int, MutableMap<PresenceSource, Int>>()
    private var restored = false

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

    /**
     * Restores what was present before the process restarted: Android doesn't
     * report a device again while it still counts it as present.
     */
    fun onServiceCreated() {
        if (restored) return
        restored = true
        load().mapNotNull(SavedSource::decode).forEach { saved ->
            val count = saved.unconfirmedCount + 1
            if (count >= MAX_UNCONFIRMED_COUNT || addressOf(saved.associationId) == null) return@forEach
            presentSources.getOrPut(saved.associationId) { mutableSetOf() }.add(saved.source)
            unconfirmedSources.getOrPut(saved.associationId) { mutableMapOf() }[saved.source] = count
        }
        save()
        if (unconfirmedSources.isEmpty()) return
        postDelayed(RESTORE_DELAY_MILLIS) {
            presentAssociations().filter(::isUnconfirmed).forEach { associationId ->
                deliver(presence(associationId, null, true))
            }
        }
        scheduleUnconfirmedCheck()
    }

    private fun isUnconfirmed(associationId: Int) =
        presentSources[associationId].orEmpty() == unconfirmedSources[associationId]?.keys

    private fun scheduleUnconfirmedCheck() {
        postDelayed(UNCONFIRMED_CHECK_MILLIS) {
            unconfirmedSources.keys.toList().forEach(::checkUnconfirmed)
            save()
            if (unconfirmedSources.isNotEmpty()) scheduleUnconfirmedCheck()
        }
    }

    /** Counts a link that opens between checks, which a restart may end before the next. */
    fun onConnected(deviceId: String) {
        val connected = unconfirmedSources.filterKeys { addressOf(it).equals(deviceId, ignoreCase = true) }
        if (connected.isEmpty()) return
        connected.values.forEach { it.replaceAll { _, _ -> 0 } }
        save()
    }

    private fun checkUnconfirmed(associationId: Int) {
        val unconfirmed = unconfirmedSources.getValue(associationId)
        if (isDeviceConnected(associationId)) {
            unconfirmed.replaceAll { _, _ -> 0 }
            return
        }
        unconfirmed.replaceAll { _, count -> count + 1 }
        val expired = unconfirmed.filterValues { it >= MAX_UNCONFIRMED_COUNT }.keys
        if (expired.isEmpty()) return
        val sources = presentSources.getValue(associationId)
        sources.removeAll(expired)
        expired.forEach { confirm(associationId, it) }
        if (sources.isEmpty()) deliver(presence(associationId, null, false))
    }

    private fun isDeviceConnected(associationId: Int): Boolean {
        val address = addressOf(associationId) ?: knownAddresses[associationId]
        return address != null && isConnected(address)
    }

    private fun confirm(associationId: Int, source: PresenceSource) {
        val unconfirmed = unconfirmedSources[associationId] ?: return
        unconfirmed.remove(source)
        if (unconfirmed.isEmpty()) unconfirmedSources.remove(associationId)
    }

    private fun save() = save(
        presentSources.flatMap { (associationId, sources) ->
            sources.map { source ->
                SavedSource(associationId, source, unconfirmedSources[associationId]?.get(source) ?: 0).encode()
            }
        }.toSet()
    )

    fun onSourceChanged(
        associationId: Int,
        deviceId: String?,
        source: PresenceSource,
        appeared: Boolean,
    ) {
        val sources = presentSources.getOrPut(associationId) { mutableSetOf() }
        val wasPresent = sources.isNotEmpty()
        val wasUnconfirmed = isUnconfirmed(associationId)
        confirm(associationId, source)
        if (appeared) sources.add(source) else sources.remove(source)
        // The link ended with the process, and Android couldn't report that.
        if (!appeared && source == PresenceSource.BLE &&
            unconfirmedSources[associationId]?.containsKey(PresenceSource.BLUETOOTH) == true &&
            !isDeviceConnected(associationId)
        ) {
            sources.remove(PresenceSource.BLUETOOTH)
            confirm(associationId, PresenceSource.BLUETOOTH)
        }
        val present = sources.isNotEmpty()
        save()
        // A departure is still delivered when nothing was known present: a
        // process started for it has no record of the earlier arrival.
        // An arrival of a restored device is news: it may have been away.
        if (wasPresent && present && !(appeared && wasUnconfirmed)) return
        deliver(presence(associationId, deviceId, present))
    }

    fun onAssociationRemoved(associationId: Int) {
        presentSources.remove(associationId)
        unconfirmedSources.remove(associationId)
        save()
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
