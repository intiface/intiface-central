import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intiface_central/bloc/configuration/intiface_configuration_cubit.dart';
import 'package:intiface_central/bloc/engine/engine_control_bloc.dart';
import 'package:intiface_central/bloc/util/navigation_cubit.dart';
import 'package:intiface_central/widget/settings_app_widget.dart';
import 'package:intiface_central/widget/settings_reset_widget.dart';
import 'package:intiface_central/widget/settings_section_card.dart';
import 'package:intiface_central/widget/settings_version_widget.dart';
import 'package:intiface_central/util/intiface_util.dart';
import 'package:permission_handler/permission_handler.dart';

class SettingPage extends StatelessWidget {
  const SettingPage({super.key});

  @override
  Widget build(BuildContext context) {
    var cubit = context.watch<IntifaceConfigurationCubit>();
    var engineIsRunning = context.watch<EngineControlBloc>().isRunning;
    List<Widget> sections = [];

    if (!cubit.useSideNavigationBar) {
      sections.add(
        SettingsSectionCard(
          children: [
            ListTile(
              title: Center(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.help_outline),
                  label: const Text("Help / About"),
                  onPressed: () {
                    BlocProvider.of<NavigationCubit>(context).goAbout();
                  },
                ),
              ),
            ),
          ],
        ),
      );
    }

    sections.addAll([
      SettingsVersionWidget(cubit: cubit, engineIsRunning: engineIsRunning),
      SettingsAppWidget(cubit: cubit),
      SettingsSectionCard(
        title: "Experimental Features",
        children: [
          SwitchListTile(
            value: cubit.allowExperimentalRestServer,
            onChanged: (value) => cubit.allowExperimentalRestServer = value,
            title: const Text("REST Server"),
          ),
          if (isDesktop())
            SwitchListTile(
              value: cubit.usePrereleaseVersion,
              onChanged: (value) => cubit.usePrereleaseVersion = value,
              title: const Text("Use Prerelease (Beta) Version"),
            ),
        ],
      ),
      SettingsResetWidget(cubit: cubit, engineIsRunning: engineIsRunning),
    ]);

    if (Platform.isAndroid || Platform.isIOS) {
      sections.add(
        SettingsSectionCard(
          title: "Advanced Mobile Settings",
          children: [
            SwitchListTile(
              value: cubit.useForegroundProcess,
              onChanged: !engineIsRunning
                  ? (value) {
                      cubit.useForegroundProcess = value;
                      showDialog<void>(
                        context: context,
                        barrierDismissible: false,
                        builder: (BuildContext context) {
                          return AlertDialog(
                            title: const Text('App needs restart'),
                            content: const SingleChildScrollView(
                              child: ListBody(
                                children: <Widget>[
                                  Text(
                                    'Changing to/from foregrounding requires an app restart. Please close and reopen the application to use foregrounding.',
                                  ),
                                ],
                              ),
                            ),
                            actions: <Widget>[
                              TextButton(
                                child: const Text('Ok'),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ],
                          );
                        },
                      );
                    }
                  : null,
              title: const Text("Use Foreground Process"),
            ),
            ListTile(
              title: const Text("Request Bluetooth Permissions"),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                bool allGranted;
                bool anyPermanentlyDenied;
                if (Platform.isAndroid) {
                  var statuses = await [
                    Permission.bluetoothConnect,
                    Permission.bluetoothScan,
                  ].request();
                  allGranted = statuses.values.every(
                    (s) => s == PermissionStatus.granted,
                  );
                  anyPermanentlyDenied = statuses.values.any(
                    (s) => s == PermissionStatus.permanentlyDenied,
                  );
                } else {
                  var status = await Permission.bluetooth.request();
                  allGranted = status == PermissionStatus.granted;
                  anyPermanentlyDenied =
                      status == PermissionStatus.permanentlyDenied;
                }
                if (!context.mounted) return;
                if (anyPermanentlyDenied) {
                  await openAppSettings();
                } else if (allGranted) {
                  if (!context.mounted) return;
                  showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Bluetooth permissions granted'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Ok'),
                        ),
                      ],
                    ),
                  );
                }
              },
            ),
          ],
        ),
      );
    }

    return Expanded(
      child: Column(
        children: [
          Expanded(
            child: ListView(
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
