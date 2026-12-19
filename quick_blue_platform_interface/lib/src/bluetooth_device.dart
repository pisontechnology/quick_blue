import 'dart:async';
import 'dart:typed_data';

import 'package:async/async.dart';
import 'package:meta/meta.dart';

import '../models.dart';
import 'bluetooth_characteristic.dart';
import 'bluetooth_gatt.dart';
import 'observability.dart';
import 'operation_wait.dart';
import 'quick_blue_platform.dart';
import 'quick_blue_exception.dart';

/// A handle for a Bluetooth LE device.
///
/// The handle is cheap to create. It does not connect, scan, or validate that
/// the platform identifier currently resolves to a nearby device.
class BluetoothDevice {
  @internal
  BluetoothDevice.internal({
    required this.deviceId,
    required QuickBluePlatform platform,
    required Future<List<BluetoothService>> Function(String deviceId)
    discoverServices,
    required int Function() gattGeneration,
  }) : _platform = platform,
       _discoverServices = discoverServices,
       _gattGeneration = gattGeneration;

  /// The platform-specific device identifier.
  final String deviceId;
  final QuickBluePlatform _platform;
  final Future<List<BluetoothService>> Function(String deviceId)
  _discoverServices;
  final int Function() _gattGeneration;

  /// Alias for [deviceId].
  String get id => deviceId;

  /// Connection state changes for this device.
  ///
  /// The stream is filtered from the shared platform connection stream.
  Stream<BluetoothConnectionStateChange> get connectionStateStream {
    return _platform.connectionStateStream.where(
      (event) => event.deviceId == deviceId,
    );
  }

  /// Services discovered for this device.
  ///
  /// Listen directly for progressive discovery updates, or use
  /// [discoverServices] to wait for completion.
  Stream<BluetoothService> get serviceDiscoveryStream {
    return _platform.serviceDiscoveryStream.where(
      (event) => event.deviceId == deviceId,
    );
  }

  /// Changes to this device's remote GATT service database.
  ///
  /// Rediscover services after every event. Previously returned
  /// [BluetoothGatt] snapshots are invalidated automatically.
  Stream<BluetoothGattServiceChange> get gattServiceChangedStream {
    return _platform.gattServiceChangedStream.where(
      (event) => event.deviceId == deviceId,
    );
  }

  /// Characteristic value updates for this device.
  ///
  /// Use [characteristic] for a service-scoped stream.
  Stream<BluetoothCharacteristicValue> get characteristicValueStream {
    return _platform.characteristicValueStream.where(
      (event) => event.deviceId == deviceId,
    );
  }

  /// Connects and waits for a connected state event.
  ///
  /// Concurrent callers share one connection operation. A later [disconnect]
  /// supersedes this operation and completes it with
  /// [QuickBlueErrorCode.cancelled]. Likewise, a later
  /// connect supersedes a disconnect still waiting for its terminal native
  /// event. A temporarily busy shared native connection is retried
  /// automatically.
  /// Structured security failures trigger one coordinated recovery attempt and
  /// retry before a terminal exception is reported.
  ///
  /// [timeout] bounds this caller's wait, including security recovery, with a
  /// `TimeoutException`. [cancellationToken] completes only this caller with
  /// [QuickBlueErrorCode.cancelled]. Neither aborts native work or releases a
  /// connected engine's ownership. An immediate retry joins outstanding work;
  /// a missing native callback requires explicit disconnect/reconnect recovery.
  /// Omitting both options preserves an unbounded wait.
  Future<void> connect({
    Duration? timeout,
    QuickBlueCancellationToken? cancellationToken,
  }) {
    return _platform.waitForDeviceOperation<void>(
      deviceId: deviceId,
      operation: 'connect',
      timeout: timeout,
      cancellationToken: cancellationToken,
      action: () => _platform.connectDevice(deviceId),
    );
  }

  /// Maintains this device's connection while the returned stream is active.
  ///
  /// Listening performs one initial connection attempt. After that connection
  /// succeeds, unexpected disconnections are retried according to [policy].
  /// Each platform connection state event is forwarded through the stream. If
  /// the initial connection fails, or all reconnect attempts fail, the stream
  /// ends with the connection error.
  ///
  /// Cancel the subscription to stop reconnecting and disconnect this client.
  /// Calling [disconnect] also stops an active managed connection. Only one
  /// managed connection may own a device at a time, and calling [connect] while
  /// one is active throws [QuickBlueException].
  Stream<BluetoothConnectionStateChange> maintainConnection({
    BluetoothReconnectionPolicy? policy,
  }) {
    return QuickBlueInstrumentation.observeStream(
      kind: QuickBlueOperationKind.maintainConnection,
      deviceId: deviceId,
      stream: () => _platform.maintainConnection(
        deviceId,
        policy ?? BluetoothReconnectionPolicy.defaults,
      ),
    );
  }

  /// Disconnects this client and waits for a disconnected state event.
  ///
  /// A platform may retain a process-wide physical connection while another
  /// Flutter engine remains attached to the same device.
  ///
  /// If a connect is pending, this call cancels it before disconnecting. A
  /// later connect similarly cancels this operation if its terminal native
  /// event never arrives. Concurrent disconnect callers share the operation.
  /// Pending service discovery is cancelled when the disconnected state is
  /// reported, allowing a later discovery attempt to start fresh.
  ///
  /// [timeout] and [cancellationToken] stop only this caller's wait, as in
  /// [connect]. They cannot undo a native disconnect already requested.
  Future<void> disconnect({
    Duration? timeout,
    QuickBlueCancellationToken? cancellationToken,
  }) => _platform.waitForDeviceOperation<void>(
    deviceId: deviceId,
    operation: 'disconnect',
    timeout: timeout,
    cancellationToken: cancellationToken,
    action: () => _platform.disconnectDevice(deviceId),
  );

  /// Returns the current pairing/bonding state for this device.
  Future<BluetoothBondState> bondState() {
    return QuickBlueInstrumentation.observeFuture<BluetoothBondState>(
      kind: QuickBlueOperationKind.bondState,
      deviceId: deviceId,
      action: () => _platform.bondState(deviceId),
    );
  }

  /// Pairing/bonding state transitions for this device.
  Stream<BluetoothBondStateChange> get bondStateStream {
    return _platform.bondStateStream.where(
      (event) => event.deviceId == deviceId,
    );
  }

  /// Waits until this device reaches [targetState].
  ///
  /// The event subscription is established before the current state is read,
  /// so a transition racing with the snapshot is not missed. [timeout] bounds
  /// the whole wait, including the snapshot, with a `TimeoutException`.
  /// [cancellationToken] stops only this caller with
  /// [QuickBlueErrorCode.cancelled]. Both release this wait's event subscription;
  /// neither initiates, modifies, or cancels platform bonding. Omitting both
  /// options preserves an unbounded wait. External `Future.timeout` composition
  /// does not release the underlying wait's subscription.
  Future<BluetoothBondState> waitForBondState(
    BluetoothBondState targetState, {
    Duration? timeout,
    QuickBlueCancellationToken? cancellationToken,
  }) {
    return QuickBlueInstrumentation.observeFuture<BluetoothBondState>(
      kind: QuickBlueOperationKind.waitForBondState,
      deviceId: deviceId,
      targetBondState: targetState,
      action: () => _waitForBondState(
        targetState,
        timeout: timeout,
        cancellationToken: cancellationToken,
      ),
    );
  }

  Future<BluetoothBondState> _waitForBondState(
    BluetoothBondState targetState, {
    Duration? timeout,
    QuickBlueCancellationToken? cancellationToken,
  }) async {
    QuickBlueException cancelled() => QuickBlueException(
      code: QuickBlueErrorCode.cancelled,
      failureReason: QuickBlueFailureReason.callerCancelled,
      operation: 'waitForBondState',
      deviceId: deviceId,
      message: 'The caller stopped waiting for waitForBondState on $deviceId.',
    );
    if (timeout != null && timeout.isNegative) {
      throw ArgumentError.value(timeout, 'timeout');
    }
    if (cancellationToken?.isCancelled ?? false) throw cancelled();

    final stateEvents = StreamQueue(
      bondStateStream.where((event) => event.state == targetState),
    );
    final stopped = Completer<BluetoothBondState>();
    void cancel() {
      if (!stopped.isCompleted) stopped.completeError(cancelled());
    }

    Timer? timer;

    try {
      // Attach error handlers before registering cancellation or invoking the
      // snapshot: a platform implementation can synchronously cancel the token.
      final snapshot = Completer<BluetoothBondState>();
      final current = Future.any([snapshot.future, stopped.future]);
      cancellationToken?.addListener(cancel);
      if (timeout != null) {
        timer = Timer(timeout, () {
          if (!stopped.isCompleted) {
            stopped.completeError(
              TimeoutException(
                'waitForBondState for Bluetooth device $deviceId',
                timeout,
              ),
            );
          }
        });
      }
      snapshot.complete(
        Future<BluetoothBondState>.sync(() => _platform.bondState(deviceId)),
      );
      final currentState = await current;
      if (currentState == targetState) {
        return currentState;
      }
      return await Future.any([
        stateEvents.next.then((event) => event.state),
        stopped.future,
      ]);
    } finally {
      timer?.cancel();
      cancellationToken?.removeListener(cancel);
      // A target event may never arrive. Do not wait for a pending next request
      // before detaching the caller's platform subscription.
      await stateEvents.cancel(immediate: true);
    }
  }

  /// Starts pairing/bonding with this device.
  Future<void> pair() {
    return QuickBlueInstrumentation.observeFuture<void>(
      kind: QuickBlueOperationKind.pair,
      deviceId: deviceId,
      action: () => _platform.pair(deviceId),
    );
  }

  /// Explicitly attempts the platform's best recovery for [error].
  ///
  /// Normal connection and characteristic operations invoke this recovery
  /// automatically before surfacing a terminal security exception.
  Future<QuickBlueSecurityRecoveryResult> recoverSecurity(
    QuickBlueSecurityException error,
  ) {
    return _platform.recoverSecurity(deviceId, error);
  }

  /// Discovers services and characteristics for this device.
  ///
  /// Completes after the platform reports discovery completion. Concurrent
  /// calls share one discovery. Disconnecting the device cancels a pending
  /// discovery with [QuickBlueErrorCode.cancelled].
  ///
  /// [timeout] and [cancellationToken] release only this caller's interest.
  /// Outstanding work is retained until completion or native invalidation, so
  /// retries join it and late callbacks cannot complete a replacement request.
  Future<List<BluetoothService>> discoverServices({
    Duration? timeout,
    QuickBlueCancellationToken? cancellationToken,
  }) {
    return QuickBlueInstrumentation.observeFuture<List<BluetoothService>>(
      kind: QuickBlueOperationKind.discoverServices,
      deviceId: deviceId,
      action: () => _platform.waitForDeviceOperation<List<BluetoothService>>(
        deviceId: deviceId,
        operation: 'discoverServices',
        timeout: timeout,
        cancellationToken: cancellationToken,
        action: () => _discoverServices(deviceId),
      ),
      measurements: (services) => <QuickBlueOperationMeasurement, num>{
        QuickBlueOperationMeasurement.resultCount: services.length,
      },
    );
  }

  /// Discovers services and returns a GATT view for characteristic lookup.
  ///
  /// Prefer this when call sites know characteristic UUIDs but not service
  /// UUIDs yet.
  Future<BluetoothGatt> discoverGatt({
    Duration? timeout,
    QuickBlueCancellationToken? cancellationToken,
  }) async {
    final discovery = discoverServices(
      timeout: timeout,
      cancellationToken: cancellationToken,
    );
    final generation = _gattGeneration();
    final services = await discovery;
    return BluetoothGatt.internal(
      device: this,
      services: services,
      isValid: () => _gattGeneration() == generation,
    );
  }

  /// Returns a handle for a characteristic under [service].
  ///
  /// No platform work is started until the returned handle is used.
  BluetoothCharacteristic characteristic(
    String service,
    String characteristic,
  ) {
    return BluetoothCharacteristic.internal(
      deviceId: deviceId,
      serviceId: service,
      characteristicId: characteristic,
      platform: _platform,
    );
  }

  /// Creates an internal handle with a submission-time snapshot guard.
  @internal
  BluetoothCharacteristic snapshotBoundCharacteristic(
    String service,
    String characteristic,
    bool Function() isValidSnapshot,
  ) {
    return BluetoothCharacteristic.internal(
      deviceId: deviceId,
      serviceId: service,
      characteristicId: characteristic,
      platform: _platform,
      isValidSnapshot: isValidSnapshot,
    );
  }

  /// Enables or disables notifications or indications for a characteristic.
  Future<void> setNotifiable(
    String service,
    String characteristic,
    BleInputProperty bleInputProperty,
  ) {
    return QuickBlueInstrumentation.observeFuture<void>(
      kind: QuickBlueOperationKind.setNotifiable,
      deviceId: deviceId,
      serviceId: service,
      characteristicId: characteristic,
      inputProperty: bleInputProperty,
      action: () => _platform.runWithSecurityRecovery(
        deviceId,
        () => _platform.setNotifiable(
          deviceId,
          service,
          characteristic,
          bleInputProperty,
        ),
      ),
    );
  }

  /// Reads a characteristic value.
  Future<Uint8List> readValue(String service, String characteristic) async {
    return this.characteristic(service, characteristic).read();
  }

  /// Writes a characteristic value.
  Future<void> writeValue(
    String service,
    String characteristic,
    Uint8List value,
    BleOutputProperty bleOutputProperty,
  ) {
    return this
        .characteristic(service, characteristic)
        .write(value, bleOutputProperty);
  }

  /// Writes a characteristic value as sequential chunks.
  ///
  /// This delegates to [BluetoothCharacteristic.writeInChunks]. Each chunk is
  /// a separate write, and [chunkSize] must be greater than zero.
  Future<void> writeValueInChunks(
    String service,
    String characteristic,
    Uint8List value,
    BleOutputProperty bleOutputProperty, {
    required int chunkSize,
  }) {
    return this
        .characteristic(service, characteristic)
        .writeInChunks(value, bleOutputProperty, chunkSize: chunkSize);
  }

  /// Returns the native maximum payload for the selected write mode, or null
  /// when the platform cannot directly report it. Never derived from MTU.
  ///
  /// The result describes transport capacity, not application framing or a
  /// guarantee that every characteristic accepts that length.
  Future<int?> maximumWriteValueLength(BleOutputProperty bleOutputProperty) {
    return _platform.maximumWriteValueLength(deviceId, bleOutputProperty);
  }

  /// Requests or returns the negotiated MTU, depending on platform support.
  ///
  /// Identical requests share outstanding work. [timeout] and
  /// [cancellationToken] stop only this caller's wait, not MTU negotiation.
  Future<int> requestMtu(
    int expectedMtu, {
    Duration? timeout,
    QuickBlueCancellationToken? cancellationToken,
  }) {
    return QuickBlueInstrumentation.observeFuture<int>(
      kind: QuickBlueOperationKind.requestMtu,
      deviceId: deviceId,
      requestedMtu: expectedMtu,
      action: () => _platform.waitForDeviceOperation<int>(
        deviceId: deviceId,
        operation: 'requestMtu',
        argument: expectedMtu,
        timeout: timeout,
        cancellationToken: cancellationToken,
        action: () => _platform.requestMtu(deviceId, expectedMtu),
      ),
      measurements: (mtu) => <QuickBlueOperationMeasurement, num>{
        QuickBlueOperationMeasurement.negotiatedMtu: mtu,
      },
    );
  }

  /// Asks for a faster or lower-power link. Android only; returns false
  /// where unsupported. The device may still request other parameters.
  Future<bool> requestConnectionPriority(BleConnectionPriority priority) {
    return _platform.requestConnectionPriority(deviceId, priority);
  }

  /// Opens a BLE L2CAP socket for this device.
  Future<BleL2capSocket> openL2cap(int psm) {
    return QuickBlueInstrumentation.observeFuture<BleL2capSocket>(
      kind: QuickBlueOperationKind.openL2cap,
      deviceId: deviceId,
      l2capPsm: psm,
      action: () => _platform.openL2cap(deviceId, psm),
    );
  }
}
