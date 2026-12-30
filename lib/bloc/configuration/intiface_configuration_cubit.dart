import 'dart:io';

import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:intiface_central/src/rust/api/runtime.dart';
import 'package:intiface_central/util/intiface_util.dart';
import 'package:pubspec_parse/pubspec_parse.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart' show rootBundle;

enum AppMode { engine, repeater, restApi }

class IntifaceConfigurationState {}

class IntifaceConfigurationStateNone extends IntifaceConfigurationState {}

class ThemeModeSettingState extends IntifaceConfigurationState {
  final String value;
  ThemeModeSettingState(this.value);
}

class UseSideNavigationBar extends IntifaceConfigurationState {
  final bool value;
  UseSideNavigationBar(this.value);
}

class StartServerOnStartupState extends IntifaceConfigurationState {
  final bool value;
  StartServerOnStartupState(this.value);
}

class ServerNameState extends IntifaceConfigurationState {
  final String value;
  ServerNameState(this.value);
}

class UseBluetoothLEState extends IntifaceConfigurationState {
  final bool value;
  UseBluetoothLEState(this.value);
}

class UseSdlGamepadState extends IntifaceConfigurationState {
  final bool value;
  UseSdlGamepadState(this.value);
}

class UseLovenseConnectServiceState extends IntifaceConfigurationState {
  final bool value;
  UseLovenseConnectServiceState(this.value);
}

class UseDeviceWebsocketServerState extends IntifaceConfigurationState {
  final bool value;
  UseDeviceWebsocketServerState(this.value);
}

class UseSimulatedDevicesState extends IntifaceConfigurationState {
  final bool value;
  UseSimulatedDevicesState(this.value);
}

class UseSerialPortState extends IntifaceConfigurationState {
  final bool value;
  UseSerialPortState(this.value);
}

class UseHIDState extends IntifaceConfigurationState {
  final bool value;
  UseHIDState(this.value);
}

class UseLovenseHIDDongleState extends IntifaceConfigurationState {
  final bool value;
  UseLovenseHIDDongleState(this.value);
}

class UseLovenseSerialDongleState extends IntifaceConfigurationState {
  final bool value;
  UseLovenseSerialDongleState(this.value);
}

class WebsocketServerAllInterfacesState extends IntifaceConfigurationState {
  final bool value;
  WebsocketServerAllInterfacesState(this.value);
}

class WebsocketServerPortState extends IntifaceConfigurationState {
  final int value;
  WebsocketServerPortState(this.value);
}

class UseCompactDisplayState extends IntifaceConfigurationState {
  final bool value;
  UseCompactDisplayState(this.value);
}

class CurrentNewsEtagState extends IntifaceConfigurationState {
  final String value;
  CurrentNewsEtagState(this.value);
}

class CurrentDeviceConfigEtagState extends IntifaceConfigurationState {
  final String value;
  CurrentDeviceConfigEtagState(this.value);
}

class CurrentDeviceConfigVersionState extends IntifaceConfigurationState {
  final String value;
  CurrentDeviceConfigVersionState(this.value);
}

class LatestAppVersionState extends IntifaceConfigurationState {
  final String version;
  LatestAppVersionState(this.version);
}

class CheckForUpdateOnStartState extends IntifaceConfigurationState {
  final bool value;
  CheckForUpdateOnStartState(this.value);
}

class UseProcessEngineState extends IntifaceConfigurationState {
  final bool value;
  UseProcessEngineState(this.value);
}

class UseForegroundProcessState extends IntifaceConfigurationState {
  final bool value;
  UseForegroundProcessState(this.value);
}

class BroadcastServerMdnsState extends IntifaceConfigurationState {
  final bool value;
  BroadcastServerMdnsState(this.value);
}

class MdnsSuffixState extends IntifaceConfigurationState {
  final String? value;
  MdnsSuffixState(this.value);
}

class DisplayLogLevelState extends IntifaceConfigurationState {
  final String? value;
  DisplayLogLevelState(this.value);
}

class CrashReportingState extends IntifaceConfigurationState {
  final bool value;
  CrashReportingState(this.value);
}

class RepeaterLocalPortState extends IntifaceConfigurationState {
  final int value;
  RepeaterLocalPortState(this.value);
}

class RepeaterRemoteAddressState extends IntifaceConfigurationState {
  final String value;
  RepeaterRemoteAddressState(this.value);
}

class RestLocalPortState extends IntifaceConfigurationState {
  final int value;
  RestLocalPortState(this.value);
}

class AppModeState extends IntifaceConfigurationState {
  final AppMode value;
  AppModeState(this.value);
}

class RestoreWindowLocation extends IntifaceConfigurationState {
  final bool value;
  RestoreWindowLocation(this.value);
}

class UseDiscordRichPresence extends IntifaceConfigurationState {
  final bool value;
  UseDiscordRichPresence(this.value);
}

class UsePrereleaseVersion extends IntifaceConfigurationState {
  final bool value;
  UsePrereleaseVersion(this.value);
}

class TrayIconModeState extends IntifaceConfigurationState {
  final String value;
  TrayIconModeState(this.value);
}

class StartMinimizedState extends IntifaceConfigurationState {
  final bool value;
  StartMinimizedState(this.value);
}

class ConfigurationResetState extends IntifaceConfigurationState {}

class AllowExperimentalRestServer extends IntifaceConfigurationState {
  final bool value;
  AllowExperimentalRestServer(this.value);
}

class IntifaceConfigurationCubit extends Cubit<IntifaceConfigurationState> {
  final SharedPreferences _prefs;

  IntifaceConfigurationCubit._create(this._prefs)
    : super(IntifaceConfigurationStateNone());

  static Future<IntifaceConfigurationCubit> create() async {
    final prefs = await SharedPreferences.getInstance();
    var cubit = IntifaceConfigurationCubit._create(prefs);
    await cubit._init();
    return cubit;
  }

  Future<void> _init() async {
    // Our initializer runs through all of our known configuration values, either setting them to what they already are,
    // or providing them with default values.

    // Window settings for desktop. Will be ignored on mobile. Default to expanded.
    useCompactDisplay = _prefs.getBool("useCompactDisplay") ?? false;

    // Crash reporting setting is now CrashReporting2, because it was originally slammed to true but never actually
    // used anywhere. With the addition of Sentry, it's now defaulted to off so we're not sending data without the
    // user's approval.
    crashReporting = _prefs.getBool("crashReporting2") ?? false;

    // Check all of our values to make sure they exist. If not, set defaults, based on platform if needed.
    serverName = _prefs.getString("serverName") ?? "Intiface Server";
    serverMaxPingTime = _prefs.getInt("maxPingTime") ?? 0;
    // This should automatically be true on phones, otherwise people are going to be VERY confused.
    websocketServerAllInterfaces =
        _prefs.getBool("websocketServerAllInterfaces") ?? isMobile();
    websocketServerPort = _prefs.getInt("websocketServerPort") ?? 12345;
    checkForUpdateOnStart = _prefs.getBool("checkForUpdateOnStart") ?? true;
    startServerOnStartup = _prefs.getBool("startServerOnStartup") ?? false;
    hasRunFirstUse = _prefs.getBool("hasRunFirstUse") ?? false;
    showExtendedUI = _prefs.getBool("showExtendedUI") ?? false;
    unreadNews = _prefs.getBool("unreadNews") ?? false;
    useSideNavigationBar =
        _prefs.getBool("useSideNavigationBar") ?? isDesktop();
    // Migrate old boolean useLightTheme to new tri-state themeMode.
    if (_prefs.getString("themeMode") == null &&
        _prefs.getBool("useLightTheme") != null) {
      themeModeSetting = _prefs.getBool("useLightTheme")! ? "light" : "dark";
    } else {
      themeModeSetting = _prefs.getString("themeMode") ?? "system";
    }
    restoreWindowLocation = _prefs.getBool("restoreWindowLocation") ?? true;
    windowMaximized = _prefs.getBool("windowMaximized") ?? false;
    startMinimized = _prefs.getBool("startMinimized") ?? false;
    useDiscordRichPresence = _prefs.getBool("useDiscordRichPresence") ?? false;
    trayIconMode = _prefs.getString("trayIconMode") ?? "both";

    // True on all platforms
    useBluetoothLE = _prefs.getBool("useBluetoothLE") ?? true;

    useSdlGamepad = _prefs.getBool("useSdlGamepad") ?? isDesktop();

    // Most device providers default off, requiring the user to turn them on.
    useLovenseConnectService =
        _prefs.getBool("useLovenseConnectService") ?? false;
    useDeviceWebsocketServer =
        _prefs.getBool("useDeviceWebsocketServer") ?? false;
    useSimulatedDevices = _prefs.getBool("useSimulatedDevices") ?? true;
    useSerialPort = _prefs.getBool("useSerialPort") ?? false;
    useLovenseHIDDongle = _prefs.getBool("useLovenseHIDDongle") ?? false;
    useLovenseSerialDongle = _prefs.getBool("useLovenseSerialDongle") ?? false;
    hasAcknowledgedLovenseConnectDeprecation =
        _prefs.getBool("hasAcknowledgedLovenseConnectDeprecation") ?? false;
    hasAcknowledgedLovenseDongleDeprecation =
        _prefs.getBool("hasAcknowledgedLovenseDongleDeprecation") ?? false;

    // Update settings
    currentNewsEtag = _prefs.getString("currentNewsEtag") ?? "";
    currentDeviceConfigEtag = _prefs.getString("currentDeviceConfigEtag") ?? "";
    currentDeviceConfigVersion =
        _prefs.getString("currentDeviceConfigVersion") ?? "0.0";

    var spec = Pubspec.parse(await rootBundle.loadString('pubspec.yaml'));

    currentAppVersion = spec.version!.toString();
    latestAppVersion =
        _prefs.getString("latestAppVersion") ?? currentAppVersion;
    usePrereleaseVersion = _prefs.getBool("usePrereleaseVersion") ?? false;

    useProcessEngine = kDebugMode
        ? (_prefs.getBool("useProcessEngine") ?? false)
        : false;
    // Default to true on mobile.
    useForegroundProcess = (Platform.isAndroid || Platform.isIOS)
        ? (_prefs.getBool("useForegroundProcess3") ?? true)
        : false;

    broadcastServerMdns = _prefs.getBool("broadcastServerMdns") ?? false;
    mdnsSuffix = _prefs.getString("mdnsSuffix") ?? "";
    displayLogLevel = _prefs.getString("displayLogLevel") ?? "info";
    repeaterLocalPort = _prefs.getInt("repeaterLocalPort") ?? 12345;
    repeaterRemoteAddress =
        _prefs.getString("repeaterRemoteAddress") ?? "192.168.1.1:12345";

    restLocalPort = _prefs.getInt("restLocalPort") ?? 3000;
    allowExperimentalRestServer =
        _prefs.getBool("allowExperimentalRestServer") ?? false;
    // Default for appMode built into getter, since it also requires a type conversion.
  }

  Future<bool> reset() async {
    var result = await _prefs.clear();
    emit(ConfigurationResetState());
    await _init();
    return result;
  }

  String get currentNewsEtag => _prefs.getString("currentNewsEtag")!;
  set currentNewsEtag(String value) {
    _prefs.setString("currentNewsEtag", value);
    emit(CurrentNewsEtagState(value));
  }

  String get currentDeviceConfigEtag =>
      _prefs.getString("currentDeviceConfigEtag")!;
  set currentDeviceConfigEtag(String value) {
    _prefs.setString("currentDeviceConfigEtag", value);
    emit(CurrentDeviceConfigEtagState(value));
  }

  // Slam to false until we figure out how to window resizing.
  bool get useCompactDisplay => false; //_prefs.getBool("useCompactDisplay")!;
  set useCompactDisplay(bool value) {
    _prefs.setBool("useCompactDisplay", value);
    emit(UseCompactDisplayState(value));
  }

  bool get useSideNavigationBar => _prefs.getBool("useSideNavigationBar")!;
  set useSideNavigationBar(bool value) {
    _prefs.setBool("useSideNavigationBar", value);
    emit(UseSideNavigationBar(value));
  }

  bool get usePrereleaseVersion => _prefs.getBool("usePrereleaseVersion")!;
  set usePrereleaseVersion(bool value) {
    _prefs.setBool("usePrereleaseVersion", value);
    emit(UsePrereleaseVersion(value));
  }

  String get themeModeSetting => _prefs.getString("themeMode") ?? "system";
  set themeModeSetting(String value) {
    _prefs.setString("themeMode", value);
    emit(ThemeModeSettingState(value));
  }

  bool get restoreWindowLocation => _prefs.getBool("restoreWindowLocation")!;
  set restoreWindowLocation(bool value) {
    _prefs.setBool("restoreWindowLocation", value);
    emit(RestoreWindowLocation(value));
  }

  bool get windowMaximized => _prefs.getBool("windowMaximized") ?? false;
  set windowMaximized(bool value) {
    _prefs.setBool("windowMaximized", value);
  }

  bool get startMinimized => _prefs.getBool("startMinimized") ?? false;
  set startMinimized(bool value) {
    _prefs.setBool("startMinimized", value);
    emit(StartMinimizedState(value));
  }

  String get trayIconMode {
    if (supportsTray()) return _prefs.getString("trayIconMode")!;
    return "none";
  }

  set trayIconMode(String value) {
    _prefs.setString("trayIconMode", value);
    emit(TrayIconModeState(value));
  }

  bool get useDiscordRichPresence {
    if (isDesktop()) return _prefs.getBool("useDiscordRichPresence")!;
    return false;
  }

  set useDiscordRichPresence(bool value) {
    _prefs.setBool("useDiscordRichPresence", value);
    emit(UseDiscordRichPresence(value));
  }

  String get serverName => _prefs.getString("serverName")!;
  set serverName(String value) {
    _prefs.setString("serverName", value);
    emit(ServerNameState(value));
  }

  int get serverMaxPingTime => _prefs.getInt("maxPingTime")!;
  set serverMaxPingTime(int value) {
    _prefs.setInt("maxPingTime", value);
  }

  bool get websocketServerAllInterfaces =>
      _prefs.getBool("websocketServerAllInterfaces")!;
  set websocketServerAllInterfaces(bool value) {
    _prefs.setBool("websocketServerAllInterfaces", value);
    emit(WebsocketServerAllInterfacesState(value));
  }

  int get websocketServerPort => _prefs.getInt("websocketServerPort")!;
  set websocketServerPort(int value) {
    _prefs.setInt("websocketServerPort", value);
    emit(WebsocketServerPortState(value));
  }

  bool get checkForUpdateOnStart => _prefs.getBool("checkForUpdateOnStart")!;
  set checkForUpdateOnStart(bool value) {
    _prefs.setBool("checkForUpdateOnStart", value);
    emit(CheckForUpdateOnStartState(value));
  }

  bool get startServerOnStartup => _prefs.getBool("startServerOnStartup")!;
  set startServerOnStartup(bool value) {
    _prefs.setBool("startServerOnStartup", value);
    emit(StartServerOnStartupState(value));
  }

  bool get useBluetoothLE => _prefs.getBool("useBluetoothLE")!;
  set useBluetoothLE(bool value) {
    _prefs.setBool("useBluetoothLE", value);
    emit(UseBluetoothLEState(value));
  }

  bool get useSerialPort => _prefs.getBool("useSerialPort")!;
  set useSerialPort(bool value) {
    _prefs.setBool("useSerialPort", value);
    emit(UseSerialPortState(value));
  }

  bool get useLovenseHIDDongle => _prefs.getBool("useLovenseHIDDongle")!;
  set useLovenseHIDDongle(bool value) {
    _prefs.setBool("useLovenseHIDDongle", value);
    emit(UseLovenseHIDDongleState(value));
  }

  bool get useLovenseSerialDongle => _prefs.getBool("useLovenseSerialDongle")!;
  set useLovenseSerialDongle(bool value) {
    _prefs.setBool("useLovenseSerialDongle", value);
    emit(UseLovenseSerialDongleState(value));
  }

  bool get useLovenseConnectService =>
      _prefs.getBool("useLovenseConnectService")!;
  set useLovenseConnectService(bool value) {
    _prefs.setBool("useLovenseConnectService", value);
    emit(UseLovenseConnectServiceState(value));
  }

  bool get useSdlGamepad => _prefs.getBool("useSdlGamepad")!;

  set useSdlGamepad(bool value) {
    _prefs.setBool("useSdlGamepad", value);
    emit(UseSdlGamepadState(value));
  }

  bool get useDeviceWebsocketServer =>
      _prefs.getBool("useDeviceWebsocketServer")!;
  set useDeviceWebsocketServer(bool value) {
    _prefs.setBool("useDeviceWebsocketServer", value);
    emit(UseDeviceWebsocketServerState(value));
  }

  bool get useSimulatedDevices => _prefs.getBool("useSimulatedDevices")!;
  set useSimulatedDevices(bool value) {
    _prefs.setBool("useSimulatedDevices", value);
    emit(UseSimulatedDevicesState(value));
  }

  void Function(bool)? onCrashReportingChanged;

  bool get crashReporting => _prefs.getBool("crashReporting2")!;
  set crashReporting(bool value) {
    _prefs.setBool("crashReporting2", value);
    onCrashReportingChanged?.call(value);
    emit(CrashReportingState(value));
  }

  bool get hasRunFirstUse => _prefs.getBool("hasRunFirstUse")!;
  set hasRunFirstUse(bool value) {
    _prefs.setBool("hasRunFirstUse", value);
  }

  bool get hasAcknowledgedLovenseConnectDeprecation =>
      _prefs.getBool("hasAcknowledgedLovenseConnectDeprecation")!;
  set hasAcknowledgedLovenseConnectDeprecation(bool value) {
    _prefs.setBool("hasAcknowledgedLovenseConnectDeprecation", value);
  }

  bool get hasAcknowledgedLovenseDongleDeprecation =>
      _prefs.getBool("hasAcknowledgedLovenseDongleDeprecation")!;
  set hasAcknowledgedLovenseDongleDeprecation(bool value) {
    _prefs.setBool("hasAcknowledgedLovenseDongleDeprecation", value);
  }

  bool get showExtendedUI => _prefs.getBool("showExtendedUI")!;
  set showExtendedUI(bool value) {
    _prefs.setBool("showExtendedUI", value);
  }

  bool get unreadNews => _prefs.getBool("unreadNews")!;
  set unreadNews(bool value) {
    _prefs.setBool("unreadNews", value);
  }

  String get currentAppVersion => _prefs.getString("currentAppVersion")!;
  set currentAppVersion(String value) {
    _prefs.setString("currentAppVersion", value);
  }

  String get latestAppVersion => _prefs.getString("latestAppVersion")!;
  set latestAppVersion(String value) {
    _prefs.setString("latestAppVersion", value);
    emit(LatestAppVersionState(value));
  }

  String get currentDeviceConfigVersion =>
      _prefs.getString("currentDeviceConfigVersion")!;
  set currentDeviceConfigVersion(String value) {
    _prefs.setString("currentDeviceConfigVersion", value);
    emit(CurrentDeviceConfigVersionState(value));
  }

  bool get useProcessEngine => _prefs.getBool("useProcessEngine")!;
  set useProcessEngine(bool value) {
    _prefs.setBool("useProcessEngine", value);
    emit(UseProcessEngineState(value));
  }

  bool get useForegroundProcess => _prefs.getBool("useForegroundProcess3")!;
  set useForegroundProcess(bool value) {
    _prefs.setBool("useForegroundProcess3", value);
    emit(UseForegroundProcessState(value));
  }

  bool get broadcastServerMdns => _prefs.getBool("broadcastServerMdns")!;
  set broadcastServerMdns(bool value) {
    _prefs.setBool("broadcastServerMdns", value);
    emit(BroadcastServerMdnsState(value));
  }

  String get mdnsSuffix => _prefs.getString("mdnsSuffix")!;
  set mdnsSuffix(String value) {
    _prefs.setString("mdnsSuffix", value);
    emit(MdnsSuffixState(value));
  }

  String get displayLogLevel => _prefs.getString("displayLogLevel")!;
  set displayLogLevel(String value) {
    _prefs.setString("displayLogLevel", value);
    emit(DisplayLogLevelState(value));
  }

  int get repeaterLocalPort => _prefs.getInt("repeaterLocalPort")!;
  set repeaterLocalPort(int value) {
    _prefs.setInt("repeaterLocalPort", value);
    emit(RepeaterLocalPortState(value));
  }

  int get restLocalPort => _prefs.getInt("restLocalPort")!;
  set restLocalPort(int value) {
    _prefs.setInt("restLocalPort", value);
    emit(RestLocalPortState(value));
  }

  String get repeaterRemoteAddress =>
      _prefs.getString("repeaterRemoteAddress")!;
  set repeaterRemoteAddress(String value) {
    _prefs.setString("repeaterRemoteAddress", value);
    emit(RepeaterRemoteAddressState(value));
  }

  AppMode get appMode {
    var mode = _prefs.getString("appMode");
    return AppMode.values.firstWhere(
      (element) => mode == element.name,
      orElse: () => AppMode.engine,
    );
  }

  set appMode(AppMode value) {
    _prefs.setString("appMode", value.name);
    emit(AppModeState(value));
  }

  bool get canUseCrashReporting =>
      const String.fromEnvironment("SENTRY_DSN").isNotEmpty;

  bool get allowExperimentalRestServer =>
      _prefs.getBool("allowExperimentalRestServer")!;
  set allowExperimentalRestServer(bool value) {
    _prefs.setBool("allowExperimentalRestServer", value);
    emit(AllowExperimentalRestServer(value));
  }

  Future<EngineOptionsExternal> getEngineOptions() async {
    String? deviceConfigFile;
    if (await IntifacePaths.deviceConfigFile.exists()) {
      deviceConfigFile = await File(
        IntifacePaths.deviceConfigFile.path,
      ).readAsString();
    }

    String? userDeviceConfigFile;
    if (await IntifacePaths.userDeviceConfigFile.exists()) {
      userDeviceConfigFile = await File(
        IntifacePaths.userDeviceConfigFile.path,
      ).readAsString();
    }

    return EngineOptionsExternal(
      serverName: serverName,
      deviceConfigJson: deviceConfigFile,
      userDeviceConfigJson: userDeviceConfigFile,
      userDeviceConfigPath: IntifacePaths.userDeviceConfigFile.path,
      websocketListenAddress:
          "${websocketServerAllInterfaces ? "0.0.0.0" : "127.0.0.1"}:$websocketServerPort",
      frontendInProcessChannel: isMobile(),
      maxPingTime: serverMaxPingTime,
      handshakeTimeoutMs: 0,
      useBluetoothLe: useBluetoothLE,
      useSerialPort: isDesktop() ? useSerialPort : false,
      useLovenseDongleSerial: isDesktop() ? useLovenseSerialDongle : false,
      useLovenseDongleHid: isDesktop() ? useLovenseHIDDongle : false,
      useSdlGamepad: isDesktop() ? useSdlGamepad : false,
      useLovenseConnect: isDesktop() ? useLovenseConnectService : false,
      useDeviceWebsocketServer: useDeviceWebsocketServer,
      useSimulatedDevices: useSimulatedDevices,
      crashMainThread: false,
      crashTaskThread: false,
      broadcastServerMdns: broadcastServerMdns,
      mdnsSuffix: mdnsSuffix,
      // If we're getting options from config, the repeater won't have anything to do with it.
      repeaterMode: appMode == AppMode.repeater,
      repeaterLocalPort: repeaterLocalPort,
      repeaterRemoteAddress: repeaterRemoteAddress,
      restApiPort: appMode == AppMode.restApi ? restLocalPort : null,
      emitOutputObservations: true,
    );
  }
}
