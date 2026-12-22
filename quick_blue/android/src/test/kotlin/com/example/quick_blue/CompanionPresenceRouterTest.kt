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
    private val posted = mutableListOf<() -> Unit>()
    private val addresses = mutableMapOf(1 to "aa:bb:cc:dd:ee:01", 2 to "aa:bb:cc:dd:ee:02")
    private val router = CompanionPresenceRouter(
        backgroundEngine = engine,
        send = { listener: Listener, presence -> listener.received.add(presence) },
        addressOf = { addresses[it] },
        post = { posted.add(it) },
    )

    private fun runPosted() {
        while (posted.isNotEmpty()) posted.removeAt(0).invoke()
    }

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
}
