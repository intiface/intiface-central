import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intiface_central/bloc/configuration/intiface_configuration_cubit.dart';
import 'package:intiface_central/bloc/util/navigation_cubit.dart';
import 'package:intiface_central/util/intiface_util.dart';
import 'package:intiface_central/widget/settings_section_card.dart';

class SettingsAppWidget extends StatelessWidget {
  final IntifaceConfigurationCubit cubit;

  const SettingsAppWidget({super.key, required this.cubit});

  Widget _navigationTrailing(BuildContext context, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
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
        const Icon(Icons.chevron_right),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const themeModeLabels = {
      "system": "System",
      "light": "Light",
      "dark": "Dark",
    };
    const trayIconModeLabels = {
      "none": "No Tray Icon",
      "both": "Tray + Taskbar",
      "tray_only": "Tray Only",
    };
    var appSettingsTiles = <Widget>[
      ListTile(
        title: const Text("Theme"),
        trailing: _navigationTrailing(
          context,
          themeModeLabels[cubit.themeModeSetting] ?? "System",
        ),
        onTap: () {
          showDialog<String>(
            context: context,
            builder: (context) => SimpleDialog(
              title: const Text("Theme"),
              children: [
                RadioGroup<String>(
                  groupValue: cubit.themeModeSetting,
                  onChanged: (value) {
                    if (value != null) {
                      cubit.themeModeSetting = value;
                    }
                    Navigator.pop(context);
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: themeModeLabels.entries
                        .map(
                          (e) => RadioListTile<String>(
                            title: Text(e.value),
                            value: e.key,
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          );
        },
      ),
      SwitchListTile(
        value: cubit.useSideNavigationBar,
        onChanged: (value) => cubit.useSideNavigationBar = value,
        title: const Text("Side Navigation Bar"),
      ),
      if (isDesktop()) ...[
        SwitchListTile(
          value: cubit.restoreWindowLocation,
          onChanged: (value) => cubit.restoreWindowLocation = value,
          title: const Text("Restore Window Location on Start"),
        ),
        SwitchListTile(
          value: cubit.startMinimized,
          onChanged: (value) => cubit.startMinimized = value,
          title: const Text("Start Minimized"),
        ),
        SwitchListTile(
          value: cubit.useDiscordRichPresence,
          onChanged: (value) => cubit.useDiscordRichPresence = value,
          title: const Text("Enable Discord Rich Presence"),
        ),
      ],
      if (supportsTray())
        ListTile(
          title: const Text("System Tray Icon"),
          trailing: _navigationTrailing(
            context,
            trayIconModeLabels[cubit.trayIconMode] ?? "Tray + Taskbar",
          ),
          onTap: () {
            showDialog<String>(
              context: context,
              builder: (context) => SimpleDialog(
                title: const Text("System Tray Icon"),
                children: [
                  RadioGroup<String>(
                    groupValue: cubit.trayIconMode,
                    onChanged: (value) {
                      if (value != null) {
                        cubit.trayIconMode = value;
                      }
                      Navigator.pop(context);
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: trayIconModeLabels.entries
                          .map(
                            (e) => RadioListTile<String>(
                              title: Text(e.value),
                              value: e.key,
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      SwitchListTile(
        value: cubit.checkForUpdateOnStart,
        onChanged: (value) => cubit.checkForUpdateOnStart = value,
        title: const Text("Check For Updates when Intiface Central Launches"),
      ),
      SwitchListTile(
        value: cubit.crashReporting,
        onChanged: cubit.canUseCrashReporting
            ? (value) => cubit.crashReporting = value
            : null,
        title: const Text("Crash Reporting"),
      ),
      ListTile(
        title: const Text("Send Logs to Developers"),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => BlocProvider.of<NavigationCubit>(context).goSendLogs(),
      ),
    ];

    return SettingsSectionCard(
      title: "App Settings",
      children: appSettingsTiles,
    );
  }
}
