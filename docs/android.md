---
type: "Reference"
title: "Android companion association"
description: "Keep companion UI separate from BLE connections, check OS support and route presence wake-ups."
tags: ["android", "companion", "presence"]

sources: [{"id": "source1", "resource": "../quick_blue_core/lib/src/quick_blue.dart"}, {"id": "source2", "resource": "../quick_blue_platform_interface/lib/models.dart"}, {"id": "source3", "resource": "../quick_blue/test/quick_blue_android_test.dart"}, {"id": "source4", "resource": "../quick_blue/android/src/main/kotlin/com/example/quick_blue/QuickBluePlugin.kt"}, {"id": "presence-api", "resource": "../quick_blue/lib/src/companion_presence.dart"}, {"id": "presence-router", "resource": "../quick_blue/android/src/main/kotlin/com/example/quick_blue/CompanionPresenceRouter.kt"}, {"id": "presence-handoff", "resource": "../quick_blue/android/src/main/kotlin/com/example/quick_blue/AndroidGattBroker.kt"}, {"id": "presence-tests", "resource": "../quick_blue/android/src/test/kotlin/com/example/quick_blue/CompanionPresenceRouterTest.kt"}, {"id": "known-devices", "resource": "../quick_blue/android/src/test/kotlin/com/example/quick_blue/CompanionKnownDevicesTest.kt"}]
---

# Android companion association

Use `QuickBlue.companion` for Android companion-device association, not as a
replacement for normal BLE scanning or GATT ownership. Check `isSupported()`
before offering Android-only association UI. Support depends on OS capabilities.

Dart fragment in an async function:

```dart
if (await QuickBlue.companion.isSupported()) {
  final associations = await QuickBlue.companion.associations();
  print('associated devices: ${associations.length}');
}
```

The facade also exposes `associate(CompanionAssociationRequest(...))` and
`disassociate(associationId)`. Select request filters appropriate to your product;
an association does not replace `device.connect()` or permissions setup.
Dart method-channel tests verify result mapping, not the user's system picker on
hardware.[^source3]

A single-device request (the default) whose filter names a `deviceId` that is
already bonded or connected asks Android for that address alone. Android then
offers the device from its bonded and connected devices without waiting for an
advertisement; a connected device has usually stopped advertising, so a BLE
scan would not find it. The filter's other fields and the request's other
filters describe advertisements and are not applied in that case, and a bonded
device is offered even when it is out of range. Every other request is
answered by a BLE scan with the filters given. JVM tests cover which named
devices count as known, not Android's lookup.[^known-devices]

## Companion device presence

`CompanionPresence`, exported by `package:quick_blue/quick_blue.dart`, has
Android report an associated device coming into and going out of range, and
start the app's process for it. It is supported wherever association is
(Android 13+). `startObserving(associationId)` uses Android 16's
`ObservingDevicePresenceRequest` and the address overload on Android 13-15.[^presence-api]

Presence changes go to the engine listening to `CompanionPresence.events`. With
no engine listening, a device coming into range starts a background engine that
runs the top-level `@pragma('vm:entry-point')` function registered with
`setBackgroundEntryPoint`. That entry point listens to `events`, cancels its
subscription when it is done, then calls `stopBackgroundEngine()`; a device that
returns meanwhile starts a new background engine. An app engine that starts
listening stops the background engine and receives the present devices; when it
stops listening or detaches, a background engine takes them over.[^presence-router]
A connected link the stopped background engine held alone stays open for 5 s,
so an engine that connects to that device meanwhile attaches to the open link
instead of reconnecting; otherwise the link closes then.[^presence-handoff]
When the listening app engine detaches, as when the user swipes the app away, a
link it held alone to a present device stays open for 15 s for the background
engine that takes over, which has yet to start. Without a registered entry point
the link closes at once.[^presence-handoff]
On Android 16 a device stays present while any presence source still sees it.

Android doesn't report a device again while it still counts it as present, even
if the app's process ended meanwhile, as when the app is updated or killed for
memory. The plugin therefore saves what is present and, when Android restarts
the process for the companion service, reports it as present again after 2 s.
The device may have left while the process was gone, so the plugin checks it
every 5 minutes and reports it gone after four checks in a row without a report
from Android or a connection, or five after its link drops. Each further
restart counts as a check, and a connection starts the count over. Presence
handling that ends once every device has left then ends too; a device still in
range is next reported when it leaves and returns.[^presence-router]

Dart fragment; `onBandPresence` and `associationId` are placeholders:

```dart
@pragma('vm:entry-point')
Future<void> presenceEntryPoint() async {
  // Run the app's presence handling, then:
  await CompanionPresence.stopBackgroundEngine();
}

await CompanionPresence.startObserving(associationId);
await CompanionPresence.setBackgroundEntryPoint(presenceEntryPoint);
final subscription = CompanionPresence.events.listen(onBandPresence);
```

The background engine registers plugins only. Register application channels on
it by setting `QuickBlueCompanion.onBackgroundEngineCreated` in Kotlin, for
example in `Application.onCreate`. The plugin manifest declares the
`CompanionDeviceService` and `REQUEST_OBSERVE_COMPANION_DEVICE_PRESENCE`, and the
plugin compiles against API 36. JVM tests cover routing and engine handoff;
Android's presence callbacks and engine startup are not exercised on hardware
here.[^presence-tests]

## Version-sensitive BLE behavior

- API 26 is the plugin minimum.
- LE L2CAP requires API 29+.
- Native service-change callbacks require API 31+.
- Runtime scan/connect permission rules change at Android 12.
- Final-client disconnect reconciliation is Android-specific, not a universal
  platform guarantee.

## GATT link-loss failures

Android can complete a read, write or notification update with a GATT failure
status shortly before it reports the disconnect. A failed operation carries
`QuickBlueFailureReason.remoteDisconnected` when the device's latest connection
event is a disconnect. For native statuses 8, 19 and 133, the wrapper waits at
most one second for that event before it reports the failure; other statuses
report at once. A failure on a link that stays connected keeps no reason.
Operations rejected with native `Disconnected` are typed the same way, with the
`invalidState` code. The exception keeps its native status, and the reason does
not permit a write replay.[^source3]

`disconnect()` for a device this engine no longer holds completes with a
disconnected state event; it does not throw.

## Address type on connect

`connect()` uses the device from the latest scan result for that address, from
any engine in the process, and builds one from the address only when no scan
has reported it. Turning Bluetooth off and on restarts Android's Bluetooth
stack, which forgets the address type of devices it saw before. A device built
from the address alone is then taken as public, so a device with a random
address never connects until a scan reports it again.[^source4]

On Android 15+ the plugin saves the address of a device that connects after a
scan saw it at a static random address, so a later process connects it with the
right type before it has scanned. Other random addresses change and aren't
saved. On older versions, or if the device hasn't connected since a scan with
this plugin version, scan before retrying a failed connect.[^source4]

## Connection priority

`device(id).requestConnectionPriority(priority)` calls
`BluetoothGatt.requestConnectionPriority`: `high` for fast transfers,
`lowPower` to save power while a connection idles, `balanced` for Android's
default. It returns whether Android accepted the request. The peripheral can
still request other parameters afterwards. Other platforms return false.[^source4]

See [platform setup](platform-setup.md), [pairing](pairing.md),
[connections](connections.md), and [capabilities](capabilities.md).

[^source3]: Android Dart host-API mapping tests.
[^known-devices]: JVM tests for which named devices are already bonded or connected.
[^presence-api]: Dart presence API.
[^presence-router]: Presence routing between app and background engines.
[^presence-handoff]: `AndroidGattBroker.detach` keeping links for the engine taking over.
[^presence-tests]: JVM presence routing tests.
[^source4]: Android `QuickBluePlugin.connect` and `ScannedDevices`.
