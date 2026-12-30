import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intiface_central/bloc/configuration/intiface_configuration_cubit.dart';
import 'package:intiface_central/bloc/util/error_notifier_cubit.dart';
import 'package:intiface_central/bloc/util/gui_settings_cubit.dart';
import 'package:intiface_central/util/docs_screenshot_keys.dart';
import 'package:intiface_central/util/intiface_util.dart';
import 'package:intiface_central/util/logging.dart';
import 'package:intiface_central/widget/log/widgets/loggy_stream_widget.dart';
import 'package:loggy/loggy.dart';
import 'package:url_launcher/url_launcher.dart';

class LogPage extends StatefulWidget {
  static final DateTime appStartTime = DateTime.now();

  const LogPage({super.key, @visibleForTesting this.launchUri});

  @visibleForTesting
  final Future<bool> Function(Uri)? launchUri;

  @override
  State<LogPage> createState() => _LogPageState();
}

class _LogPageState extends State<LogPage> {
  static const _expansionName = "gui_log_settings";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      BlocProvider.of<ErrorNotifierCubit>(context).clearError();
    });
  }

  Future<void> _copyAllLogs() async {
    final printer = Loggy.currentPrinter;
    if (printer is! IntifaceStreamPrinter) {
      return;
    }
    final records = printer.logRecord.value;
    if (records.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No logs to copy')));
      return;
    }
    final formattedLogs = formatLogRecords(records);
    await Clipboard.setData(ClipboardData(text: formattedLogs));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Logs copied to clipboard')));
  }

  Future<void> _copyLogPath() async {
    final path = IntifacePaths.logPath.path;
    await Clipboard.setData(ClipboardData(text: path));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Log path copied: $path')));
  }

  Future<void> _openLogsFolder() async {
    final logDirPath = IntifacePaths.logPath.path;
    final launch = widget.launchUri ?? launchUrl;
    var launched = false;
    try {
      launched = await launch(Uri.directory(logDirPath));
    } catch (_) {
      launched = false;
    }
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open logs folder: $logDirPath')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    var configCubit = BlocProvider.of<IntifaceConfigurationCubit>(context);
    var guiSettingsCubit = BlocProvider.of<GuiSettingsCubit>(context);
    final List<DropdownMenuEntry<LogLevel>> logLevelEntries =
        <DropdownMenuEntry<LogLevel>>[];
    for (final LogLevel level in LogLevel.values) {
      logLevelEntries.add(
        DropdownMenuEntry<LogLevel>(value: level, label: level.name),
      );
    }
    return Expanded(
      child: Column(
        children: [
          BlocBuilder<GuiSettingsCubit, GuiSettingsState>(
            buildWhen: (previous, current) =>
                current is GuiSettingStateUpdate &&
                current.valueName == _expansionName,
            builder: (context, state) => KeyedSubtree(
              key: DocsScreenshotKeys.logOptions,
              child: ExpansionPanelList(
                elevation: 0,
                children: [
                  ExpansionPanel(
                    headerBuilder: (BuildContext context, bool isExpanded) {
                      return const ListTile(title: Text("Log Options"));
                    },
                    body: ListView(
                      physics: const NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      children: [
                        DropdownMenu(
                          label: const Text("Log Level"),
                          dropdownMenuEntries: logLevelEntries,
                          onSelected: (value) =>
                              configCubit.displayLogLevel = value!.name,
                        ),
                      ],
                    ),
                    isExpanded:
                        guiSettingsCubit.getExpansionValue(_expansionName) ??
                        false,
                  ),
                ],
                expansionCallback: (panelIndex, isExpanded) {
                  guiSettingsCubit.setExpansionValue(
                    _expansionName,
                    isExpanded,
                  );
                },
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 4.0,
              ),
              child: Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                children: [
                  OutlinedButton.icon(
                    onPressed: _copyAllLogs,
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text("Copy All Logs"),
                  ),
                  if (isDesktop())
                    OutlinedButton.icon(
                      onPressed: _openLogsFolder,
                      icon: const Icon(Icons.folder_open, size: 18),
                      label: const Text("Open Logs Folder"),
                    ),
                  OutlinedButton.icon(
                    onPressed: _copyLogPath,
                    icon: const Icon(Icons.link, size: 18),
                    label: const Text("Copy Log Path"),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child:
                BlocBuilder<
                  IntifaceConfigurationCubit,
                  IntifaceConfigurationState
                >(
                  buildWhen: (previous, current) =>
                      current is DisplayLogLevelState,
                  builder: (context, state) {
                    var level = LogLevel.values.firstWhere(
                      (element) => element.name == configCubit.displayLogLevel,
                      orElse: () => LogLevel.info,
                    );
                    return KeyedSubtree(
                      key: DocsScreenshotKeys.logMessages,
                      child: LoggyStreamWidget(logLevel: level),
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }
}
