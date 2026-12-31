## Unreleased

- Reject `openL2cap` at once when the peripheral refuses the channel, instead of
  after five seconds.
- Don't report an L2CAP write or close that fails because the device or channel
  is already gone, once the socket has closed or failed to open.
- Don't create the restoring manager at plugin registration until the user has
  answered the Bluetooth permission prompt, so the prompt doesn't show at launch.
- Close a restored link that no engine connects to within 30 seconds, or once the
  other engines that did are done with it.
- Complete `setNotifiable` at once for a characteristic that already notifies,
  such as after a restoration.
- Queue writes without response when CoreBluetooth's buffer is full.
  Resume writes from `peripheralIsReady(toSendWriteWithoutResponse:)` and reject
  affected unsent writes on disconnect, engine detach, or service invalidation.
- Share the CoreBluetooth restoration manager across Flutter engines and replay
  Bluetooth state and restoration callbacks to each registered engine.
- Emit and buffer privacy-safe aggregate CoreBluetooth restoration callbacks
  until Dart subscribes.
- Add `QuickBlueCoreBluetoothStateRestorationEnabled` as a persistent native
  opt-in that bootstraps CoreBluetooth during plugin registration.
- Reject writes when a CoreBluetooth characteristic does not advertise the
  selected write-with-response or write-without-response capability.
- Convert non-security GATT failures into contextual `QuickBlueException`s
  while preserving CoreBluetooth error details.
- Preserve CoreBluetooth `NSError` domains and codes, map security failures to
  `QuickBlueSecurityException`, and await native read and notification results
  so their failures complete with errors instead of leaving callers waiting or
  reporting premature success.
- Retry CoreBluetooth authentication and encryption failures once while
  reporting peer-removed pairing information as requiring user action.
- Apply service-data UUID and payload-prefix filters to raw scan results.
- Resolve CoreBluetooth-known device UUIDs during connect so a new engine does
  not need to scan or query connected peripherals before attaching.
- Defer final engine-detach cleanup by one main-queue turn so a concurrently
  starting engine can attach to the existing CoreBluetooth host.
- Share one CoreBluetooth connection across Flutter engines, multicast native
  connection and GATT events, and keep the physical connection alive until the
  final engine detaches.
- Publish each plugin instance so headless Flutter engine destruction releases
  its native connection attachment.

## 0.5.0 - 2026-07-10

- Add the shared iOS and macOS federated implementation.
- Add Bluetooth state, scan filtering, service data, connected-device lookup,
  and lifecycle-managed GATT operations.
- Add opt-in CoreBluetooth state preservation and restoration.
- Report connection and characteristic-operation failures to Dart.
- Add Swift Package Manager support.
