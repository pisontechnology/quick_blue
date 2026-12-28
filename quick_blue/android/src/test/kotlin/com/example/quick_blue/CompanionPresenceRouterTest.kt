package com.example.quick_blue

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CompanionPresenceRouterTest {
    private class Listener(val name: String) {
        val received = mutableListOf<PlatformCompanionPresence>()
    }

    private class FakeEngine : BackgroundPresenceEngine<Listener> {
        override var canStart = true
        var starts = 0
        var destroys = 0
        var listener: Listener? = null

        override fun start(): Boolean {
            if (!canStart) return false
            starts++
            listener = Listener("background $starts")
            return true
        }

        override fun owns(listener: Listener): Boolean = this.listener === listener

        override fun destroy() {
            destroys++
            listener = null
        }
    }

    private val engine = FakeEngine()
    private var saved = emptySet<String>()
    private val connected = mutableSetOf<String>()
    private val posted = mutableListOf<() -> Unit>()
    private val delayed = mutableListOf<Pair<Long, () -> Unit>>()
    private val addresses = mutableMapOf(1 to "aa:bb:cc:dd:ee:01", 2 to "aa:bb:cc:dd:ee:02")
    private var router = newRouter()

    private fun newRouter() = CompanionPresenceRouter(
        backgroundEngine = engine,
        send = { listener: Listener, presence -> listener.received.add(presence) },
        addressOf = { addresses[it] },
        post = { posted.add(it) },
        postDelayed = { delayMillis, action -> delayed.add(delayMillis to action) },
        load = { saved },
        save = { saved = it },
        isConnected = { it in connected },
    )

    private fun runPosted() {
        while (posted.isNotEmpty()) posted.removeAt(0).invoke()
    }

    private fun runDelayed(delayMillis: Long) {
        val due = delayed.filter { it.first == delayMillis }
        delayed.removeAll(due)
        due.forEach { it.second() }
    }

    private fun restartWith(vararg sources: String) {
        saved = sources.toSet()
        router.onServiceCreated()
    }

    private fun runRestore() = runDelayed(CompanionPresenceRouter.RESTORE_DELAY_MILLIS)

    private fun runUnconfirmedCheck() =
        runDelayed(CompanionPresenceRouter.UNCONFIRMED_CHECK_MILLIS)

    private fun runUntilExpired() = repeat(4) { runUnconfirmedCheck() }

    private fun presence(associationId: Int, present: Boolean) = PlatformCompanionPresence(
        associationId = associationId.toLong(),
        deviceId = addresses[associationId],
        present = present,
    )

    @Test
    fun `an app listener receives presence changes without a background engine`() {
        val app = Listener("app")
        router.listen(app)

        router.onSourceChanged(1, null, PresenceSource.COMBINED, true)
        router.onSourceChanged(1, null, PresenceSource.COMBINED, false)

        assertEquals(listOf(presence(1, true), presence(1, false)), app.received)
        assertEquals(0, engine.starts)
    }

    @Test
    fun `a device stays present while any source still sees it`() {
        val app = Listener("app")
        router.listen(app)

        router.onSourceChanged(1, null, PresenceSource.BLE, true)
        router.onSourceChanged(1, null, PresenceSource.BLUETOOTH, true)
        router.onSourceChanged(1, null, PresenceSource.BLE, false)
        router.onSourceChanged(1, null, PresenceSource.BLUETOOTH, false)

        assertEquals(listOf(presence(1, true), presence(1, false)), app.received)
    }

    @Test
    fun `an arrival with no listener starts a background engine that receives it once listening`() {
        router.onSourceChanged(1, null, PresenceSource.COMBINED, true)
        assertEquals(1, engine.starts)

        val background = engine.listener!!
        router.listen(background)
        router.onSourceChanged(1, null, PresenceSource.COMBINED, false)

        assertEquals(listOf(presence(1, true), presence(1, false)), background.received)
    }

    @Test
    fun `a departure with no listener does not start a background engine`() {
        router.onSourceChanged(1, null, PresenceSource.COMBINED, false)

        assertEquals(0, engine.starts)
    }

    @Test
    fun `an arrival is dropped when no background engine can start`() {
        engine.canStart = false
        router.onSourceChanged(1, null, PresenceSource.COMBINED, true)

        val app = Listener("app")
        router.listen(app)

        assertEquals("the app learns the device is present", listOf(presence(1, true)), app.received)
    }

    @Test
    fun `an app listener takes over from the background engine and is told what is present`() {
        router.onSourceChanged(1, null, PresenceSource.COMBINED, true)
        val background = engine.listener!!
        router.listen(background)

        val app = Listener("app")
        router.listen(app)
        router.onSourceChanged(2, null, PresenceSource.COMBINED, true)
        runPosted()

        assertEquals(1, engine.destroys)
        assertEquals(listOf(presence(1, true), presence(2, true)), app.received)
        assertEquals(listOf(presence(1, true)), background.received)
    }

    @Test
    fun `a background engine takes over present devices when the app listener goes away`() {
        val app = Listener("app")
        router.listen(app)
        router.onSourceChanged(1, null, PresenceSource.COMBINED, true)

        router.stopListening(app)
        assertEquals("the handoff waits for the app engine to finish detaching", 0, engine.starts)
        runPosted()

        assertEquals(1, engine.starts)
        val background = engine.listener!!
        router.listen(background)
        assertEquals(listOf(presence(1, true)), background.received)
    }

    @Test
    fun `only the app listener hands over, and only present devices`() {
        val app = Listener("app")
        router.listen(app)
        router.onSourceChanged(1, null, PresenceSource.COMBINED, true)
        router.onSourceChanged(2, null, PresenceSource.COMBINED, true)
        router.onSourceChanged(2, null, PresenceSource.COMBINED, false)

        assertTrue(router.handsOver(app, "AA:BB:CC:DD:EE:01"))
        assertFalse(router.handsOver(app, "AA:BB:CC:DD:EE:02"))
        assertFalse(router.handsOver(Listener("other"), "AA:BB:CC:DD:EE:01"))

        engine.canStart = false
        assertFalse(router.handsOver(app, "AA:BB:CC:DD:EE:01"))
    }

    @Test
    fun `an app listener that returns before the handoff runs keeps the devices`() {
        val app = Listener("app")
        router.listen(app)
        router.onSourceChanged(1, null, PresenceSource.COMBINED, true)

        router.stopListening(app)
        router.listen(app)
        runPosted()

        assertEquals(0, engine.starts)
        assertEquals(listOf(presence(1, true), presence(1, true)), app.received)
    }

    @Test
    fun `presence queued while the background engine stops starts a new one`() {
        router.onSourceChanged(1, null, PresenceSource.COMBINED, true)
        val first = engine.listener!!
        router.listen(first)
        router.onSourceChanged(1, null, PresenceSource.COMBINED, false)

        router.stopListening(first)
        router.stopBackgroundEngine()
        router.onSourceChanged(1, null, PresenceSource.COMBINED, true)
        assertEquals("the stop replies before the engine is destroyed", 0, engine.destroys)
        runPosted()

        assertEquals(1, engine.destroys)
        assertEquals(2, engine.starts)
        val second = engine.listener!!
        router.listen(second)
        assertEquals(listOf(presence(1, true)), second.received)
        assertEquals(listOf(presence(1, true), presence(1, false)), first.received)
    }

    @Test
    fun `a background engine that never listened is not restarted`() {
        router.onSourceChanged(1, null, PresenceSource.COMBINED, true)
        router.stopBackgroundEngine()
        runPosted()

        assertEquals(1, engine.starts)
        assertEquals(1, engine.destroys)
    }

    @Test
    fun `a stopping background engine that listens receives nothing`() {
        router.onSourceChanged(1, null, PresenceSource.COMBINED, true)
        val background = engine.listener!!
        router.stopBackgroundEngine()

        router.listen(background)

        assertTrue(background.received.isEmpty())
    }

    @Test
    fun `a removed association reaches the listener with its last known address`() {
        val app = Listener("app")
        router.listen(app)
        router.onSourceChanged(1, null, PresenceSource.BLE, true)

        addresses.remove(1)
        router.onAssociationRemoved(1)

        assertEquals(
            PlatformCompanionPresence(
                associationId = 1,
                deviceId = "aa:bb:cc:dd:ee:01",
                present = false,
            ),
            app.received.last(),
        )
    }

    @Test
    fun `an address reported with the event is used over the association lookup`() {
        val app = Listener("app")
        router.listen(app)

        router.onSourceChanged(1, "11:22:33:44:55:66", PresenceSource.COMBINED, true)

        assertEquals("11:22:33:44:55:66", app.received.single().deviceId)
    }

    @Test
    fun `what is present is saved until it leaves`() {
        router.onSourceChanged(1, null, PresenceSource.BLE, true)
        router.onSourceChanged(1, null, PresenceSource.BLUETOOTH, true)
        assertEquals(setOf("1:BLE:0", "1:BLUETOOTH:0"), saved)

        router.onSourceChanged(1, null, PresenceSource.BLE, false)
        assertEquals(setOf("1:BLUETOOTH:0"), saved)

        router.onAssociationRemoved(1)
        assertEquals(emptySet<String>(), saved)
    }

    @Test
    fun `a device present before a restart starts a background engine without an event`() {
        restartWith("1:BLE:0")
        assertEquals("an event may be on its way", 0, engine.starts)
        runRestore()

        assertEquals(1, engine.starts)
        val background = engine.listener!!
        router.listen(background)
        assertEquals(listOf(presence(1, true)), background.received)
    }

    @Test
    fun `a restart with nothing present starts nothing`() {
        restartWith()

        assertTrue(delayed.isEmpty())
        assertEquals(0, engine.starts)
    }

    @Test
    fun `a restored device whose association is gone is ignored`() {
        restartWith("3:BLE:0", "x:BLE:0", "1:UNKNOWN:0")

        assertTrue(delayed.isEmpty())
    }

    @Test
    fun `a restored device nothing confirms is reported gone`() {
        restartWith("1:BLE:0")
        runRestore()
        val background = engine.listener!!
        router.listen(background)

        repeat(3) { runUnconfirmedCheck() }
        assertEquals("time for a few tries", listOf(presence(1, true)), background.received)
        runUnconfirmedCheck()

        assertEquals(listOf(presence(1, true), presence(1, false)), background.received)
        assertEquals(emptySet<String>(), saved)
        assertTrue("no more checks", delayed.isEmpty())
    }

    @Test
    fun `a restored device stays present while connected`() {
        restartWith("1:BLE:0")
        runRestore()
        val background = engine.listener!!
        router.listen(background)

        connected.add("aa:bb:cc:dd:ee:01")
        runUntilExpired()
        assertEquals(listOf(presence(1, true)), background.received)

        connected.clear()
        repeat(4) { runUnconfirmedCheck() }
        assertEquals("the wait starts over", listOf(presence(1, true)), background.received)
        runUnconfirmedCheck()
        assertEquals(listOf(presence(1, true), presence(1, false)), background.received)
    }

    @Test
    fun `a restored device that Android reports stays present`() {
        restartWith("1:BLE:0")
        router.onSourceChanged(1, null, PresenceSource.BLE, true)
        val background = engine.listener!!
        router.listen(background)

        runRestore()
        runUntilExpired()

        assertEquals(1, engine.starts)
        assertEquals(listOf(presence(1, true)), background.received)
        assertEquals(setOf("1:BLE:0"), saved)
    }

    @Test
    fun `a departure that restarted the process starts no background engine`() {
        restartWith("1:BLE:0")
        router.onSourceChanged(1, null, PresenceSource.BLE, false)
        runRestore()
        runUnconfirmedCheck()

        assertEquals(0, engine.starts)
        assertEquals(emptySet<String>(), saved)
    }

    @Test
    fun `an arrival of a restored device is delivered again`() {
        restartWith("1:BLE:0")
        runRestore()
        val background = engine.listener!!
        router.listen(background)

        router.onSourceChanged(1, null, PresenceSource.BLE, true)

        assertEquals(listOf(presence(1, true), presence(1, true)), background.received)
    }

    @Test
    fun `a restored source nothing confirms does not outlast a reported one`() {
        restartWith("1:BLE:0", "1:BLUETOOTH:0")
        router.onSourceChanged(1, null, PresenceSource.BLE, true)
        val background = engine.listener!!
        router.listen(background)

        runUntilExpired()
        assertEquals(setOf("1:BLE:0"), saved)
        router.onSourceChanged(1, null, PresenceSource.BLE, false)

        assertEquals(listOf(presence(1, true), presence(1, false)), background.received)
    }

    @Test
    fun `a restored device stays present when one of its sources leaves`() {
        restartWith("1:BLE:0", "1:BLUETOOTH:0")
        router.onSourceChanged(1, null, PresenceSource.BLUETOOTH, false)
        runRestore()

        assertEquals(1, engine.starts)
        assertEquals(setOf("1:BLE:1"), saved)
    }

    @Test
    fun `a service created again in the same process restores nothing`() {
        router.onServiceCreated()
        restartWith("1:BLE:0")

        assertTrue(delayed.isEmpty())
    }

    @Test
    fun `an app engine listening after a restart is told what was present`() {
        restartWith("1:BLE:0")
        val app = Listener("app")
        router.listen(app)

        assertEquals(listOf(presence(1, true)), app.received)
        assertEquals(0, engine.starts)
    }

    @Test
    fun `restarting again does not start the wait over`() {
        restartWith("1:BLE:0")
        repeat(3) { runUnconfirmedCheck() }
        assertEquals(setOf("1:BLE:4"), saved)

        delayed.clear()
        router = newRouter()
        router.onServiceCreated()

        assertTrue(delayed.isEmpty())
        assertEquals(emptySet<String>(), saved)
    }

    @Test
    fun `a process that keeps restarting stops restoring the device`() {
        saved = setOf("1:BLE:0")
        repeat(10) {
            delayed.clear()
            engine.listener = null
            router = newRouter()
            router.onServiceCreated()
            runRestore()
        }

        assertEquals(4, engine.starts)
    }

    @Test
    fun `a restored device found connected is restored again after later restarts`() {
        restartWith("1:BLE:4")
        assertTrue(delayed.isEmpty())

        router = newRouter()
        restartWith("1:BLE:3")
        connected.add("aa:bb:cc:dd:ee:01")
        runUnconfirmedCheck()

        assertEquals(setOf("1:BLE:0"), saved)
    }

    @Test
    fun `a device that connects after every restart is always restored`() {
        saved = setOf("1:BLE:0", "2:BLE:0")
        repeat(10) {
            delayed.clear()
            router = newRouter()
            router.onServiceCreated()
            router.onConnected("AA:BB:CC:DD:EE:01")
        }

        assertEquals(setOf("1:BLE:0"), saved)
    }

    @Test
    fun `a departure of one source keeps a device whose link is still open`() {
        restartWith("1:BLE:0", "1:BLUETOOTH:0")
        connected.add("aa:bb:cc:dd:ee:01")

        router.onSourceChanged(1, null, PresenceSource.BLE, false)

        assertEquals(setOf("1:BLUETOOTH:1"), saved)
    }

    @Test
    fun `a departure is not hidden by a link that ended with the process`() {
        restartWith("1:BLE:0", "1:BLUETOOTH:0")
        runRestore()
        val background = engine.listener!!
        router.listen(background)

        router.onSourceChanged(1, null, PresenceSource.BLE, false)

        assertEquals(listOf(presence(1, true), presence(1, false)), background.received)
    }

    @Test
    fun `restored devices are confirmed one by one`() {
        restartWith("1:BLE:0", "2:BLE:0")
        router.onSourceChanged(1, null, PresenceSource.BLE, true)
        val background = engine.listener!!
        router.listen(background)
        runRestore()

        runUntilExpired()

        assertEquals(
            listOf(presence(1, true), presence(2, true), presence(2, false)),
            background.received,
        )
        assertEquals(setOf("1:BLE:0"), saved)
    }

    @Test
    fun `an association removed before it is confirmed is not reported gone twice`() {
        restartWith("1:BLE:0")
        val app = Listener("app")
        router.listen(app)

        router.onAssociationRemoved(1)
        runRestore()
        runUntilExpired()

        assertEquals(listOf(presence(1, true), presence(1, false)), app.received)
    }
}
