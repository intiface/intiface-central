import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intiface_central/bloc/configuration/intiface_configuration_cubit.dart';
import 'package:intiface_central/bloc/engine/engine_control_bloc.dart';
import 'package:intiface_central/util/docs_screenshot_keys.dart';
import 'package:intiface_central/widget/settings_section_card.dart';

class RepeaterConfigWidget extends StatefulWidget {
  const RepeaterConfigWidget({super.key});

  @override
  State<RepeaterConfigWidget> createState() => _RepeaterConfigWidgetState();
}

class _RepeaterConfigWidgetState extends State<RepeaterConfigWidget> {
  late TextEditingController _repeaterAddressController;
  late TextEditingController _repeaterPortController;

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

  @override
  void initState() {
    super.initState();
    _repeaterAddressController = TextEditingController();
    _repeaterPortController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    var configCubit = BlocProvider.of<IntifaceConfigurationCubit>(context);
    _repeaterAddressController.text = configCubit.repeaterRemoteAddress;
    _repeaterPortController.text = configCubit.repeaterLocalPort.toString();
  }

  @override
  void dispose() {
    _repeaterAddressController.dispose();
    _repeaterPortController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: BlocBuilder<EngineControlBloc, EngineControlState>(
        buildWhen: ((previous, current) =>
            current is EngineStartedState || current is EngineStoppedState),
        builder: (context, engineState) {
          return BlocBuilder<
            IntifaceConfigurationCubit,
            IntifaceConfigurationState
          >(
            buildWhen: (previousState, currentState) =>
                currentState is RepeaterLocalPortState ||
                currentState is RepeaterRemoteAddressState,
            builder: (context, state) {
              var cubit = BlocProvider.of<IntifaceConfigurationCubit>(context);
              var engineIsRunning = BlocProvider.of<EngineControlBloc>(
                context,
              ).isRunning;
              return ListView(
                key: DocsScreenshotKeys.appModeSettingsBody,
                padding: const EdgeInsets.all(16),
                children: [
                  SettingsSectionCard(
                    title: "Repeater Settings",
                    children: [
                      ListTile(
                        enabled: !engineIsRunning,
                        title: const Text("Repeater Port"),
                        trailing: _navigationTrailing(
                          context,
                          cubit.repeaterLocalPort.toString(),
                        ),
                        onTap: !engineIsRunning
                            ? () {
                                _repeaterPortController.text = cubit
                                    .repeaterLocalPort
                                    .toString();
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('Local Port'),
                                    content: TextField(
                                      keyboardType: TextInputType.number,
                                      controller: _repeaterPortController,
                                      inputFormatters: <TextInputFormatter>[
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                      onSubmitted: (value) {
                                        var newPort = int.tryParse(value);
                                        if (newPort != null &&
                                            newPort > 1024 &&
                                            newPort < 65536) {
                                          cubit.repeaterLocalPort = newPort;
                                        }
                                        Navigator.pop(context);
                                      },
                                      decoration: const InputDecoration(
                                        hintText: "Local Port",
                                      ),
                                    ),
                                    actions: <Widget>[
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, 'Cancel'),
                                        child: const Text('Cancel'),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          var newPort = int.tryParse(
                                            _repeaterPortController.text,
                                          );
                                          if (newPort != null &&
                                              newPort > 1024 &&
                                              newPort < 65536) {
                                            cubit.repeaterLocalPort = newPort;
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
                      ListTile(
                        enabled: !engineIsRunning,
                        title: const Text("Remote Server Address"),
                        trailing: _navigationTrailing(
                          context,
                          cubit.repeaterRemoteAddress,
                        ),
                        onTap: !engineIsRunning
                            ? () {
                                _repeaterAddressController.text =
                                    cubit.repeaterRemoteAddress;
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('Remote Server Address'),
                                    content: TextField(
                                      controller: _repeaterAddressController,
                                      onSubmitted: (value) {
                                        cubit.repeaterRemoteAddress = value;
                                        Navigator.pop(context);
                                      },
                                      decoration: const InputDecoration(
                                        hintText: "Remote Server Address",
                                      ),
                                    ),
                                    actions: <Widget>[
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, 'Cancel'),
                                        child: const Text('Cancel'),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          cubit.repeaterRemoteAddress =
                                              _repeaterAddressController.text;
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
                    ],
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
