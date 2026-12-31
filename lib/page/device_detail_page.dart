import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intiface_central/widget/feature_range_slider.dart';
import 'package:intiface_central/widget/responsive_navigation_trailing.dart';
import 'package:intiface_central/widget/settings_section_card.dart';
import 'package:intiface_central/bloc/device/device_cubit.dart';
import 'package:intiface_central/bloc/device/device_input_cubit.dart';
import 'package:intiface_central/bloc/device/device_output_cubit.dart';
import 'package:intiface_central/bloc/device/device_manager_bloc.dart';
import 'package:intiface_central/bloc/device_configuration/user_device_configuration_cubit.dart';
import 'package:intiface_central/bloc/engine/engine_control_bloc.dart';
import 'package:intiface_central/src/rust/api/device_config.dart';
import 'package:intiface_central/src/rust/api/enums.dart';
import 'package:intiface_central/util/docs_screenshot_keys.dart';
import 'package:intiface_central/widget/detail_header_widget.dart';
import 'package:intiface_central/widget/expandable_card_widget.dart';
import 'package:intiface_central/widget/observation_chart_widget.dart';
import 'package:loggy/loggy.dart';

typedef _EditDevice =
    Future<void> Function(
      Future<void> Function(
        UserDeviceConfigurationCubit,
        ExposedUserDeviceIdentifier,
        ExposedServerDeviceDefinition,
      )
      edit,
    );

class DeviceDetailPage extends StatefulWidget {
  final String _address;
  final String _protocol;
  final String? _identifier;
  final VoidCallback onBack;

  DeviceDetailPage({
    super.key,
    required ExposedUserDeviceIdentifier identifier,
    required this.onBack,
  }) : _address = identifier.address,
       _protocol = identifier.protocol,
       _identifier = identifier.identifier;

  MapEntry<ExposedUserDeviceIdentifier, ExposedServerDeviceDefinition>?
  _findConfig(
    Map<ExposedUserDeviceIdentifier, ExposedServerDeviceDefinition> configs,
  ) {
    for (final entry in configs.entries) {
      if (entry.key.address == _address &&
          entry.key.protocol == _protocol &&
          entry.key.identifier == _identifier) {
        return entry;
      }
    }
    return null;
  }

  @override
  State<DeviceDetailPage> createState() => _DeviceDetailPageState();
}

class _DeviceDetailPageState extends State<DeviceDetailPage> {
  Future<void> _pending = Future.value();

  Future<void> _edit(
    Future<void> Function(
      UserDeviceConfigurationCubit,
      ExposedUserDeviceIdentifier,
      ExposedServerDeviceDefinition,
    )
    edit,
  ) {
    final device = widget;
    final cubit = context.read<UserDeviceConfigurationCubit>();
    final engine = context.read<EngineControlBloc>();
    final result = _pending.then((_) async {
      // FRB moves both arguments into updateUserConfig. Never hand it the cubit's cached handles.
      final entry = device._findConfig(await getDeviceDefinitions());
      if (entry != null && !cubit.isClosed && !engine.isRunning) {
        await edit(cubit, entry.key, entry.value);
      }
    });
    _pending = result.catchError((Object error) => logError(error));
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EngineControlBloc, EngineControlState>(
      buildWhen: (previous, current) =>
          current is EngineStartedState ||
          current is EngineStoppedState ||
          current is DeviceConnectedState ||
          current is DeviceDisconnectedState,
      builder: (context, engineState) {
        return BlocBuilder<DeviceManagerBloc, DeviceManagerState>(
          builder: (context, deviceManagerState) {
            return BlocBuilder<
              UserDeviceConfigurationCubit,
              UserDeviceConfigurationState
            >(
              builder: (context, userConfigState) {
                final userDeviceConfigCubit =
                    BlocProvider.of<UserDeviceConfigurationCubit>(context);
                final configEntry = widget._findConfig(
                  userDeviceConfigCubit.configs,
                );
                if (configEntry == null) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => widget.onBack(),
                  );
                  return const SizedBox.shrink();
                }
                final currentIdentifier = configEntry.key;
                final config = configEntry.value;

                final engineRunning = BlocProvider.of<EngineControlBloc>(
                  context,
                ).isRunning;
                final displayName = config.displayName ?? config.name;

                final deviceBloc = BlocProvider.of<DeviceManagerBloc>(context);
                final deviceCubit = deviceBloc.devices
                    .where((d) => d.device?.index == config.index)
                    .firstOrNull;
                final isConnected =
                    deviceCubit != null &&
                    deviceCubit.state is DeviceStateOnline;

                return Expanded(
                  child: Column(
                    children: [
                      DetailHeader(
                        title: displayName,
                        onBack: widget.onBack,
                        backTooltip: 'Back to device list',
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _DeviceInfoSection(
                                config: config,
                                identifier: currentIdentifier,
                                isConnected: isConnected,
                              ),
                              const Divider(),
                              _DeviceConfigSection(
                                edit: _edit,
                                config: config,
                                engineRunning: engineRunning,
                              ),
                              const Divider(),
                              if (isConnected)
                                DeviceControlsSection(deviceCubit: deviceCubit)
                              else
                                _DisconnectedControlsNotice(
                                  engineRunning: engineRunning,
                                ),
                              _FeatureConfigSection(
                                edit: _edit,
                                definition: config,
                                engineRunning: engineRunning,
                              ),
                              _ForgetDeviceButton(
                                enabled: !engineRunning,
                                onPressed: () async {
                                  await _edit(
                                    (cubit, id, _) =>
                                        cubit.removeDeviceConfig(id),
                                  );
                                  if (mounted) widget.onBack();
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _DeviceInfoSection extends StatelessWidget {
  final ExposedServerDeviceDefinition config;
  final ExposedUserDeviceIdentifier identifier;
  final bool isConnected;

  const _DeviceInfoSection({
    required this.config,
    required this.identifier,
    required this.isConnected,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      key: DocsScreenshotKeys.deviceDetailInfo,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Device Info',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          _statusRow(context),
          _infoRow(context, 'Hardware Name', config.name),
          if (config.displayName != null)
            _infoRow(context, 'Display Name', config.displayName!),
          _infoRow(context, 'Protocol', identifier.protocol),
          _infoRow(context, 'Address', identifier.address),
          _infoRow(context, 'Index', config.index.toString()),
        ],
      ),
    );
  }

  Widget _statusRow(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final statusColor = isConnected
        ? Colors.green
        : colorScheme.onSurfaceVariant;
    final label = isConnected ? 'Connected' : 'Disconnected';
    final icon = isConnected
        ? Icons.bluetooth_connected
        : Icons.bluetooth_disabled;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              'Status',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Icon(icon, size: 16, color: statusColor),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: statusColor.withValues(alpha: 0.4)),
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: statusColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _DeviceConfigSection extends StatelessWidget {
  final _EditDevice edit;
  final ExposedServerDeviceDefinition config;
  final bool engineRunning;

  const _DeviceConfigSection({
    required this.edit,
    required this.config,
    required this.engineRunning,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: DocsScreenshotKeys.deviceDetailConfiguration,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SettingsSectionCard(
        title: 'Configuration',
        margin: EdgeInsets.zero,
        children: [
          ListTile(
            enabled: !engineRunning,
            title: const Text('Display Name'),
            trailing: ResponsiveNavigationTrailing(
              value: config.displayName ?? '',
            ),
            onTap: !engineRunning
                ? () => _showDisplayNameDialog(context)
                : null,
          ),
          ListTile(
            enabled: !engineRunning,
            title: const Text('Message Gap (ms)'),
            trailing: ResponsiveNavigationTrailing(
              value: config.messageGapMs?.toString() ?? 'Default',
            ),
            onTap: !engineRunning ? () => _showMessageGapDialog(context) : null,
          ),
          SwitchListTile(
            value: !config.deny,
            onChanged: !engineRunning
                ? (value) async {
                    await edit(
                      (cubit, id, def) =>
                          cubit.updateDeviceDeny(id, def, !value),
                    );
                  }
                : null,
            title: const Text('Connect to this device'),
          ),
          SwitchListTile(
            value: config.allow,
            onChanged: !engineRunning
                ? (value) async {
                    await edit(
                      (cubit, id, def) =>
                          cubit.updateDeviceAllow(id, def, value),
                    );
                  }
                : null,
            title: const Text('Only connect to this device'),
            subtitle: const Text(
              'When enabled, only devices with this flag will connect',
            ),
          ),
        ],
      ),
    );
  }

  void _showDisplayNameDialog(BuildContext context) {
    final controller = TextEditingController(text: config.displayName ?? '');
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Display Name'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Display Name Entry'),
          onSubmitted: (value) async {
            Navigator.pop(dialogContext);
            await edit(
              (cubit, id, def) => cubit.updateDisplayName(id, def, value),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await edit(
                (cubit, id, def) =>
                    cubit.updateDisplayName(id, def, controller.text),
              );
            },
            child: const Text('Ok'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showMessageGapDialog(BuildContext context) {
    final controller = TextEditingController(
      text: config.messageGapMs?.toString() ?? '',
    );
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Message Gap (ms)'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            hintText: 'Leave empty for default',
          ),
          onSubmitted: (value) async {
            Navigator.pop(dialogContext);
            await edit(
              (cubit, id, def) =>
                  cubit.updateMessageGapMs(id, def, int.tryParse(value)),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await edit(
                (cubit, id, def) => cubit.updateMessageGapMs(
                  id,
                  def,
                  int.tryParse(controller.text),
                ),
              );
            },
            child: const Text('Ok'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await edit(
                (cubit, id, def) => cubit.updateMessageGapMs(id, def, null),
              );
            },
            child: const Text('Clear'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}

class _DisconnectedControlsNotice extends StatelessWidget {
  final bool engineRunning;

  const _DisconnectedControlsNotice({required this.engineRunning});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Device Controls',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.bluetooth_disabled,
              color: colorScheme.onSurfaceVariant,
            ),
            title: const Text('Device disconnected'),
            subtitle: Text(
              engineRunning
                  ? 'Connect this device to use device controls.'
                  : 'Start the engine and connect this device to use device controls.',
            ),
          ),
          const Divider(),
        ],
      ),
    );
  }
}

class DeviceControlsSection extends StatelessWidget {
  final DeviceCubit deviceCubit;

  const DeviceControlsSection({super.key, required this.deviceCubit});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final List<Widget> controls = [];
    final chartedFeatures = <int>{};

    for (var i = 0; i < deviceCubit.outputs.length; i++) {
      final output = deviceCubit.outputs[i];
      final featureIdx = output.feature.feature.featureIndex;
      final isLastOutputForFeature = !deviceCubit.outputs
          .skip(i + 1)
          .any((o) => o.feature.feature.featureIndex == featureIdx);
      final observationCubit =
          (isLastOutputForFeature && chartedFeatures.add(featureIdx))
          ? deviceCubit.observations[featureIdx]
          : null;

      if (output is ValueOutputCubit) {
        var range = output.feature.feature.output![output.type]!.value!;
        controls.addAll([
          ListTile(
            title: Text(output.type.name),
            subtitle: Text(
              'Description: ${output.feature.feature.featureDescription} - '
              'Step Count: $range',
            ),
          ),
          BlocBuilder<DeviceOutputCubit, DeviceOutputState>(
            bloc: output,
            buildWhen: (previous, current) =>
                current is DeviceOutputStateUpdate,
            builder: (context, state) {
              final min = range[0].toDouble();
              final max = range[1].toDouble();
              final divisions = range[1] - range[0];
              return Slider(
                min: min,
                max: max,
                value: output.currentValue.toDouble().clamp(min, max),
                divisions: divisions > 0 ? divisions : null,
                onChanged: (value) async {
                  output.setValue(value.round());
                },
              );
            },
          ),
          if (observationCubit != null)
            ObservationChartWidget(observationCubit: observationCubit),
        ]);
      } else if (output is PositionWithDurationOutputCubit) {
        var range = output.feature.feature.output![output.type]!.value!;
        controls.addAll([
          ListTile(
            title: const Text('Linear'),
            subtitle: Text(
              'Description: ${output.feature.feature.featureDescription} - '
              'Step Count: $range',
            ),
          ),
          BlocBuilder<DeviceOutputCubit, DeviceOutputState>(
            bloc: output,
            buildWhen: (previous, current) =>
                current is DeviceOutputStateUpdate,
            builder: (context, state) {
              final min = range[0].toDouble();
              final max = range[1].toDouble();
              final divisions = range[1] - range[0];
              final start = output.currentMin.clamp(min, max).toDouble();
              final end = output.currentMax.clamp(start, max).toDouble();
              return Column(
                children: [
                  RangeSlider(
                    min: min,
                    max: max,
                    values: RangeValues(start, end),
                    divisions: divisions > 0 ? divisions : null,
                    onChanged: (values) async {
                      output.setPosition(
                        values.start.roundToDouble(),
                        values.end.roundToDouble(),
                      );
                    },
                  ),
                  Slider(
                    min: 0,
                    max: 3000,
                    value: output.currentDuration.toDouble().clamp(0.0, 3000.0),
                    onChanged: (value) async {
                      output.duration(value.roundToDouble());
                    },
                  ),
                  TextButton(
                    child: const Text('Toggle Oscillation'),
                    onPressed: () => output.toggleRunning(),
                  ),
                ],
              );
            },
          ),
          if (observationCubit != null)
            ObservationChartWidget(observationCubit: observationCubit),
        ]);
      }
    }

    for (var input in deviceCubit.inputs) {
      if (input is InputReadBloc) {
        final isBattery = input.inputType.name == InputType.battery.name;
        controls.add(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: Icon(isBattery ? Icons.battery_std : Icons.sensors),
                title: Text(input.inputType.name),
                subtitle: Text(
                  'Description: ${input.descriptor} - '
                  'Sensor Range: ${input.sensorRange}',
                ),
                trailing: OutlinedButton.icon(
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Read Sensor'),
                  onPressed: () => input.add(DeviceInputReadEvent()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: BlocBuilder<DeviceInputBloc, DeviceInputState>(
                  bloc: input,
                  buildWhen: (previous, current) =>
                      current is DeviceInputStateUpdate,
                  builder: (context, state) {
                    if (isBattery) {
                      final percent = (input.currentData / 100.0).clamp(
                        0.0,
                        1.0,
                      );
                      return Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: percent,
                                minHeight: 14,
                                backgroundColor:
                                    colorScheme.surfaceContainerHighest,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${(percent * 100).round()}%',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ],
                      );
                    }
                    return Text(
                      'Value: ${input.currentData}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      }
    }

    if (controls.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Device Controls',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          ...controls,
          const Divider(),
        ],
      ),
    );
  }
}

class _FeatureConfigSection extends StatelessWidget {
  final ExposedServerDeviceDefinition definition;
  final _EditDevice edit;

  final bool engineRunning;

  const _FeatureConfigSection({
    required this.edit,
    required this.definition,
    required this.engineRunning,
  });

  @override
  Widget build(BuildContext context) {
    final features = definition.features;
    if (features.isEmpty) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 8, bottom: 4),
            child: Text(
              'Feature Configuration',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final (index, feature) in features.indexed)
            _FeatureCard(
              key: DocsScreenshotKeys.deviceDetailFeatureConfiguration(index),
              feature: feature,
              edit: edit,
              engineRunning: engineRunning,
            ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final ExposedServerDeviceFeature feature;
  final _EditDevice edit;

  final bool engineRunning;

  const _FeatureCard({
    super.key,
    required this.feature,
    required this.edit,

    required this.engineRunning,
  });

  @override
  Widget build(BuildContext context) {
    final List<Widget> outputWidgets = [];
    final output = feature.output;

    if (output != null) {
      final featureId = feature.id;
      void addOutput(
        String type,
        ExposedServerDeviceFeatureOutputProperties? Function(
          ExposedServerDeviceFeatureOutput,
        )
        select, {
        bool position = false,
        bool duration = false,
      }) {
        final props = select(output);
        if (props == null) return;
        final range = position ? props.position : props.value;
        if (range == null || (duration && props.duration == null)) {
          logWarning('Missing range for $type, cannot render.');
          return;
        }
        final base = range.base;
        final limits = range.user;
        final disabled = props.disabled;
        final enabled = !engineRunning && !disabled;
        void update(
          void Function(ExposedServerDeviceFeatureOutputProperties) change,
        ) {
          edit((cubit, id, definition) async {
            final current = definition.features
                .where((f) => f.id == featureId)
                .firstOrNull
                ?.output;
            if (current == null) return;
            final properties = select(current);
            if (properties == null) return;
            change(properties);
            definition.updateFeatureOutputProperties(props: properties);
            await cubit.updateDefinition(id, definition);
          });
        }

        outputWidgets.addAll([
          ListTile(
            subtitle: Text(
              '$type - ${duration ? 'Position' : 'Step'} Range - '
              'Min: ${base.$1} Max: ${base.$2} '
              'Step Limit - Min: ${limits.$1} Max: ${limits.$2}',
            ),
          ),
          CheckboxListTile(
            title: const Text('Disabled'),
            value: disabled,
            onChanged: engineRunning
                ? null
                : (value) => update((p) => p.disabled = value ?? false),
          ),
          FeatureRangeSlider(
            key: ValueKey((featureId, type)),
            max: base.$2,
            limits: limits,
            onCommit: !enabled
                ? null
                : (next) => update((p) {
                    final fresh = position ? p.position : p.value;
                    if (fresh == null ||
                        p.disabled ||
                        next.$2 > fresh.base.$2) {
                      return;
                    }
                    fresh.user = next;
                    if (position) {
                      p.position = fresh;
                    } else {
                      p.value = fresh;
                    }
                  }),
          ),
          if (position)
            CheckboxListTile(
              title: const Text('Reverse'),
              value: props.reversePosition,
              onChanged: !enabled
                  ? null
                  : (value) =>
                        update((p) => p.reversePosition = value ?? false),
            ),
        ]);
      }

      addOutput('Vibrate', (o) => o.vibrate);
      addOutput('Rotate', (o) => o.rotate);
      addOutput('Oscillate', (o) => o.oscillate);
      addOutput('Constrict', (o) => o.constrict);
      addOutput('Temperature', (o) => o.temperature);
      addOutput('LED', (o) => o.led);
      addOutput('Spray', (o) => o.spray);
      addOutput('Position', (o) => o.position, position: true);
      addOutput(
        'PositionWithDuration',
        (o) => o.positionWithDuration,
        position: true,
        duration: true,
      );
    }

    if (feature.input != null) {
      outputWidgets.add(
        const ListTile(
          leading: Icon(Icons.sensors),
          title: Text('Sensor Input'),
          subtitle: Text('Available when connected'),
        ),
      );
    }

    return ExpandableCardWidget(
      expansionName: 'feature-config-${feature.id}',
      title: Text(
        'Feature: ${_featureName(feature)}',
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
      ),
      body: Container(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Material(
          color: Colors.transparent,
          child: Column(children: outputWidgets),
        ),
      ),
    );
  }

  String _featureName(ExposedServerDeviceFeature feature) {
    if (feature.description.isNotEmpty) return feature.description;

    final output = feature.output;
    if (output != null) {
      if (output.vibrate != null) return 'Vibrate';
      if (output.rotate != null) return 'Rotate';
      if (output.oscillate != null) return 'Oscillate';
      if (output.constrict != null) return 'Constrict';
      if (output.temperature != null) return 'Temperature';
      if (output.led != null) return 'LED';
      if (output.spray != null) return 'Spray';
      if (output.position != null) return 'Position';
      if (output.positionWithDuration != null) return 'Position With Duration';
    }

    final input = feature.input;
    if (input != null) {
      final types = input.inputTypes;
      if (types.isNotEmpty) {
        return switch (types.first) {
          InputType.battery => 'Battery',
          InputType.rssi => 'RSSI',
          InputType.button => 'Button',
          InputType.pressure => 'Pressure',
          InputType.depth => 'Depth',
          InputType.position => 'Position',
        };
      }
    }

    return 'Unknown';
  }
}

class _ForgetDeviceButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onPressed;

  const _ForgetDeviceButton({required this.enabled, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: OutlinedButton.icon(
        onPressed: enabled
            ? () {
                showDialog(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Forget Device'),
                    content: const Text(
                      'This will remove all configuration for this device. '
                      'Are you sure?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          onPressed();
                        },
                        child: const Text('Forget'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: const Text('Cancel'),
                      ),
                    ],
                  ),
                );
              }
            : null,
        icon: const Icon(Icons.delete_outline, color: Colors.red),
        label: const Text('Forget Device'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 48),
          foregroundColor: Colors.red,
          side: BorderSide(color: Colors.red.withValues(alpha: 0.5)),
        ),
      ),
    );
  }
}
