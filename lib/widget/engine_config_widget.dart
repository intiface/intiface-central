import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intiface_central/bloc/configuration/intiface_configuration_cubit.dart';
import 'package:intiface_central/bloc/engine/engine_control_bloc.dart';
import 'package:intiface_central/bloc/util/gui_settings_cubit.dart';
import 'package:intiface_central/util/docs_screenshot_keys.dart';
import 'package:intiface_central/util/intiface_util.dart';
import 'package:intiface_central/widget/settings_section_card.dart';

class EngineConfigWidget extends StatefulWidget {
  const EngineConfigWidget({super.key});

  @override
  State<EngineConfigWidget> createState() => _EngineConfigWidgetState();
}

class _EngineConfigWidgetState extends State<EngineConfigWidget> {
  late TextEditingController _serverNameController;
  late TextEditingController _websocketPortController;

  Widget _navigationTrailing(BuildContext context, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (value.isNotEmpty) ...[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
        const Icon(Icons.chevron_right),
      ],
    );
  }

  Future<void> _showDeprecationDialog(
    BuildContext context,
    String title,
    String message,
    String docUrl,
  ) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            const SizedBox(height: 12),
            InkWell(
              onTap: () => launchUrlString(docUrl),
              child: const Text(
                "Learn more",
                style: TextStyle(
                  color: Colors.blue,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _serverNameController = TextEditingController();
    _websocketPortController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    var cubit = BlocProvider.of<IntifaceConfigurationCubit>(context);
    _serverNameController.text = cubit.serverName;
    _websocketPortController.text = cubit.websocketServerPort.toString();
  }

  @override
  void dispose() {
    _serverNameController.dispose();
    _websocketPortController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.select<EngineControlBloc, EngineControlState?>(
      (bloc) =>
          bloc.state is EngineStartedState || bloc.state is EngineStoppedState
          ? bloc.state
          : null,
    );
    var cubit = context.watch<IntifaceConfigurationCubit>();
    var guiSettingsCubit = context.watch<GuiSettingsCubit>();

    var engineIsRunning = BlocProvider.of<EngineControlBloc>(context).isRunning;
    List<Widget> sections = [
      SettingsSectionCard(
        title: "Server Settings",
        children: [
          // Turn this off until we know the server is mostly stable, or have a way to handle crash on startup
          // gracefully.
          SwitchListTile(
            value: cubit.startServerOnStartup,
            onChanged: !engineIsRunning
                ? (value) => cubit.startServerOnStartup = value
                : null,
            title: const Text("Start Server when Intiface Central Launches"),
          ),
          ListTile(
            enabled: !engineIsRunning,
            title: const Text("Server Name"),
            trailing: _navigationTrailing(context, cubit.serverName),
            onTap: !engineIsRunning
                ? () {
                    _serverNameController.text = cubit.serverName;
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Server Name'),
                        content: TextField(
                          controller: _serverNameController,
                          onSubmitted: (value) {
                            cubit.serverName = value;
                            Navigator.pop(context);
                          },
                          decoration: const InputDecoration(
                            hintText: "Server Name Entry",
                          ),
                        ),
                        actions: <Widget>[
                          TextButton(
                            onPressed: () => Navigator.pop(context, 'Cancel'),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () {
                              cubit.serverName = _serverNameController.text;
                              Navigator.pop(context);
                            },
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                    );
                  }
                : null,
          ),
          ListTile(
            enabled: !engineIsRunning,
            title: const Text("Server Port"),
            trailing: _navigationTrailing(
              context,
              cubit.websocketServerPort.toString(),
            ),
            onTap: !engineIsRunning
                ? () {
                    _websocketPortController.text = cubit.websocketServerPort
                        .toString();
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Server Port'),
                        content: TextField(
                          keyboardType: TextInputType.number,
                          controller: _websocketPortController,
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          onSubmitted: (value) {
                            var newPort = int.tryParse(value);
                            if (newPort != null &&
                                newPort > 1024 &&
                                newPort < 65536) {
                              cubit.websocketServerPort = newPort;
                            }
                            Navigator.pop(context);
                          },
                          decoration: const InputDecoration(
                            hintText: "Server Port Entry",
                          ),
                        ),
                        actions: <Widget>[
                          TextButton(
                            onPressed: () => Navigator.pop(context, 'Cancel'),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () {
                              var newPort = int.tryParse(
                                _websocketPortController.text,
                              );
                              if (newPort != null &&
                                  newPort > 1024 &&
                                  newPort < 65536) {
                                cubit.websocketServerPort = newPort;
                              }
                              Navigator.pop(context);
                            },
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                    );
                  }
                : null,
          ),
          SwitchListTile(
            value: cubit.websocketServerAllInterfaces,
            onChanged: !engineIsRunning
                ? (value) => cubit.websocketServerAllInterfaces = value
                : null,
            title: const Text("Listen on all network interfaces"),
          ),
        ],
      ),
    ];

    List<Widget> deviceSettings = [
      SwitchListTile(
        value: cubit.useBluetoothLE,
        onChanged: !engineIsRunning
            ? (value) => cubit.useBluetoothLE = value
            : null,
        title: const Text("Bluetooth LE"),
      ),
    ];
    if (isDesktop()) {
      deviceSettings.addAll([
        SwitchListTile(
          value: cubit.useSdlGamepad,
          onChanged: !engineIsRunning
              ? (value) => cubit.useSdlGamepad = value
              : null,
          title: const Text("Gamepads (SDL)"),
        ),
        SwitchListTile(
          value: cubit.useLovenseConnectService,
          onChanged: !engineIsRunning
              ? (value) {
                  cubit.useLovenseConnectService = value;
                  if (value) {
                    _showDeprecationDialog(
                      context,
                      "Lovense Connect Service Deprecated",
                      "The Lovense Connect Service is deprecated and will be removed in the next version of Intiface Central.",
                      "https://intiface.com/docs/intiface-central/brands/lovense/",
                    );
                  }
                }
              : null,
          title: const Text("Lovense Connect Service (DEPRECATED)"),
        ),
      ]);
      // The Lovense HID dongle manager is unavailable on macOS; the engine
      // gates it out because SDL's bundled hidapi collides with the hidapi
      // crate there.
      if (!Platform.isMacOS) {
        deviceSettings.add(
          SwitchListTile(
            value: cubit.useLovenseHIDDongle,
            onChanged: !engineIsRunning
                ? (value) {
                    cubit.useLovenseHIDDongle = value;
                    if (value) {
                      _showDeprecationDialog(
                        context,
                        "Lovense USB Dongle Deprecated",
                        "The Lovense USB Dongle device managers are deprecated and will be removed in the next version of Intiface Central.",
                        "https://intiface.com/docs/intiface-central/brands/lovense/",
                      );
                    }
                  }
                : null,
            title: const Text(
              "Lovense USB Dongle (HID/White Circuit Board) (DEPRECATED)",
            ),
          ),
        );
      }
    }

    deviceSettings.add(
      const ListTile(
        title: Text(
          "Other Device Managers are in Advanced Settings Below",
          textAlign: TextAlign.center,
        ),
      ),
    );

    sections.add(
      SettingsSectionCard(title: "Device Managers", children: deviceSettings),
    );

    var expansionName = "advanced-settings";
    var showAdvanced =
        guiSettingsCubit.getExpansionValue(expansionName) ?? false;
    var advancedSettingsTiles = <Widget>[
      SwitchListTile(
        value: showAdvanced,
        onChanged: (value) =>
            guiSettingsCubit.setExpansionValue(expansionName, value),
        title: const Text("Show Advanced/Experimental Settings"),
      ),
    ];

    if (showAdvanced) {
      advancedSettingsTiles.add(
        SwitchListTile(
          value: cubit.broadcastServerMdns,
          onChanged: !engineIsRunning
              ? (value) => cubit.broadcastServerMdns = value
              : null,
          title: const Text("Broadcast Server Info via mDNS"),
        ),
      );
      advancedSettingsTiles.add(
        ListTile(
          enabled: !engineIsRunning,
          title: const Text("mDNS Identifier Suffix (Optional)"),
          trailing: _navigationTrailing(context, cubit.mdnsSuffix),
          onTap: !engineIsRunning
              ? () {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('mDNS Suffix'),
                      content: TextField(
                        controller: TextEditingController(
                          text: cubit.mdnsSuffix,
                        ),
                        onSubmitted: (value) {
                          cubit.mdnsSuffix = value;
                          Navigator.pop(context);
                        },
                        decoration: const InputDecoration(
                          hintText: "mDNS Suffix Entry",
                        ),
                      ),
                    ),
                  );
                }
              : null,
        ),
      );
    }

    sections.add(
      SettingsSectionCard(
        title: "Advanced/Experimental Settings",
        children: advancedSettingsTiles,
      ),
    );

    var advancedManagers = <Widget>[
      SwitchListTile(
        value: cubit.useDeviceWebsocketServer,
        onChanged: !engineIsRunning
            ? (value) => cubit.useDeviceWebsocketServer = value
            : null,
        title: const Text("Device Websocket Server"),
      ),
      SwitchListTile(
        value: cubit.useSimulatedDevices,
        onChanged: !engineIsRunning
            ? (value) => cubit.useSimulatedDevices = value
            : null,
        title: const Text("Simulated Devices"),
      ),
    ];

    if (!isMobile()) {
      advancedManagers.addAll([
        SwitchListTile(
          value: cubit.useLovenseSerialDongle,
          onChanged: !engineIsRunning
              ? (value) {
                  cubit.useLovenseSerialDongle = value;
                  if (value) {
                    _showDeprecationDialog(
                      context,
                      "Lovense USB Dongle Deprecated",
                      "The Lovense USB Dongle device managers are deprecated and will be removed in the next version of Intiface Central.",
                      "https://docs.intiface.com/deprecation/lovense-dongle",
                    );
                  }
                }
              : null,
          title: const Text(
            "Lovense USB Dongle (Serial/Black Circuit Board) (DEPRECATED)",
          ),
        ),
        SwitchListTile(
          value: cubit.useSerialPort,
          onChanged: !engineIsRunning
              ? (value) => cubit.useSerialPort = value
              : null,
          title: const Text("Serial Port"),
        ),
      ]);
    }

    if (showAdvanced) {
      sections.add(
        SettingsSectionCard(
          title: "Advanced Device Managers",
          children: advancedManagers,
        ),
      );
    }

    return Expanded(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              key: DocsScreenshotKeys.appModeSettingsBody,
              padding: const EdgeInsets.all(16),
              children: sections,
            ),
          ),
          if (engineIsRunning)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                "Some settings may be unavailable while server is running.",
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
