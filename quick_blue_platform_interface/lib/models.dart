import 'dart:async';
import 'dart:typed_data';

import 'package:collection/collection.dart';

import 'src/quick_blue_exception.dart';

const _stringListEquality = ListEquality<String>();
const _deepEquality = DeepCollectionEquality();

/// Bluetooth adapter state.
enum BlueBluetoothState {
  /// The platform has not reported a known state yet.
  unknown,

  /// Bluetooth is not available on this device.
  unavailable,

  /// The app is not authorized to use Bluetooth.
  unauthorized,

  /// Bluetooth is available but powered off.
  poweredOff,

  /// Bluetooth is powered on and usable.
  poweredOn,
}

/// Pairing and bond-state behavior exposed by the platform implementation.
enum BluetoothBondingCapability {
  /// Pairing and bond-state lookup are unavailable.
  unsupported,

  /// Bond state can be queried and pairing can be initiated.
  queryAndPair,

  /// Bond state can be queried, pairing can be initiated, and changes stream.
  queryPairAndObserve,
}

/// MTU behavior exposed through `requestMtu`.
enum BluetoothMtuCapability {
  /// The negotiated MTU cannot be requested or read reliably.
  unsupported,

  /// The platform negotiates automatically and returns the negotiated MTU.
  readNegotiated,

  /// The platform can request a specific MTU.
  requestable,
}

/// Detail available when the remote GATT database changes.
enum BluetoothGattServiceChangeCapability {
  /// The platform cannot report GATT database changes.
  unsupported,

  /// The platform reports that the database changed without specific UUIDs.
  databaseOnly,

  /// The platform also reports the service UUIDs it invalidated.
  invalidatedServices,
}

/// Restrictions on looking up devices connected at the system level.
enum BluetoothConnectedDeviceLookupCapability {
  /// Connected devices can be looked up without a service filter.
  unrestricted,

  /// At least one service UUID must be supplied for lookup.
  requiresServiceUuids,

  /// System-wide connected-device enumeration is unavailable.
  unsupported,
}

/// Runtime capabilities of the active Quick Blue platform implementation.
///
/// These values describe implemented behavior for the current operating
/// system and device. Bluetooth power and authorization are separate runtime
/// state and are not represented here.
class QuickBlueCapabilities {
  const QuickBlueCapabilities({
    required this.bonding,
    required this.mtu,
    required this.gattServiceChanges,
    required this.connectedDeviceLookup,
    required this.supportsL2capSockets,
    required this.supportsCompanionAssociation,
    required this.supportsAppleAccessorySetup,
  });

  /// Pairing and bond-state behavior.
  final BluetoothBondingCapability bonding;

  /// MTU request and reporting behavior.
  final BluetoothMtuCapability mtu;

  /// GATT service-change event detail.
  final BluetoothGattServiceChangeCapability gattServiceChanges;

  /// Connected-device lookup restrictions.
  final BluetoothConnectedDeviceLookupCapability connectedDeviceLookup;

  /// Whether LE credit-based L2CAP sockets can be opened.
  final bool supportsL2capSockets;

  /// Whether Android companion-device association is available.
  final bool supportsCompanionAssociation;

  /// Whether Apple AccessorySetupKit is available.
  final bool supportsAppleAccessorySetup;

  /// Whether bond state can be queried and pairing can be initiated.
  bool get supportsPairing => bonding != BluetoothBondingCapability.unsupported;

  /// Whether bond-state changes are emitted.
  bool get supportsBondStateChanges =>
      bonding == BluetoothBondingCapability.queryPairAndObserve;

  /// Whether remote GATT database changes are emitted.
  bool get supportsGattServiceChanges =>
      gattServiceChanges != BluetoothGattServiceChangeCapability.unsupported;

  /// Whether GATT change events can identify invalidated service UUIDs.
  bool get reportsInvalidatedServiceUuids =>
      gattServiceChanges ==
      BluetoothGattServiceChangeCapability.invalidatedServices;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is QuickBlueCapabilities &&
            other.bonding == bonding &&
            other.mtu == mtu &&
            other.gattServiceChanges == gattServiceChanges &&
            other.connectedDeviceLookup == connectedDeviceLookup &&
            other.supportsL2capSockets == supportsL2capSockets &&
            other.supportsCompanionAssociation ==
                supportsCompanionAssociation &&
            other.supportsAppleAccessorySetup == supportsAppleAccessorySetup;
  }

  @override
  int get hashCode => Object.hash(
    bonding,
    mtu,
    gattServiceChanges,
    connectedDeviceLookup,
    supportsL2capSockets,
    supportsCompanionAssociation,
    supportsAppleAccessorySetup,
  );

  @override
  String toString() {
    return 'QuickBlueCapabilities('
        'bonding: $bonding, '
        'mtu: $mtu, '
        'gattServiceChanges: $gattServiceChanges, '
        'connectedDeviceLookup: $connectedDeviceLookup, '
        'supportsL2capSockets: $supportsL2capSockets, '
        'supportsCompanionAssociation: $supportsCompanionAssociation, '
        'supportsAppleAccessorySetup: $supportsAppleAccessorySetup'
        ')';
  }
}

/// A Bluetooth LE advertisement result.
///
/// Byte payloads and collections are defensively copied.
class BlueScanResult {
  BlueScanResult({
    required this.name,
    required this.deviceId,
    Uint8List? manufacturerDataHead,
    Uint8List? manufacturerData,
    required this.rssi,
    DateTime? advertisedDateTime,
    List<String> serviceUuids = const [],
    Map<String, Uint8List> serviceData = const <String, Uint8List>{},
  }) : _manufacturerDataHead = _copyBytes(manufacturerDataHead),
       _manufacturerData = _copyBytes(manufacturerData),
       advertisedDateTime = advertisedDateTime ?? DateTime.now(),
       serviceUuids = List<String>.unmodifiable(serviceUuids),
       _serviceData = _copyStringByteMap(serviceData);

  /// Creates a scan result from a platform event map.
  BlueScanResult.fromMap(Map<String, dynamic> map)
    : name = map['name'] as String,
      deviceId = map['deviceId'] as String,
      _manufacturerDataHead = _copyBytes(map['manufacturerDataHead']),
      _manufacturerData = _copyBytes(map['manufacturerData']),
      rssi = map['rssi'] as int,
      advertisedDateTime =
          map['advertisedDateTime'] as DateTime? ?? DateTime.now(),
      serviceUuids = List<String>.unmodifiable(
        (map['serviceUuids'] as List<dynamic>?)?.cast<String>() ?? <String>[],
      ),
      _serviceData = _copyStringByteMap(
        (map['serviceData'] as Map<dynamic, dynamic>?)
                ?.cast<String, Uint8List>() ??
            <String, Uint8List>{},
      );

  /// Advertised device name, or an empty string when absent.
  final String name;

  /// Platform-specific device identifier.
  final String deviceId;

  final Uint8List _manufacturerDataHead;
  final Uint8List _manufacturerData;

  /// Received signal strength in dBm.
  final int rssi;

  /// Time this advertisement was emitted to Dart.
  ///
  /// Defaults to `DateTime.now()` when the platform event has no timestamp.
  final DateTime advertisedDateTime;

  /// Advertised service UUIDs.
  final List<String> serviceUuids;

  final Map<String, Uint8List> _serviceData;

  /// Manufacturer data prefix when the platform exposes one separately.
  Uint8List get manufacturerDataHead => _copyBytes(_manufacturerDataHead);

  /// The full manufacturer data when available, otherwise the advertised
  /// "head". Platforms that only surface advertisement data populate the head,
  /// so fall back to it when the full payload is absent (null or empty).
  Uint8List get manufacturerData {
    final data = _manufacturerData.isNotEmpty
        ? _manufacturerData
        : _manufacturerDataHead;
    return _copyBytes(data);
  }

  /// Service data keyed by service UUID.
  Map<String, Uint8List> get serviceData => _copyStringByteMap(_serviceData);

  /// Converts this result to a platform event map.
  Map<String, dynamic> toMap() => {
    'name': name,
    'deviceId': deviceId,
    'manufacturerDataHead': manufacturerDataHead,
    'manufacturerData': _copyBytes(_manufacturerData),
    'rssi': rssi,
    'advertisedDateTime': advertisedDateTime,
    'serviceUuids': serviceUuids,
    'serviceData': serviceData,
  };

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BlueScanResult &&
            other.name == name &&
            other.deviceId == deviceId &&
            _deepEquality.equals(
              other._manufacturerDataHead,
              _manufacturerDataHead,
            ) &&
            _deepEquality.equals(other._manufacturerData, _manufacturerData) &&
            other.rssi == rssi &&
            other.advertisedDateTime == advertisedDateTime &&
            _stringListEquality.equals(other.serviceUuids, serviceUuids) &&
            _deepEquality.equals(other._serviceData, _serviceData);
  }

  @override
  int get hashCode {
    return Object.hash(
      name,
      deviceId,
      _deepEquality.hash(_manufacturerDataHead),
      _deepEquality.hash(_manufacturerData),
      rssi,
      advertisedDateTime,
      _stringListEquality.hash(serviceUuids),
      _deepEquality.hash(_serviceData),
    );
  }

  @override
  String toString() {
    return 'BlueScanResult('
        'name: $name, '
        'deviceId: $deviceId, '
        'manufacturerDataHead: ${_manufacturerDataHead.toList()}, '
        'manufacturerData: ${_manufacturerData.toList()}, '
        'rssi: $rssi, '
        'advertisedDateTime: $advertisedDateTime, '
        'serviceUuids: $serviceUuids, '
        'serviceData: ${_stringByteMapToString(_serviceData)}'
        ')';
  }
}

/// Filters used when scanning for advertisements.
///
/// Platforms may apply supported filters natively. Quick Blue also applies
/// [serviceData] and [rssi] to emitted results so behavior is consistent when a
/// platform cannot apply those filters during discovery.
class ScanFilter {
  ScanFilter({
    List<String> serviceUuids = const [],
    Map<String, Uint8List>? serviceData,
    Map<int, Uint8List>? manufacturerData,
    this.rssi,
  }) : serviceUuids = List<String>.unmodifiable(serviceUuids),
       _serviceData = _copyServiceDataFilter(serviceData),
       _manufacturerData = _copyManufacturerData(manufacturerData);

  const ScanFilter._empty()
    : serviceUuids = const <String>[],
      _serviceData = null,
      _manufacturerData = null,
      rssi = null;

  /// A filter that accepts all advertisements.
  static const empty = ScanFilter._empty();

  /// Service UUIDs to match.
  final List<String> serviceUuids;

  final Map<String, Uint8List>? _serviceData;

  final Map<int, Uint8List>? _manufacturerData;

  /// Minimum RSSI in dBm.
  final int? rssi;

  /// Service data to match, keyed by service UUID.
  ///
  /// Each value is matched as a payload prefix. An empty value matches any
  /// service data advertised for that UUID. Multiple entries use OR semantics.
  Map<String, Uint8List>? get serviceData {
    final data = _serviceData;
    return data == null ? null : _copyServiceDataFilter(data);
  }

  /// Manufacturer data keyed by company identifier.
  Map<int, Uint8List>? get manufacturerData {
    final data = _manufacturerData;
    return data == null ? null : _copyManufacturerData(data);
  }

  /// A deep copy of this filter.
  ///
  /// The managed scan coordinator stores a caller-supplied filter for the
  /// lifetime of a scan; copying on the way in means a caller mutating its own
  /// lists or maps afterwards cannot change what an active scan matches.
  ScanFilter copy() {
    return ScanFilter(
      serviceUuids: serviceUuids,
      serviceData: _serviceData == null
          ? null
          : _copyServiceDataFilter(_serviceData),
      manufacturerData: _manufacturerData == null
          ? null
          : _copyManufacturerData(_manufacturerData),
      rssi: rssi,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ScanFilter &&
            _stringListEquality.equals(serviceUuids, other.serviceUuids) &&
            _deepEquality.equals(_serviceData, other._serviceData) &&
            _deepEquality.equals(_manufacturerData, other._manufacturerData) &&
            other.rssi == rssi;
  }

  @override
  int get hashCode {
    return Object.hash(
      _stringListEquality.hash(serviceUuids),
      _deepEquality.hash(_serviceData),
      _deepEquality.hash(_manufacturerData),
      rssi,
    );
  }

  @override
  String toString() {
    return 'ScanFilter('
        'serviceUuids: $serviceUuids, '
        'serviceData: ${_nullableStringByteMapToString(_serviceData)}, '
        'manufacturerData: ${_intByteMapToString(_manufacturerData)}, '
        'rssi: $rssi'
        ')';
  }
}

/// Common scan power/latency preference.
enum ScanMode {
  /// Favor lower power usage.
  lowPower,

  /// Balance power and discovery latency.
  balanced,

  /// Favor faster discovery.
  lowLatency,
}

/// Cross-platform and platform-specific scan options.
///
/// Common options are mapped to native options where possible. Platform-specific
/// options win when both are provided.
class ScanOptions {
  const ScanOptions({
    this.allowDuplicates,
    this.scanMode,
    this.android = const AndroidScanOptions(),
    this.darwin = DarwinScanOptions.defaults,
    this.linux = const LinuxScanOptions(),
    this.windows = const WindowsScanOptions(),
  });

  /// Default scan options.
  static const defaults = ScanOptions();

  /// Whether duplicate advertisements should be emitted.
  ///
  /// When false, managed scan streams suppress repeated device ids in Dart.
  final bool? allowDuplicates;

  /// Common scan mode mapped to each platform when possible.
  final ScanMode? scanMode;

  /// Android-specific scan options.
  ///
  /// These map to Android `ScanSettings` fields.
  final AndroidScanOptions android;

  /// iOS and macOS scan options.
  ///
  /// These map to CoreBluetooth scan options.
  final DarwinScanOptions darwin;

  /// Linux BlueZ scan options.
  ///
  /// These map to BlueZ discovery filters.
  final LinuxScanOptions linux;

  /// Windows scan options.
  ///
  /// These map to `BluetoothLEAdvertisementWatcher` options.
  final WindowsScanOptions windows;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ScanOptions &&
            other.allowDuplicates == allowDuplicates &&
            other.scanMode == scanMode &&
            other.android == android &&
            other.darwin == darwin &&
            other.linux == linux &&
            other.windows == windows;
  }

  @override
  int get hashCode {
    return Object.hash(
      allowDuplicates,
      scanMode,
      android,
      darwin,
      linux,
      windows,
    );
  }

  @override
  String toString() {
    return 'ScanOptions('
        'allowDuplicates: $allowDuplicates, '
        'scanMode: $scanMode, '
        'android: $android, '
        'darwin: $darwin, '
        'linux: $linux, '
        'windows: $windows'
        ')';
  }

  /// A copy of these options.
  ///
  /// The managed scan coordinator stores caller-supplied options for the
  /// lifetime of a scan; a deep copy of the Darwin sub-options (the only mutable
  /// content) keeps a later caller mutation from changing an active scan.
  ScanOptions copy() {
    return ScanOptions(
      allowDuplicates: allowDuplicates,
      scanMode: scanMode,
      android: android,
      darwin: DarwinScanOptions(
        allowDuplicates: darwin.allowDuplicates,
        solicitedServiceUuids: darwin.solicitedServiceUuids,
      ),
      linux: linux,
      windows: windows,
    );
  }
}

/// Android `ScanSettings` scan mode.
enum AndroidScanMode {
  /// Use Android opportunistic scanning.
  opportunistic,

  /// Favor lower power usage.
  lowPower,

  /// Balance power and discovery latency.
  balanced,

  /// Favor faster discovery.
  lowLatency,
}

/// Android scan callback type.
enum AndroidScanCallbackType {
  /// Report all matching advertisements.
  allMatches,

  /// Report the first match for each device.
  firstMatch,

  /// Report when a matched device is considered lost.
  matchLost,

  /// Report both first-match and match-lost events.
  firstMatchAndMatchLost,
}

/// Android scan match mode.
enum AndroidScanMatchMode {
  /// Match more aggressively.
  aggressive,

  /// Match more conservatively.
  sticky,
}

/// Android maximum advertisement matches.
enum AndroidScanNumOfMatches {
  /// Match one advertisement per filter.
  one,

  /// Match a small number of advertisements per filter.
  few,

  /// Match as many advertisements as Android allows.
  max,
}

/// Android LE PHY preference.
enum AndroidScanPhy {
  /// Use LE 1M PHY.
  le1m,

  /// Use LE coded PHY.
  leCoded,

  /// Use all supported PHYs.
  allSupported,
}

/// Android-specific scan options.
class AndroidScanOptions {
  const AndroidScanOptions({
    this.scanMode,
    this.callbackType = AndroidScanCallbackType.allMatches,
    this.matchMode = AndroidScanMatchMode.sticky,
    this.numOfMatches,
    this.reportDelay = Duration.zero,
    this.legacy,
    this.phy,
  });

  /// Overrides the common [ScanOptions.scanMode] on Android.
  final AndroidScanMode? scanMode;

  /// Native scan callback type.
  final AndroidScanCallbackType callbackType;

  /// Native scan match mode.
  final AndroidScanMatchMode matchMode;

  /// Native maximum matches per filter.
  final AndroidScanNumOfMatches? numOfMatches;

  /// Native report delay.
  ///
  /// A non-zero value allows Android to batch scan results.
  final Duration reportDelay;

  /// Whether to restrict scanning to legacy advertisements.
  final bool? legacy;

  /// Native PHY preference.
  final AndroidScanPhy? phy;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AndroidScanOptions &&
            other.scanMode == scanMode &&
            other.callbackType == callbackType &&
            other.matchMode == matchMode &&
            other.numOfMatches == numOfMatches &&
            other.reportDelay == reportDelay &&
            other.legacy == legacy &&
            other.phy == phy;
  }

  @override
  int get hashCode {
    return Object.hash(
      scanMode,
      callbackType,
      matchMode,
      numOfMatches,
      reportDelay,
      legacy,
      phy,
    );
  }

  @override
  String toString() {
    return 'AndroidScanOptions('
        'scanMode: $scanMode, '
        'callbackType: $callbackType, '
        'matchMode: $matchMode, '
        'numOfMatches: $numOfMatches, '
        'reportDelay: $reportDelay, '
        'legacy: $legacy, '
        'phy: $phy'
        ')';
  }
}

/// iOS and macOS scan options.
class DarwinScanOptions {
  factory DarwinScanOptions({
    bool? allowDuplicates,
    List<String> solicitedServiceUuids = const <String>[],
  }) {
    return DarwinScanOptions._(
      allowDuplicates: allowDuplicates,
      solicitedServiceUuids: List<String>.unmodifiable(solicitedServiceUuids),
    );
  }

  const DarwinScanOptions._({
    this.allowDuplicates,
    this.solicitedServiceUuids = const <String>[],
  });

  /// Default Darwin scan options.
  static const defaults = DarwinScanOptions._();

  /// Whether duplicate advertisements should be emitted.
  ///
  /// If null, the common [ScanOptions.allowDuplicates] value is used.
  final bool? allowDuplicates;

  /// Solicited service UUIDs passed to CoreBluetooth.
  final List<String> solicitedServiceUuids;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DarwinScanOptions &&
            other.allowDuplicates == allowDuplicates &&
            _stringListEquality.equals(
              solicitedServiceUuids,
              other.solicitedServiceUuids,
            );
  }

  @override
  int get hashCode {
    return Object.hash(
      allowDuplicates,
      _stringListEquality.hash(solicitedServiceUuids),
    );
  }

  @override
  String toString() {
    return 'DarwinScanOptions('
        'allowDuplicates: $allowDuplicates, '
        'solicitedServiceUuids: $solicitedServiceUuids'
        ')';
  }
}

/// BlueZ discovery transport.
enum LinuxScanTransport {
  /// Let BlueZ choose the transport.
  auto,

  /// Use BR/EDR discovery.
  bredr,

  /// Use LE discovery.
  le,
}

/// Linux BlueZ scan options.
class LinuxScanOptions {
  const LinuxScanOptions({
    this.rssi,
    this.pathloss,
    this.transport = LinuxScanTransport.le,
    this.duplicateData,
    this.discoverable,
    this.pattern,
  });

  /// BlueZ RSSI discovery filter.
  final int? rssi;

  /// BlueZ pathloss discovery filter.
  final int? pathloss;

  /// BlueZ transport filter.
  final LinuxScanTransport transport;

  /// BlueZ duplicate data filter.
  ///
  /// When false, BlueZ may suppress repeated advertisement data.
  final bool? duplicateData;

  /// BlueZ discoverable filter.
  final bool? discoverable;

  /// BlueZ pattern filter.
  ///
  /// Matches device address or name according to BlueZ discovery filter rules.
  final String? pattern;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LinuxScanOptions &&
            other.rssi == rssi &&
            other.pathloss == pathloss &&
            other.transport == transport &&
            other.duplicateData == duplicateData &&
            other.discoverable == discoverable &&
            other.pattern == pattern;
  }

  @override
  int get hashCode {
    return Object.hash(
      rssi,
      pathloss,
      transport,
      duplicateData,
      discoverable,
      pattern,
    );
  }

  @override
  String toString() {
    return 'LinuxScanOptions('
        'rssi: $rssi, '
        'pathloss: $pathloss, '
        'transport: $transport, '
        'duplicateData: $duplicateData, '
        'discoverable: $discoverable, '
        'pattern: $pattern'
        ')';
  }
}

/// Windows advertisement watcher scanning mode.
enum WindowsScanMode {
  /// Use passive scanning.
  passive,

  /// Use active scanning.
  active,

  /// Do not scan for advertisements.
  none,
}

/// Windows signal strength filter options.
class WindowsSignalStrengthFilter {
  const WindowsSignalStrengthFilter({
    this.inRangeThresholdInDBm,
    this.outOfRangeThresholdInDBm,
    this.outOfRangeTimeout,
    this.samplingInterval,
  });

  /// RSSI threshold for entering range.
  ///
  /// When [ScanFilter.rssi] is set and this is null, Windows uses that RSSI as
  /// the in-range threshold.
  final int? inRangeThresholdInDBm;

  /// RSSI threshold for leaving range.
  final int? outOfRangeThresholdInDBm;

  /// Delay before an out-of-range event is emitted.
  final Duration? outOfRangeTimeout;

  /// Sampling interval for signal strength changes.
  final Duration? samplingInterval;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is WindowsSignalStrengthFilter &&
            other.inRangeThresholdInDBm == inRangeThresholdInDBm &&
            other.outOfRangeThresholdInDBm == outOfRangeThresholdInDBm &&
            other.outOfRangeTimeout == outOfRangeTimeout &&
            other.samplingInterval == samplingInterval;
  }

  @override
  int get hashCode {
    return Object.hash(
      inRangeThresholdInDBm,
      outOfRangeThresholdInDBm,
      outOfRangeTimeout,
      samplingInterval,
    );
  }

  @override
  String toString() {
    return 'WindowsSignalStrengthFilter('
        'inRangeThresholdInDBm: $inRangeThresholdInDBm, '
        'outOfRangeThresholdInDBm: $outOfRangeThresholdInDBm, '
        'outOfRangeTimeout: $outOfRangeTimeout, '
        'samplingInterval: $samplingInterval'
        ')';
  }
}

/// Windows-specific scan options.
class WindowsScanOptions {
  const WindowsScanOptions({this.scanningMode, this.signalStrengthFilter});

  /// Native advertisement watcher scanning mode.
  final WindowsScanMode? scanningMode;

  /// Native signal strength filter.
  final WindowsSignalStrengthFilter? signalStrengthFilter;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is WindowsScanOptions &&
            other.scanningMode == scanningMode &&
            other.signalStrengthFilter == signalStrengthFilter;
  }

  @override
  int get hashCode => Object.hash(scanningMode, signalStrengthFilter);

  @override
  String toString() {
    return 'WindowsScanOptions('
        'scanningMode: $scanningMode, '
        'signalStrengthFilter: $signalStrengthFilter'
        ')';
  }
}

/// Bluetooth discovery rules for an Apple AccessorySetupKit picker item.
///
/// The service UUID and name substring must also be declared by the app under
/// `NSAccessorySetupBluetoothServices` and
/// `NSAccessorySetupBluetoothNames`, respectively.
class AppleAccessoryDiscovery {
  AppleAccessoryDiscovery({
    required this.serviceUuid,
    this.nameSubstring,
    Uint8List? serviceData,
    Uint8List? serviceDataMask,
    this.immediate = false,
  }) : _serviceData = _copyNullableBytes(serviceData),
       _serviceDataMask = _copyNullableBytes(serviceDataMask) {
    if (serviceUuid.isEmpty) {
      throw ArgumentError.value(
        serviceUuid,
        'serviceUuid',
        'must not be empty',
      );
    }
    if (nameSubstring?.isEmpty ?? false) {
      throw ArgumentError.value(
        nameSubstring,
        'nameSubstring',
        'must not be empty',
      );
    }
    if ((_serviceData == null) != (_serviceDataMask == null)) {
      throw ArgumentError(
        'serviceData and serviceDataMask must either both be provided or '
        'both be omitted',
      );
    }
    if (_serviceData != null &&
        _serviceData.length != _serviceDataMask!.length) {
      throw ArgumentError(
        'serviceData and serviceDataMask must have the same length',
      );
    }
  }

  /// Bluetooth service UUID advertised by matching accessories.
  final String serviceUuid;

  /// Optional substring of the over-the-air Bluetooth name.
  final String? nameSubstring;

  final Uint8List? _serviceData;
  final Uint8List? _serviceDataMask;

  /// Optional service-data bytes matched by [serviceDataMask].
  Uint8List? get serviceData => _copyNullableBytes(_serviceData);

  /// Mask applied while matching [serviceData].
  Uint8List? get serviceDataMask => _copyNullableBytes(_serviceDataMask);

  /// Whether the accessory must be in the immediate physical vicinity.
  final bool immediate;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AppleAccessoryDiscovery &&
            other.serviceUuid == serviceUuid &&
            other.nameSubstring == nameSubstring &&
            _deepEquality.equals(other._serviceData, _serviceData) &&
            _deepEquality.equals(other._serviceDataMask, _serviceDataMask) &&
            other.immediate == immediate;
  }

  @override
  int get hashCode => Object.hash(
    serviceUuid,
    nameSubstring,
    _deepEquality.hash(_serviceData),
    _deepEquality.hash(_serviceDataMask),
    immediate,
  );

  @override
  String toString() {
    return 'AppleAccessoryDiscovery('
        'serviceUuid: $serviceUuid, '
        'nameSubstring: $nameSubstring, '
        'serviceData: ${_serviceData?.toList()}, '
        'serviceDataMask: ${_serviceDataMask?.toList()}, '
        'immediate: $immediate'
        ')';
  }
}

/// Product presentation and discovery rules for AccessorySetupKit.
class AppleAccessoryPickerItem {
  AppleAccessoryPickerItem({
    required this.displayName,
    required Uint8List productImage,
    required this.discovery,
    this.migrationDeviceId,
  }) : _productImage = _copyBytes(productImage) {
    if (displayName.isEmpty) {
      throw ArgumentError.value(
        displayName,
        'displayName',
        'must not be empty',
      );
    }
    if (_productImage.isEmpty) {
      throw ArgumentError.value(
        productImage,
        'productImage',
        'must contain encoded image bytes',
      );
    }
  }

  /// Friendly product name shown in the system picker.
  final String displayName;

  final Uint8List _productImage;

  /// Encoded PNG, JPEG, or other `UIImage`-compatible product artwork.
  Uint8List get productImage => _copyBytes(_productImage);

  /// Bluetooth discovery rules for this product.
  final AppleAccessoryDiscovery discovery;

  /// Existing CoreBluetooth peripheral UUID to migrate, when applicable.
  ///
  /// Migration must run before Quick Blue initializes CoreBluetooth.
  final String? migrationDeviceId;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AppleAccessoryPickerItem &&
            other.displayName == displayName &&
            _deepEquality.equals(other._productImage, _productImage) &&
            other.discovery == discovery &&
            other.migrationDeviceId == migrationDeviceId;
  }

  @override
  int get hashCode => Object.hash(
    displayName,
    _deepEquality.hash(_productImage),
    discovery,
    migrationDeviceId,
  );

  @override
  String toString() {
    return 'AppleAccessoryPickerItem('
        'displayName: $displayName, '
        'productImageLength: ${_productImage.length}, '
        'discovery: $discovery, '
        'migrationDeviceId: $migrationDeviceId'
        ')';
  }
}

/// A Bluetooth accessory authorized to this app by AccessorySetupKit.
class AppleAccessory {
  const AppleAccessory({required this.deviceId, required this.displayName});

  /// CoreBluetooth peripheral UUID accepted by [BluetoothDevice].
  final String deviceId;

  /// User-visible accessory name managed by the system.
  final String displayName;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AppleAccessory &&
            other.deviceId == deviceId &&
            other.displayName == displayName;
  }

  @override
  int get hashCode => Object.hash(deviceId, displayName);

  @override
  String toString() {
    return 'AppleAccessory('
        'deviceId: $deviceId, displayName: $displayName'
        ')';
  }
}

/// Request for Android companion-device association.
///
/// Association shows the platform picker and may return null when the user
/// cancels.
class CompanionAssociationRequest {
  CompanionAssociationRequest({
    List<BleCompanionFilter> filters = const <BleCompanionFilter>[],
    this.singleDevice = true,
  }) : filters = List<BleCompanionFilter>.unmodifiable(filters);

  /// Creates a BLE companion association request.
  CompanionAssociationRequest.ble({
    List<BleCompanionFilter> filters = const <BleCompanionFilter>[],
    bool singleDevice = true,
  }) : this(filters: filters, singleDevice: singleDevice);

  /// Filters shown in the system companion-device picker.
  ///
  /// An empty list lets Android show any compatible BLE device.
  final List<BleCompanionFilter> filters;

  /// Whether the picker should allow only one selected device.
  final bool singleDevice;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is CompanionAssociationRequest &&
            _deepEquality.equals(filters, other.filters) &&
            other.singleDevice == singleDevice;
  }

  @override
  int get hashCode => Object.hash(_deepEquality.hash(filters), singleDevice);

  @override
  String toString() {
    return 'CompanionAssociationRequest('
        'filters: $filters, '
        'singleDevice: $singleDevice'
        ')';
  }
}

/// A BLE filter for Android companion-device association.
///
/// Multiple fields narrow the same picker filter rather than creating separate
/// alternatives.
class BleCompanionFilter {
  BleCompanionFilter({
    this.deviceId,
    this.namePattern,
    List<String> serviceUuids = const <String>[],
    Map<int, Uint8List>? manufacturerData,
  }) : serviceUuids = List<String>.unmodifiable(serviceUuids),
       _manufacturerData = _copyManufacturerData(manufacturerData);

  /// Exact device identifier to match.
  ///
  /// A single-device request for a device that is already bonded or connected
  /// matches it by this identifier alone, since it may no longer advertise.
  final String? deviceId;

  /// Regular expression matched against advertised device names.
  final String? namePattern;

  /// Service UUIDs to match.
  final List<String> serviceUuids;

  final Map<int, Uint8List>? _manufacturerData;

  /// Manufacturer data keyed by company identifier.
  Map<int, Uint8List>? get manufacturerData {
    final data = _manufacturerData;
    return data == null ? null : _copyManufacturerData(data);
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BleCompanionFilter &&
            other.deviceId == deviceId &&
            other.namePattern == namePattern &&
            _stringListEquality.equals(serviceUuids, other.serviceUuids) &&
            _deepEquality.equals(_manufacturerData, other._manufacturerData);
  }

  @override
  int get hashCode {
    return Object.hash(
      deviceId,
      namePattern,
      _stringListEquality.hash(serviceUuids),
      _deepEquality.hash(_manufacturerData),
    );
  }

  @override
  String toString() {
    return 'BleCompanionFilter('
        'deviceId: $deviceId, '
        'namePattern: $namePattern, '
        'serviceUuids: $serviceUuids, '
        'manufacturerData: ${_intByteMapToString(_manufacturerData)}'
        ')';
  }
}

Uint8List _copyBytes(Object? bytes) {
  if (bytes == null) {
    return Uint8List(0);
  }

  return Uint8List.fromList((bytes as Uint8List));
}

Uint8List? _copyNullableBytes(Uint8List? bytes) {
  return bytes == null ? null : Uint8List.fromList(bytes);
}

Map<int, Uint8List>? _copyManufacturerData(
  Map<int, Uint8List>? manufacturerData,
) {
  if (manufacturerData == null || manufacturerData.isEmpty) {
    return null;
  }

  return Map<int, Uint8List>.unmodifiable(
    manufacturerData.map(
      (manufacturerId, data) =>
          MapEntry(manufacturerId, Uint8List.fromList(data)),
    ),
  );
}

Map<String, Uint8List>? _copyServiceDataFilter(
  Map<String, Uint8List>? serviceData,
) {
  if (serviceData == null || serviceData.isEmpty) {
    return null;
  }

  return _copyStringByteMap(serviceData);
}

Map<String, Uint8List> _copyStringByteMap(Map<String, Uint8List> data) {
  if (data.isEmpty) {
    return const <String, Uint8List>{};
  }

  return Map<String, Uint8List>.unmodifiable(
    data.map((key, value) => MapEntry(key, Uint8List.fromList(value))),
  );
}

String _intByteMapToString(Map<int, Uint8List>? data) {
  if (data == null) {
    return 'null';
  }

  return data.map((key, value) => MapEntry(key, value.toList())).toString();
}

String _stringByteMapToString(Map<String, Uint8List> data) {
  return data.map((key, value) => MapEntry(key, value.toList())).toString();
}

String _nullableStringByteMapToString(Map<String, Uint8List>? data) {
  return data == null ? 'null' : _stringByteMapToString(data);
}

/// Device connection state.
class BlueConnectionState {
  /// The device is disconnected.
  static const disconnected = BlueConnectionState._('disconnected');

  /// The device is connected.
  static const connected = BlueConnectionState._('connected');

  /// String value used by platform messages.
  final String value;

  const BlueConnectionState._(this.value);

  /// Parses a platform connection state value.
  static BlueConnectionState parse(String value) {
    if (value == disconnected.value) {
      return disconnected;
    } else if (value == connected.value) {
      return connected;
    }
    throw ArgumentError.value(value);
  }

  @override
  String toString() => value;
}

/// Retry behavior for a subscription-owned managed device connection.
///
/// The attempt count applies separately to each loss of an established
/// connection and resets after a successful reconnection. A null
/// [maxAttempts] retries until the managed connection is stopped.
class BluetoothReconnectionPolicy {
  BluetoothReconnectionPolicy({
    this.maxAttempts = 5,
    this.initialDelay = const Duration(seconds: 1),
    this.maxDelay = const Duration(seconds: 30),
    this.backoffMultiplier = 2,
  }) {
    final maxAttempts = this.maxAttempts;
    if (maxAttempts != null && maxAttempts <= 0) {
      throw ArgumentError.value(
        maxAttempts,
        'maxAttempts',
        'must be greater than zero or null',
      );
    }
    if (initialDelay.isNegative) {
      throw ArgumentError.value(
        initialDelay,
        'initialDelay',
        'must not be negative',
      );
    }
    if (maxDelay < initialDelay) {
      throw ArgumentError.value(
        maxDelay,
        'maxDelay',
        'must be greater than or equal to initialDelay',
      );
    }
    if (!backoffMultiplier.isFinite || backoffMultiplier < 1) {
      throw ArgumentError.value(
        backoffMultiplier,
        'backoffMultiplier',
        'must be finite and greater than or equal to one',
      );
    }
  }

  /// Default bounded exponential-backoff behavior.
  static final defaults = BluetoothReconnectionPolicy();

  /// Maximum reconnect attempts after each established connection loss.
  ///
  /// Null retries until the managed connection is explicitly stopped.
  final int? maxAttempts;

  /// Delay before the first reconnect attempt.
  final Duration initialDelay;

  /// Upper bound for calculated reconnect delays.
  final Duration maxDelay;

  /// Multiplier applied after each failed reconnect attempt.
  final double backoffMultiplier;

  /// Returns the delay before the one-based reconnect [attempt].
  Duration delayForAttempt(int attempt) {
    if (attempt <= 0) {
      throw ArgumentError.value(
        attempt,
        'attempt',
        'must be greater than zero',
      );
    }
    if (initialDelay == Duration.zero || backoffMultiplier == 1) {
      return initialDelay;
    }

    var delay = initialDelay;
    for (var currentAttempt = 1; currentAttempt < attempt; currentAttempt++) {
      final nextMicroseconds = delay.inMicroseconds * backoffMultiplier;
      if (!nextMicroseconds.isFinite ||
          nextMicroseconds >= maxDelay.inMicroseconds) {
        return maxDelay;
      }
      delay = Duration(microseconds: nextMicroseconds.round());
    }
    return delay;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BluetoothReconnectionPolicy &&
            other.maxAttempts == maxAttempts &&
            other.initialDelay == initialDelay &&
            other.maxDelay == maxDelay &&
            other.backoffMultiplier == backoffMultiplier;
  }

  @override
  int get hashCode =>
      Object.hash(maxAttempts, initialDelay, maxDelay, backoffMultiplier);

  @override
  String toString() {
    return 'BluetoothReconnectionPolicy('
        'maxAttempts: $maxAttempts, '
        'initialDelay: $initialDelay, '
        'maxDelay: $maxDelay, '
        'backoffMultiplier: $backoffMultiplier'
        ')';
  }
}

/// Result status for BLE operations reported by the platform.
enum BleStatus {
  /// The operation succeeded.
  success,

  /// The operation failed.
  failure,
}

/// Device pairing/bonding state.
enum BluetoothBondState {
  /// The platform cannot currently determine the bond state.
  unknown,

  /// The device is not bonded with the host.
  notBonded,

  /// Pairing or bonding is in progress.
  bonding,

  /// The device is bonded with the host.
  bonded,
}

/// A pairing/bonding state transition for a Bluetooth device.
class BluetoothBondStateChange {
  /// Creates a bond-state transition.
  const BluetoothBondStateChange({
    required this.deviceId,
    required this.state,
    required this.previousState,
  });

  /// Platform-specific device identifier.
  final String deviceId;

  /// Current pairing/bonding state.
  final BluetoothBondState state;

  /// Pairing/bonding state before this transition.
  final BluetoothBondState previousState;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BluetoothBondStateChange &&
            other.deviceId == deviceId &&
            other.state == state &&
            other.previousState == previousState;
  }

  @override
  int get hashCode => Object.hash(deviceId, state, previousState);

  @override
  String toString() {
    return 'BluetoothBondStateChange('
        'deviceId: $deviceId, state: $state, previousState: $previousState'
        ')';
  }
}

/// A connection state event for a Bluetooth LE device.
///
/// Connection operations complete from these events in the device API.
class BluetoothConnectionStateChange {
  BluetoothConnectionStateChange({
    required this.deviceId,
    required this.state,
    required this.status,
    this.error,
  });

  /// Platform-specific device identifier.
  final String deviceId;

  /// Reported connection state.
  final BlueConnectionState state;

  /// Whether the operation that produced this event succeeded.
  final BleStatus status;

  /// Structured platform failure associated with this event, when available.
  final QuickBlueException? error;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BluetoothConnectionStateChange &&
            other.deviceId == deviceId &&
            other.state == state &&
            other.status == status &&
            other.error == error;
  }

  @override
  int get hashCode => Object.hash(deviceId, state, status, error);

  @override
  String toString() {
    return 'BluetoothConnectionStateChange('
        'deviceId: $deviceId, state: $state, status: $status, error: $error'
        ')';
  }
}

/// A change to the remote device's GATT service database.
///
/// [invalidatedServiceUuids] is empty when the platform reports only that the
/// database changed. Callers should rediscover the complete GATT database after
/// every event, including when a platform supplies specific invalidated UUIDs.
class BluetoothGattServiceChange {
  BluetoothGattServiceChange({
    required this.deviceId,
    List<String> invalidatedServiceUuids = const <String>[],
  }) : invalidatedServiceUuids = List<String>.unmodifiable(
         invalidatedServiceUuids,
       );

  /// Platform-specific device identifier.
  final String deviceId;

  /// Services explicitly invalidated by the platform, when available.
  final List<String> invalidatedServiceUuids;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BluetoothGattServiceChange &&
            other.deviceId == deviceId &&
            _stringListEquality.equals(
              other.invalidatedServiceUuids,
              invalidatedServiceUuids,
            );
  }

  @override
  int get hashCode =>
      Object.hash(deviceId, _stringListEquality.hash(invalidatedServiceUuids));

  @override
  String toString() {
    return 'BluetoothGattServiceChange('
        'deviceId: $deviceId, '
        'invalidatedServiceUuids: $invalidatedServiceUuids'
        ')';
  }
}

/// A discovered GATT service.
///
/// Lists are immutable. Older platform callbacks may provide only
/// [characteristics], in which case [characteristicDetails] is synthesized with
/// all capability flags false.
class BluetoothService {
  BluetoothService({
    required this.deviceId,
    required this.uuid,
    required List<String> characteristics,
    List<BluetoothCharacteristicInfo>? characteristicDetails,
  }) : characteristics = List<String>.unmodifiable(characteristics),
       characteristicDetails = List<BluetoothCharacteristicInfo>.unmodifiable(
         characteristicDetails ??
             characteristics.map(
               (uuid) => BluetoothCharacteristicInfo(uuid: uuid),
             ),
       );

  /// Platform-specific device identifier.
  final String deviceId;

  /// Service UUID.
  final String uuid;

  /// Characteristic UUIDs discovered under this service.
  final List<String> characteristics;

  /// Characteristic metadata discovered under this service.
  final List<BluetoothCharacteristicInfo> characteristicDetails;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BluetoothService &&
            other.deviceId == deviceId &&
            other.uuid == uuid &&
            _stringListEquality.equals(
              other.characteristics,
              characteristics,
            ) &&
            const ListEquality<BluetoothCharacteristicInfo>().equals(
              other.characteristicDetails,
              characteristicDetails,
            );
  }

  @override
  int get hashCode {
    return Object.hash(
      deviceId,
      uuid,
      _stringListEquality.hash(characteristics),
      const ListEquality<BluetoothCharacteristicInfo>().hash(
        characteristicDetails,
      ),
    );
  }

  @override
  String toString() {
    return 'BluetoothService('
        'deviceId: $deviceId, uuid: $uuid, characteristics: $characteristics'
        ', characteristicDetails: $characteristicDetails'
        ')';
  }
}

/// Metadata for a discovered GATT characteristic.
///
/// Capability flags are best-effort and reflect what the platform discovered.
class BluetoothCharacteristicInfo {
  BluetoothCharacteristicInfo({
    required this.uuid,
    this.canRead = false,
    this.canWriteWithResponse = false,
    this.canWriteWithoutResponse = false,
    this.canNotify = false,
    this.canIndicate = false,
  });

  /// Characteristic UUID.
  final String uuid;

  /// Whether the characteristic can be read.
  final bool canRead;

  /// Whether the characteristic supports writes with response.
  final bool canWriteWithResponse;

  /// Whether the characteristic supports writes without response.
  final bool canWriteWithoutResponse;

  /// Whether the characteristic supports notifications.
  final bool canNotify;

  /// Whether the characteristic supports indications.
  final bool canIndicate;

  /// Whether either write mode is supported.
  bool get canWrite => canWriteWithResponse || canWriteWithoutResponse;

  /// Whether notifications or indications are supported.
  bool get canSubscribe => canNotify || canIndicate;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BluetoothCharacteristicInfo &&
            other.uuid == uuid &&
            other.canRead == canRead &&
            other.canWriteWithResponse == canWriteWithResponse &&
            other.canWriteWithoutResponse == canWriteWithoutResponse &&
            other.canNotify == canNotify &&
            other.canIndicate == canIndicate;
  }

  @override
  int get hashCode {
    return Object.hash(
      uuid,
      canRead,
      canWriteWithResponse,
      canWriteWithoutResponse,
      canNotify,
      canIndicate,
    );
  }

  @override
  String toString() {
    return 'BluetoothCharacteristicInfo('
        'uuid: $uuid, '
        'canRead: $canRead, '
        'canWriteWithResponse: $canWriteWithResponse, '
        'canWriteWithoutResponse: $canWriteWithoutResponse, '
        'canNotify: $canNotify, '
        'canIndicate: $canIndicate'
        ')';
  }
}

/// A value update from a GATT characteristic.
///
/// [serviceId] is empty for legacy value callbacks that did not report the
/// service UUID.
class BluetoothCharacteristicValue {
  BluetoothCharacteristicValue({
    required this.deviceId,
    required this.serviceId,
    required this.characteristicId,
    required Uint8List value,
  }) : _value = _copyBytes(value);

  /// Platform-specific device identifier.
  final String deviceId;

  /// Service UUID.
  final String serviceId;

  /// Characteristic UUID.
  final String characteristicId;

  final Uint8List _value;

  /// Characteristic value bytes.
  Uint8List get value => _copyBytes(_value);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BluetoothCharacteristicValue &&
            other.deviceId == deviceId &&
            other.serviceId == serviceId &&
            other.characteristicId == characteristicId &&
            _deepEquality.equals(other._value, _value);
  }

  @override
  int get hashCode {
    return Object.hash(
      deviceId,
      serviceId,
      characteristicId,
      _deepEquality.hash(_value),
    );
  }

  @override
  String toString() {
    return 'BluetoothCharacteristicValue('
        'deviceId: $deviceId, '
        'serviceId: $serviceId, '
        'characteristicId: $characteristicId, '
        'value: ${_value.toList()}'
        ')';
  }
}

/// Characteristic subscription mode.
class BleInputProperty {
  /// Disable notifications or indications.
  static const disabled = BleInputProperty._('disabled');

  /// Enable notifications.
  static const notification = BleInputProperty._('notification');

  /// Enable indications.
  static const indication = BleInputProperty._('indication');

  /// String value used by platform messages.
  final String value;

  const BleInputProperty._(this.value);

  @override
  String toString() => value;
}

/// Android link speed for a connected device, as `BluetoothGatt` priorities.
enum BleConnectionPriority {
  /// Android's default.
  balanced,

  /// A short interval, for fast transfers.
  high,

  /// A long interval, to save power while idle.
  lowPower,
}

/// Characteristic write mode.
class BleOutputProperty {
  /// Write with response.
  static const withResponse = BleOutputProperty._('withResponse');

  /// Write without response.
  static const withoutResponse = BleOutputProperty._('withoutResponse');

  /// String value used by platform messages.
  final String value;

  const BleOutputProperty._(this.value);

  @override
  String toString() => value;
}

/// A BLE L2CAP socket.
///
/// Write outbound frames to [sink] and listen to [stream] for open, data,
/// error, and close events.
class BleL2capSocket {
  BleL2capSocket({required this.sink, required this.stream});

  /// Sink for outbound L2CAP frames.
  final EventSink<Uint8List> sink;

  /// Stream of inbound L2CAP events.
  final Stream<BleL2CapSocketEvent> stream;
}

/// Base class for L2CAP socket events.
///
/// Switch on the concrete subtype to handle socket state and data.
sealed class BleL2CapSocketEvent {
  BleL2CapSocketEvent({required this.deviceId});

  /// Platform-specific device identifier.
  final String deviceId;
}

/// Event emitted when an L2CAP socket opens.
class BleL2CapSocketEventOpened extends BleL2CapSocketEvent {
  BleL2CapSocketEventOpened({required super.deviceId});

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BleL2CapSocketEventOpened && other.deviceId == deviceId;
  }

  @override
  int get hashCode => Object.hash(BleL2CapSocketEventOpened, deviceId);

  @override
  String toString() => 'BleL2CapSocketEventOpened(deviceId: $deviceId)';
}

/// Event emitted when L2CAP data is received.
class BleL2CapSocketEventData extends BleL2CapSocketEvent {
  BleL2CapSocketEventData({required super.deviceId, required Uint8List data})
    : _data = _copyBytes(data);

  final Uint8List _data;

  /// Received L2CAP frame bytes.
  Uint8List get data => _copyBytes(_data);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BleL2CapSocketEventData &&
            other.deviceId == deviceId &&
            _deepEquality.equals(other._data, _data);
  }

  @override
  int get hashCode =>
      Object.hash(BleL2CapSocketEventData, deviceId, _deepEquality.hash(_data));

  @override
  String toString() {
    return 'BleL2CapSocketEventData('
        'deviceId: $deviceId, data: ${_data.toList()}'
        ')';
  }
}

/// Event emitted when an L2CAP socket closes.
class BleL2CapSocketEventClosed extends BleL2CapSocketEvent {
  BleL2CapSocketEventClosed({required super.deviceId});

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BleL2CapSocketEventClosed && other.deviceId == deviceId;
  }

  @override
  int get hashCode => Object.hash(BleL2CapSocketEventClosed, deviceId);

  @override
  String toString() => 'BleL2CapSocketEventClosed(deviceId: $deviceId)';
}

/// Event emitted when an L2CAP socket reports an error.
class BleL2CapSocketEventError extends BleL2CapSocketEvent {
  BleL2CapSocketEventError({required super.deviceId, this.error});

  /// Platform error message, when available.
  final String? error;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is BleL2CapSocketEventError &&
            other.deviceId == deviceId &&
            other.error == error;
  }

  @override
  int get hashCode => Object.hash(BleL2CapSocketEventError, deviceId, error);

  @override
  String toString() {
    return 'BleL2CapSocketEventError(deviceId: $deviceId, error: $error)';
  }
}

/// Android companion-device association.
///
/// Values are whatever Android reports for the saved association; device id and
/// display name may be absent.
class CompanionAssociation {
  CompanionAssociation({
    required this.id,
    this.deviceId,
    this.displayName,
    this.deviceProfile,
  });

  /// Creates an association from a platform event map.
  CompanionAssociation.fromMap(Map<Object?, Object?> map)
    : id = map['id'] as int,
      deviceId = map['deviceId'] as String?,
      displayName = map['displayName'] as String?,
      deviceProfile = map['deviceProfile'] as String?;

  /// Platform association identifier.
  final int id;

  /// Associated device identifier, when the platform reports one.
  final String? deviceId;

  /// Display name shown by the platform, when available.
  final String? displayName;

  /// Android device profile, when available.
  final String? deviceProfile;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is CompanionAssociation &&
            other.id == id &&
            other.deviceId == deviceId &&
            other.displayName == displayName &&
            other.deviceProfile == deviceProfile;
  }

  @override
  int get hashCode => Object.hash(id, deviceId, displayName, deviceProfile);

  @override
  String toString() {
    return 'CompanionAssociation('
        'id: $id, '
        'deviceId: $deviceId, '
        'displayName: $displayName, '
        'deviceProfile: $deviceProfile'
        ')';
  }
}

/// Legacy Android companion-device association model.
@Deprecated('Use CompanionAssociation instead.')
class CompanionDevice {
  CompanionDevice({
    required this.id,
    required this.name,
    required this.associationId,
  });

  /// Creates a legacy companion device from a platform event map.
  CompanionDevice.fromMap(Map<Object?, Object?> map)
    : id = map['id'] as String,
      name = map['name'] as String,
      associationId = map['associationId'] as int;

  /// Associated device identifier.
  final String id;

  /// Display name shown by the platform.
  final String name;

  /// Platform association identifier.
  final int associationId;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is CompanionDevice &&
            other.id == id &&
            other.name == name &&
            other.associationId == associationId;
  }

  @override
  int get hashCode => Object.hash(id, name, associationId);

  @override
  String toString() =>
      'CompanionDevice(id: $id, name: $name, associationId: $associationId)';
}
