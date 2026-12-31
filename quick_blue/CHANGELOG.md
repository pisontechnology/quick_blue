## Unreleased

- Android: closing an L2CAP socket's sink closes the channel. It did nothing
  before.

- Android: report a rejected L2CAP write, as when the link is already closed, as
  a `BleL2CapSocketEventError` instead of an uncaught error.

- Android: report a companion device present again when Android restarts the
  app's process, as after an app update, while the device is in range. Android
  doesn't report it again itself, so no background engine started until the
  device left and returned. It is reported gone after about 20 minutes
  without a report from Android or a connection.

- Android 15+: remember across restarts of the process that a device has a
  static random address. After Bluetooth was turned off and on, or the phone
  restarted, a process that hadn't scanned the device took its address as public
  and never connected.

- Android: when the app engine listening to companion presence detaches, as when
  the user swipes the app away, a connected link it held alone to a present
  device stays open for 15 s, so the background engine taking over can attach to
  it instead of reconnecting. The link closes then if no engine has.

- Android: when a companion presence background engine is stopped, a connected
  link it held alone stays open for 5 s, so an app engine taking over can
  attach to it instead of reconnecting. The link closes then if no engine has.
  A later handoff of the same link gets its own 5 s.

- Add `requestConnectionPriority` on Android, to ask for a fast or low-power
  link. Other platforms return false.

- Linux: accept bluez 0.9 and dbus 0.8 as well as bluez 0.8.3 and dbus 0.7.14,
  so an app can take either dbus line that its other Linux packages need.

- Fix Android companion association for a device that is already connected or
  bonded. A single-device request whose filter has the `deviceId` of such a
  device now asks Android for that address alone, so Android offers it from its
  bonded and connected devices instead of waiting for an advertisement a
  connected device no longer sends. A bonded device is offered even when it is
  out of range. Every other request is built as before.

- Add `QuickBlue.connectPersistently` for iOS and macOS: a CoreBluetooth
  connect with no time limit that is made again after a drop, a failed attempt
  or Bluetooth turning back on, until the engine disconnects or detaches. It
  completes once requested; progress arrives as connection state events and
  failed attempts are not reported. `connect()` is unchanged. Other platforms
  throw `UnimplementedError`.

- Add Android companion device presence: `CompanionPresence` starts and stops
  observing an association, reports presence changes through `events`, and,
  with no engine listening, starts a background engine at the entry point set by
  `setBackgroundEntryPoint`. The plugin declares a `CompanionDeviceService` and
  `REQUEST_OBSERVE_COMPANION_DEVICE_PRESENCE`, and compiles against API 36.

- Connect Android devices with the address type their latest scan reported.
  After Bluetooth is turned off and on, a device built from the address alone
  is taken as public, and a device with a random address never connected until
  the app scanned it again.

- Classify Android GATT failures on a lost link. A read, write or notification
  update that fails after, or within one second before, the disconnect event
  carries `remoteDisconnected`; the wait applies to native statuses 8, 19 and
  133 only. Operations rejected with native `Disconnected` become typed
  `QuickBlueException`s. `disconnect()` for a device the engine no longer holds
  completes with a disconnected event and no longer throws `IllegalArgument`.

- Add a federated Web Bluetooth backend with a direct-gesture `requestDevice`
  chooser, authorized GATT discovery/read/write/notifications, bounded waits and
  stale-session fencing. Native scanning, bonding, MTU and L2CAP remain unsupported
  in browsers. Add Chrome interop contracts and a read-only-by-default browser
  hardware loop with explicit stage outcomes and JSON export; builds and simulator
  tests do not constitute real-radio verification.
  Standalone hardware checks retain full-suite blocked stages and provenance;
  cancellation confirmation is bounded and excludes denial/API/timeout errors.
  Hardware profiles can independently configure chooser name/service filters and
  optional service grants; undocumented reads remain explicitly blocked while
  safe connection/discovery loops still execute.
  Delegate chooser calls synchronously through the shared core facade and retain
  snapshot-bound notification submission guards on web.

- Queue Darwin writes without response when CoreBluetooth's buffer is full.
  Resume writes from `peripheralIsReady(toSendWriteWithoutResponse:)` and reject
  affected unsent writes on disconnect, engine detach, or service invalidation.

- Drop older Flutter support: require stable Flutter 3.47.7 (bundled Dart
  3.13.5), pin primary and fresh-resolution minimum-toolchain CI to that release,
  and document SDK migration. Retain standalone Dart 3.13 acceptance, the
  Flutter-free dependency graph and existing generation pins. The separate Linux
  publication metadata failure remains unresolved; no validation is disabled.
- Isolate cold-SDK Flutter template bootstrap from external consumer dependency
  resolution, retaining the assertion that the consumer Pub cache starts empty.


### Headless Linux

- Confirm current notification acquisition after retirement of older BlueZ
  wrappers, which may alias the same native endpoint even after object recreation.
  Do not report successful setup with a claim disabled by its own retirement;
  serialize held/failed confirmation with queued client disconnect.
  Failed confirmation attempts claim release even without a later disconnect.
- Track actual acquired notification endpoints across same-UUID rediscovery.
  Retire obsolete targets without losing the current claim on cleanup failure;
  queued disconnect releases preceding replacement setup while preserving peers.
- Revalidate snapshot-bound handles before every security-recovery submission,
  including notification setup; retain direct-ID recovery and acquired teardown.
- Track native notification claims independently of replaceable property watches
  and characteristic caches. Pending reconfiguration cannot skip disconnect's
  queued release or stop another client's or newer generation's claim.
- Retain the exact discovery adapter after failed StopDiscovery. Serialize scan
  start/stop/shutdown; release the preceding scan before starting a replacement.

- Retire connection-state deduplication only after all asynchronous device clear
  and native-observer cleanup completes. A delayed native disconnected event
  cannot suppress terminal completion for a joining facade disconnect. Preserve
  newer-connect ordering, duplicate joins and observable cleanup errors/retry.
- Gate reconnect on the complete explicit disconnect before StopNotify can
  suspend, through lease release and old state/observer cleanup. Preserve newer
  reconnect intent and native-event coalescing during notification release;
  joining facade disconnects receive terminal state after cleanup. Keep logged
  notification errors and observable failed-teardown/retry behavior.
- Retire older queued reconnect intent on every explicit disconnect, even when
  joining an existing teardown. Preserve intentionally newer reconnects and
  native-event cleanup coalescing, failed-cleanup retry and visible errors.
- Limit pending native-connect coalescing to its ownership lifetime. Explicit
  detach retires that request; reconnect reacquires actual Client membership and
  its native target without awaiting the retired reply. Late success/error cannot
  emit replacement state, replace its observer, release its lease or remove its
  pending connect. Preserve duplicate coalescing, failed-detach retry and native
  error visibility; retired registration cannot resurrect membership on cleanup.
- Coordinate pending attach with native-event detach and coalesce concurrent
  connects. Retire the preceding native observer before reconnect registration
  and native connect suspend; do not report successful membership after an
  intervening teardown. Preserve original-target retry and visible errors;
  attempt cleanup of names granted before a failed registration reply.
- Restore actual D-Bus Client membership before reconnect succeeds after failed
  teardown; retained cleanup identity alone is not an active lease. Preserve
  same-adapter peer disconnect/close protection, original native targets and
  observable retry errors.
- Coalesce reentrant connection detach until teardown settles, retaining native
  target and lease identity through late unlock failure. Reconcile an already
  disconnected native device on cleanup failure even without a property event,
  so facade reconnect can retry without hanging or disconnecting another adapter.
- Retain the leased native device across default-adapter cache replacement so
  disconnect and close cannot disconnect another adapter's owner or leak the
  original connection. Preserve that target on failed detach; retire it after
  successful or spontaneous release before retry selects a replacement.
- Scope connection leases by actual local adapter plus remote address. Preserve
  same-adapter last-client cleanup while independently releasing connections to
  the same peripheral through different adapters. Cooperating clients must use
  matching revisions; legacy remote-only lease names do not interoperate.
- Correct connection documentation to describe cancelled cleared discovery
  waiters as implemented behavior, not the historical characterization gap.

- Retain the pure-Dart CLI example's Dart 3.12.2 package constraint and
  run standalone L2CAP watchdog children with the active SDK even off `PATH`.

- Add a standalone ARM64 cross-build/ELF verifier with optional controlled QEMU
  help, fake-flow and glibc/libbluetooth loader checks. Document distribution
  runtime requirements. These checks do not exercise Bluetooth or physical hardware.

- Add a public pure-Dart Linux operator CLI and external copied fixture with
  explicit adapter/device selection, service-data-preserving scan output,
  GATT discovery, opt-in reads/writes/notifications/pairing and final cleanup.
  The CLI declines automatic pairing recovery without changing library policy.
  Document external BlueZ agents and service-account permissions;
  retain observable pairing/authentication/no-agent errors without bond removal.

- Add Linux `adapterAddress`, immutable `adapters()` snapshots and idempotent
  `close()` for quiescent clients; retain first-powered defaults and never fall
  back from an explicit selection. Release partial initialization resources,
  canceled discovery waiters and late notification claims. Preserve primary
  lease errors when cleanup also fails.
- Serialize notification setup and client StopNotify across device generations so retired cleanup
  cannot stop a retry's claim. Scope device cache population and removal to the
  selected adapter even when another adapter knows the same remote address.
- Add opt-in `BluetoothGatt.boundCharacteristic()` through both facades. New
  read/write/notification submissions reject invalid snapshots before platform
  IO; existing `characteristic()` and direct-ID handles remain unbound.


### Changed

- Extract the generic facade into `quick_blue_core`, sharing existing
  platform-interface state. Flutter's public and former `src/quick_blue.dart`
  entrypoints reexport the same classes; Android/Pigeon remains Flutter-owned.
- Remove Flutter SDK constraints from core, platform interface and Linux;
  migrate pure contracts to `dart test` and keep native exception/channel tests
  in the Flutter package. Linux retains explicit registration and declares
  `implements: quick_blue` for Flutter's desktop Dart plugin selection.
- Add a standalone Dart 3.13 fresh-cache dependency/manifest check and isolated
  package analysis/tests. Bluetooth hardware and physical ARM64 devices remain
  untested. Linux publication still fails because Pub requires a Flutter minimum
  for its plugin metadata; matched-source installations remain necessary.



### Fixed

- Classify Darwin GATT native `Disconnected` failures as `remoteDisconnected`
  without inferring causes from messages or changing security/cancellation errors.

- Isolate Flutter template bootstrap from external Linux consumer dependency
  resolution, retaining the assertion that the consumer Pub cache starts empty.

- Close notification streams after terminal setup failure with one error followed
  by done, without requiring consumer cancellation. Preserve acquired-claim
  cleanup after pending setup settles, shared last-owner teardown and mode
  conflicts.

- Restore raw characteristic `valueStream` routing when a retained stream is
  listened to again after cancellation. Old and fresh getter streams can overlap
  without either stream's cancellation evicting the other's active listeners.
  Native notification setup/teardown is unchanged.
- Repair Darwin Dart L2CAP listener ordering, terminal open failures, observable
  sink bridge failures, exactly-once sink close and bounded late-open cleanup;
  leave native Swift and Pigeon APIs unchanged.
- Make closing a remote-closed Darwin L2CAP sink a no-op so stale cleanup cannot
  close a replacement socket; cover late close/write bridge reply isolation.

### Added

- Document unresolved Linux discovery and notification teardown gaps with
  deterministic fake-BlueZ regression cases; these do not fix native cleanup.
- Add a side-effect-free Windows VM launch-argument dry run and executed shell
  regression coverage; bind console TCP and RDP TCP/UDP to loopback by default
  and require explicit opt-in for non-loopback exposure.

- Select existing CI readiness checks for changelog-only changes; retain the
  inline current-version heading check and the Documentation workflow's checks.

- Add caller-local `timeout` and `cancellationToken` options to device and static
  `waitForBondState`. Expiration releases the Dart event subscription even when
  the snapshot or target event never arrives; concurrent observers remain
  independent. Stopping observation does not initiate, modify, or cancel bonding.

- Add bounded regression tests for Linux L2CAP retry/receive loops and resource
  cleanup. Persistent-loop cases document failures; socket behavior is unchanged.

- Reject docs-site links that resolve outside the site root, including decoded
  traversal and symlink targets, while preserving internal parent-relative links.
- Add hermetic docs-site, release-metadata and Linux consumer-construction
  regressions to documentation CI under normal and optimized Python. Keep site
  and consumer validation failures enabled under optimization, and reject release
  constraint prefix drift and duplicate dependency declarations.
- Migrate the explorer to public connection lifecycle methods with one connect
  deadline, bounded client-local abandonment, awaitable shutdown and observable
  cleanup errors. Native connection behavior is unchanged.
- Publish tagged example-app builds for Android, iOS Simulator, macOS, Linux
  x64, and Windows x64 with per-asset SHA-256 checksums and platform limitation
  guidance.

- Add optional caller-local `timeout` and `QuickBlueCancellationToken` to device
  connection, disconnect, service/GATT discovery, and MTU waits. Expired callers
  release their timers/listeners without cancelling work owned by other callers
  or engines. Retries join outstanding native work, and late results/errors
  retire it safely. Missing callbacks quarantine one operation per device/kind;
  caller expiration does not imply native abort or reset.
- Share concurrent device connects/disconnects and identical MTU requests.
  Different MTU requests remain invalid while negotiation is outstanding;
  federated/Pigeon APIs and managed-connection policy are unchanged.

- Add nullable `QuickBlueException.failureReason` with portable
  `QuickBlueFailureReason` values for remote link loss, caller cancellation,
  and connection attempt failure, without parsing diagnostic messages.
  Connection streams now attach an error for unexpected established link loss
  even when the native status is success (the status is unchanged).
  Native GATT/security diagnostics and subclasses are preserved; raw native
  connection exceptions are wrapped with the original exception in `details`.

- Expose `maximumWriteValueLength` on device and characteristic handles, using
  CoreBluetooth's native per-mode limits on Darwin and returning null where a
  direct query is unavailable. Document write completion and backpressure on
  every platform, reject oversized Darwin writes, and fail fast when its
  write-without-response buffer is full.

- Add a searchable Zensical site built directly from the OKF Markdown bundle,
  with grouped navigation, light/dark themes, code-copy controls and a GitHub
  Pages workflow that validates pull requests before upstream-only deployment.

- Add a source-linked OKF v0.2 knowledge bundle covering setup, device workflows,
  platform capabilities, L2CAP, diagnostics and verification.

- Add subscription-owned `maintainConnection` with bounded exponential
  backoff, retry exhaustion errors, and explicit cancellation/disconnect
  teardown across all platforms.

- Add explicit `writeInChunks` and `writeValueInChunks` helpers for serial
  bulk characteristic writes with caller-selected framing.

- Add `QuickBlue.capabilities()` with runtime platform behavior for bonding,
  MTU handling, GATT service changes, connected-device lookup, L2CAP sockets,
  companion association, and AccessorySetupKit.

- Add `gattServiceChangedStream` globally and per device on Android, iOS,
  macOS, Windows, and Linux, including invalidated CoreBluetooth service UUIDs,
  pending-discovery cancellation, and automatic invalidation of previously
  discovered `BluetoothGatt` snapshots.

- Add `QuickBlueSecurityException` for recoverable Darwin authentication,
  encryption, and peer-removed-pairing failures while preserving the native
  `NSError` domain and code.
- Coordinate recovery for structured Android, Darwin, BlueZ, and WinRT
  security failures, pairing when supported and retrying rejected connect,
  read, notification, and acknowledged-write operations after recovery.
- Add an optional typed operation observer that telemetry adapters can map to
  Flutter timelines, OpenTelemetry, metrics, or logs without an SDK dependency.
- Add composite observers, export-safe structured failures, connected-device
  service UUID context, and payload-free characteristic value observations.
- Add privacy-safe Darwin restoration observations with native and Dart
  buffering, aggregate connection/scan counts, and exactly-once callback
  delivery.
- Add an Info.plist-backed persistent Darwin restoration opt-in that creates
  CoreBluetooth during native plugin registration before Dart starts.
- Add opt-in iOS 18 AccessorySetupKit discovery and authorization with typed
  picker items, authorized-accessory listing and removal, Info.plist
  preflight checks, existing-peripheral migration, and CoreBluetooth device
  identifiers.
- Add consistent scan filtering by service-data UUID and optional payload
  prefix across platforms, including native Android scanner filtering.
- Share Linux BlueZ and Windows WinRT connections across Flutter engines, with
  independent engine detach, multicast native events, and final-client native
  disconnect.
- Expand iOS multi-engine integration coverage for known-UUID connection,
  CoreBluetooth host-engine shutdown, concurrent foreground attach, and
  notification-claim handoff.
- Share one CoreBluetooth connection across Flutter engines on iOS and macOS,
  including independent engine detach and notification reference counting.
- Add an iOS integration harness that launches a production-shaped headless
  Flutter engine, and align Android and iOS coverage for shared discovery,
  explicit disconnect, reattachment, and engine detach.
- Add a hardware BLE lifecycle stress test for repeated reconnects,
  discovery/disconnect races, and concurrent two-device isolation.

### Fixed

- Remove the redundant workspace-level `bluez` dependency and document that
  Linux consumers resolve it through `quick_blue_linux`. Add cold-cache external
  Git installation, analysis, and Linux build coverage for Linux-only and
  app-facing consumers in pinned and latest-Flutter CI.

- Prevent a duplicate Android pairing request after a protected GATT operation
  starts an implicit bond. Security recovery now observes the bond state before
  it starts an explicit bond.
- Wait for Android's native MTU callback and return the negotiated value instead
  of completing when the request is only enqueued, and fail a pending request
  if its GATT disconnects.
- Always complete the asynchronous `openL2cap` and `companionAssociate`
  platform calls. Throwing instead of failing the callback left the Dart future
  pending forever on unsupported Android versions, unknown devices, malformed
  companion filters, and missing companion permissions.
- Fail Android pairing callbacks that never receive a terminal bond state after
  30 seconds, and on engine detach, instead of retaining them indefinitely.
- Register the Android Bluetooth state receiver with `RECEIVER_EXPORTED`.
  Bluetooth power and bond state broadcasts come from the privileged Bluetooth
  process, which runs under a different UID, so `RECEIVER_NOT_EXPORTED` omitted
  the export flag API 34+ requires while also dropping those transitions.
- Deliver Android L2CAP error and closed callbacks from a scope that is not
  cancelled with the socket scope, so error events are no longer dropped, and
  emit each terminal callback at most once, with an explicit closure never
  reported as a connection error.
- Fail a pending Android `openL2cap` when the native L2CAP connection fails or
  the socket is closed before it connects, instead of leaving the Dart future
  pending forever.
- Fix the macOS Catalyst build of `removeAppleAccessory`, which referenced a
  symbol compiled only for iOS without Catalyst.
- Stop `setNotifiable` from trapping on a stale Darwin characteristic; it now
  reports the unresolved characteristic instead.
- Bound the Darwin restoration replay and pre-subscription buffers so a
  restoring manager cannot grow them for the process lifetime.
- Bound the Linux per-device connection lock and the L2CAP `connect` retry loop,
  which could otherwise spin indefinitely on a stale lock name or on `EINVAL`
  with a dynamic PSM.
- Treat a Windows notification-unsubscribe that does not return `Success` as a
  failure instead of reporting it as successful, reuse an already-created GATT
  session for MTU requests, and log scan results that fail to emit.
- Recover from missing Android terminal disconnect callbacks without poisoning
  later reconnects, while ignoring late callbacks from the retired GATT.
- Share the Darwin restoration manager across Flutter engines so eager
  restoration bootstrap cannot create competing CoreBluetooth managers.
- Reject Darwin writes when the characteristic does not advertise support for
  the requested response mode instead of falsely completing unsupported
  writes-without-response.
- Convert non-security Darwin GATT failures into contextual
  `QuickBlueException`s instead of leaking Flutter `PlatformException`s.
- Keep rapid Darwin reconnect/cancel sequences from hanging when CoreBluetooth
  has not settled after its disconnect callback.
- Cancel pending service discovery when its device disconnects so a caller
  timeout cannot leave later discovery attempts stuck on a stale future.
- Report subscriber-stopped streams separately from superseded operations,
  preserve broadcast and synchronous stream behavior during observation, and
  keep unhandled Future failures visible to the active zone.
- Let Darwin connect directly to a CoreBluetooth-known device UUID without a
  preceding scan or connected-device lookup.
- Give a concurrently-starting Darwin engine a handoff opportunity before
  engine-detach cleanup closes the final shared CoreBluetooth connection.
- Publish the Darwin plugin instance so Flutter engine destruction invokes its
  native detach lifecycle.
- Let `disconnect()` cancel and supersede a pending connect, including the
  automatic retry loop for a temporarily busy shared connection.
- Keep transient shared-connection teardown retries internal instead of
  exposing connection-conflict policy and timeout parameters to applications.

## [0.5.0] - 2026-07-10

### Fixed

- Reject overlapping connect and disconnect operations for the same device so
  a native failure event cannot complete the wrong caller.
- Keep notification and service-discovery coordinators reusable after setup,
  teardown, or discovery failures.
- Give every publishable workspace package a self-contained strict analyzer
  configuration.
- Make Linux initialization state read-only to callers while retaining the
  compatibility getter.
- Share native characteristic notification ownership across concurrent Dart
  listeners and disable updates only after the final listener cancels.
- Coalesce concurrent service-discovery requests for the same device.
- Report Linux MTU requests as unsupported instead of returning the requested
  value as though it had been negotiated.
- Align Linux RSSI threshold equality with the shared scan filter behavior and
  make Linux initialization and asynchronous cleanup race-safe.
- Prevent a non-owning Linux Flutter engine from disconnecting another engine's
  BlueZ connection, and release ownership after unexpected disconnects.
- Report failed Darwin connection attempts as disconnected connection events
  with a failure status.
- Complete failed Android characteristic reads with an error instead of leaving
  Dart waiting indefinitely for a value event.
- Snapshot and route queued Android discovery and MTU results to the requesting
  Flutter engine so concurrent engines cannot clear or consume each other's
  results.
- Replay the latest available `bluetoothStateStream` state to every new
  listener and support concurrent Bluetooth state listeners consistently across
  platforms.

### Added

- Share one Android GATT connection across Flutter engines with per-engine
  attachment lifecycles, multicast native events, serialized GATT operations,
  and cross-engine notification reference counting.
- Add a physical-device Android integration test that attaches two Flutter
  engines to one GATT and verifies concurrent discovery and independent detach.
- Add process-wide per-device connection coordination across Flutter engines
  on Android, iOS, macOS, Linux, and Windows.
- Add `QuickBlueGattException` with the raw numeric native GATT status for
  Android read, write, and notification-configuration failures.
- Add Android `bondStateStream` events and race-safe `waitForBondState()` APIs.
- Add Dart-shaped device and characteristic APIs, including `QuickBlue.device`,
  `BluetoothDevice`, and `BluetoothCharacteristic`.
- Add `BluetoothDevice.discoverGatt()` for resolving characteristics from
  discovered services by characteristic UUID.
- Add `BluetoothGatt.hasCharacteristic()` for checking discovered GATT features
  without handling lookup exceptions.
- Add `BluetoothCharacteristic.setNotifiable()` for explicit notification or
  indication lifecycle control.
- Add lifecycle-managed `scan()` and `scanResults()` streams that start scanning
  on listen and stop scanning on cancel.
- Add `bluetoothStateStream` with an initial current-state event, live Android,
  iOS, macOS, and Linux state updates, and snapshot fallback behavior for other
  platforms.
- Add `BlueScanResult.serviceData` and platform support for Android and Darwin.
- Add characteristic property metadata through
  `BluetoothService.characteristicDetails`.
- Add `serviceId` to `BluetoothCharacteristicValue` so characteristic value
  events are scoped by device, service, and characteristic.
- Add cross-platform hardware smoke testing for scan/connect/service discovery
  flows.
- Add hardware smoke-test coverage for reading discovered characteristics and
  opt-in writes against known test peripherals.
- Add `QUICK_BLUE_HIDE_TEST_WINDOW` desktop runner support for agent-friendly
  integration test runs.
- Add macOS regression tests for switching devices while a connection attempt is
  still pending.
- Add cross-platform explorer UI regression coverage for switching away from a
  pending device connection on macOS and Linux.
- Add broader Dart API, Android wrapper, Darwin wrapper, and model test
  coverage.
- Add `QuickBlue.companion` with typed companion association requests,
  associations, and support checks.
- Add `ScanFilter.rssi` and `ScanOptions` for common and platform-specific scan
  settings on Android, Darwin, Linux, and Windows.
- Add `QuickBlue.connectedDevices()` for retrieving already connected device
  handles.
- Add `QuickBlue.configure(maintainState: true)` to opt iOS and macOS into
  CoreBluetooth state preservation and restoration.
- Add `BluetoothDevice.bondState()` and `BluetoothDevice.pair()` with Android
  and Linux pairing/bonding support.
- Add a hardware-backed example benchmark for characteristic notification
  throughput and read latency.
- Add serialized write/notification-response coverage to the characteristic
  benchmark for command/notify devices.
- Add GitHub Actions CI updates and local `act` configuration.
- Add repository contributor instructions.

### Changed

- Deprecate remaining static device and GATT operation wrappers in favor of
  `QuickBlue.device(deviceId)` and characteristic object APIs.
- Reuse platform scan result event streams instead of rebuilding mapped streams
  on each `scanResultStream` access.
- Align static `QuickBlue` methods with the device object API.
- Leave operation timeouts to clients through normal `Future.timeout`
  composition.
- Make scan result lifecycle handling deterministic when multiple listeners use
  the same filter.
- Make platform-interface models value-like, with defensive copies for mutable
  byte and collection fields.
- Order notification setup so values are forwarded only after notification
  enabling succeeds.
- Complete Android `setNotifiable` calls only after the descriptor write is
  acknowledged.
- Await connection and disconnection state events in the device API.
- Tighten operation error handling for connection, disconnection, service
  discovery, reads, writes, and notifications.
- Update SDK constraints, workspace configuration, generated Pigeon output, and
  package versions for the current toolchain.
- Enable Swift Package Manager support for the Darwin package.
- Consolidate licensing at the repository root.
- Rework the example app into a BLE explorer with stable discovery ordering,
  live Bluetooth state, responsive device detail navigation, and focused
  characteristic controls.
- Refresh the example app platform projects and Bluetooth permissions used for
  manual BLE verification.
- Update README coverage for current stream/device APIs, Linux GATT support,
  characteristic metadata, and service-scoped values.
- Bring the Linux implementation up to the current Dart surface with live
  Bluetooth state, scan filters, and service data in scan results.
- Route characteristic value streams directly by characteristic to reduce
  high-throughput notification overhead.
- Return Linux characteristic read results directly.
- Replace the companion-device platform contract with association-specific
  models and deprecate the older static companion methods.
- Retire the legacy `MethodChannelQuickBlue` fallback from the platform
  interface; federated platform packages now provide the runtime
  implementations.
- Migrate Android Gradle configuration to Flutter's built-in Kotlin support.

### Fixed

- Apply Android BLE companion association manufacturer-data filters instead of
  accepting them on Dart and dropping them in Kotlin.
- Complete Android and Darwin writes after the platform reports the
  characteristic write result.
- Surface Android descriptor write failures and missing BLE scan/connect
  permissions as Flutter errors.
- Preserve pending Android and Darwin write failures when a peripheral
  disconnects before acknowledgement.
- Fix example connection switching so abandoning a pending connection does not
  block connecting another device.
- Reset pending example device actions when selecting a different device.
- Preserve stable example discovery ordering and the last non-empty advertised
  device name as scan results update.
- Replay known Linux BlueZ devices after scan startup so repeated scans surface
  nearby advertisers that BlueZ already discovered.
- Collect service discovery events before completion so Linux service discovery
  returns the full resolved BlueZ service list.
- Remove redundant manual Bluetooth status refresh from the example; the example
  now relies on `bluetoothStateStream`.
- Fix example `ExpansionTile` / `ListTile` material wrapping assertions.

## [0.5.0-dev.2] - 2022.6.3

- Update federated plugins' versions

## [0.5.0-dev.0] - 2022.5.18

- Fix discoverServices on Windows
- Fix TRANSPORT_LE on Android
- [BREAKING CHANGE] Add characteristics to OnServiceDiscoverd callback
- Add option to change platform instance

## [0.4.1+1] - 2022.3.22

- Add `manufacturerDataHead` & Refactor `manufacturerData` in BlueScanResult

## [0.4.1] - 2022.3.21

- Add `setLogger`

## [0.4.0+1] - 2022.3.21

- Add API compatibility table to README

## [0.4.0] - 2022.3.21

- Add limited Linux support via quick_blue_linux
- Workaround empty device name on Windows

## [0.3.1+3] - 2022.3.20

- Fix missing `deviceId` in `characteristicValue` message on iOS/macOS

## [0.3.1+2] - 2022.3.10

- Fix README with `readValue`

## [0.3.1+1] - 2022.3.10

- Add `readValue` for Android/iOS/macOS/Windows
- Fix missing writeOptions on Windows

## [0.3.0-dev.0] - 2022.3.3

- Migerate to Null-Safety

## [0.2.0] - 2020.11.22

Add for Android/iOS/macOS/Windows
- `connect` & `disconnect`
- `onConnectionChanged`
- `discoverServices`
- `onServiceDiscovered`
- `writeValue`
- `setNotifiable`
- `onValueChanged`

## 0.1.1+1 - 2020.11.18

* Add `scanResultStream` to README.md

## 0.1.1 - 2020.11.17

* Add `scanResultStream` for Android/iOS/macOS/Windows

## 0.1.0 - 2020.11.11

* Add `startScan` & `stopScan` for Android/iOS/macOS/Windows
