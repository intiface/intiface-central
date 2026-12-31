import 'package:buttplug/buttplug.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/bloc/device/device_cubit.dart';
import 'package:intiface_central/bloc/device/device_input_cubit.dart';
import 'package:intiface_central/bloc/device/device_manager_bloc.dart';
import 'package:intiface_central/bloc/device/device_output_cubit.dart';
import 'package:intiface_central/bloc/engine/engine_control_bloc.dart';
import 'package:intiface_central/page/device_detail_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/device_fixtures.dart';
import '../helpers/fake_blocs.dart';
import '../helpers/mocks.dart';
import '../helpers/pump_app.dart';

class _FakeDeviceOutputCommand extends Fake implements DeviceOutputCommand {}

MockButtplugClientDeviceFeature _makeFeature({
  required OutputType type,
  String description = 'Test Feature',
  int minSteps = 0,
  int maxSteps = 100,
}) {
  final clientFeature = ClientDeviceFeature()
    ..featureIndex = 0
    ..featureDescription = description
    ..output = {
      type: ClientDeviceFeatureOutputInfo()
        ..value = [minSteps, maxSteps]
        ..duration = type == OutputType.hwPositionWithDuration
            ? [0, 3000]
            : null,
    };

  final feature = MockButtplugClientDeviceFeature();
  when(() => feature.feature).thenReturn(clientFeature);
  when(() => feature.runOutput(any())).thenAnswer((_) async {});
  return feature;
}

MockDeviceCubit _makeOnlineDeviceCubit({
  int index = 0,
  List<DeviceOutputCubit> outputs = const [],
  List<DeviceInputBloc> inputs = const [],
}) {
  final clientDevice = MockButtplugClientDevice();
  when(() => clientDevice.index).thenReturn(index);

  final deviceCubit = MockDeviceCubit();
  when(() => deviceCubit.state).thenReturn(DeviceStateOnline());
  when(() => deviceCubit.device).thenReturn(clientDevice);
  when(() => deviceCubit.outputs).thenReturn(outputs);
  when(() => deviceCubit.inputs).thenReturn(inputs);
  when(() => deviceCubit.observations).thenReturn({});
  return deviceCubit;
}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeDeviceOutputCommand());
  });

  group('DeviceControlsSection sliders', () {
    testWidgets('rounds float-drift values in ValueOutputCubit slider', (
      tester,
    ) async {
      final feature = _makeFeature(
        type: OutputType.vibrate,
        minSteps: 0,
        maxSteps: 100,
      );
      final output = ValueOutputCubit(feature, OutputType.vibrate);
      addTearDown(output.close);
      final deviceCubit = _makeOnlineDeviceCubit(outputs: [output]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DeviceControlsSection(deviceCubit: deviceCubit)),
        ),
      );

      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.min, 0.0);
      expect(slider.max, 100.0);
      expect(slider.divisions, 100);

      slider.onChanged!(28.999999999999996);
      await tester.pump();
      expect(output.currentValue, 29);

      tester.widget<Slider>(find.byType(Slider)).onChanged!(28.000000000000004);
      await tester.pump();
      expect(output.currentValue, 28);

      tester.widget<Slider>(find.byType(Slider)).onChanged!(56.00000000000001);
      await tester.pump();
      expect(output.currentValue, 56);
    });

    testWidgets('computes divisions from range span and handles zero span', (
      tester,
    ) async {
      final nonZeroMinFeature = _makeFeature(
        type: OutputType.vibrate,
        minSteps: 10,
        maxSteps: 100,
      );
      final nonZeroMinOutput = ValueOutputCubit(
        nonZeroMinFeature,
        OutputType.vibrate,
      );
      addTearDown(nonZeroMinOutput.close);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DeviceControlsSection(
              deviceCubit: _makeOnlineDeviceCubit(outputs: [nonZeroMinOutput]),
            ),
          ),
        ),
      );

      final nonZeroSlider = tester.widget<Slider>(find.byType(Slider));
      expect(nonZeroSlider.min, 10.0);
      expect(nonZeroSlider.max, 100.0);
      expect(nonZeroSlider.divisions, 90);
      expect(nonZeroSlider.value, 10.0);

      final zeroSpanFeature = _makeFeature(
        type: OutputType.vibrate,
        minSteps: 0,
        maxSteps: 0,
      );
      final zeroSpanOutput = ValueOutputCubit(
        zeroSpanFeature,
        OutputType.vibrate,
      );
      addTearDown(zeroSpanOutput.close);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DeviceControlsSection(
              deviceCubit: _makeOnlineDeviceCubit(outputs: [zeroSpanOutput]),
            ),
          ),
        ),
      );

      final zeroSpanSlider = tester.widget<Slider>(find.byType(Slider));
      expect(zeroSpanSlider.divisions, isNull);
    });

    testWidgets(
      'rounds float-drift values in PositionWithDurationOutputCubit sliders',
      (tester) async {
        final feature = _makeFeature(
          type: OutputType.hwPositionWithDuration,
          minSteps: 0,
          maxSteps: 100,
        );
        final output = PositionWithDurationOutputCubit(feature);
        addTearDown(output.close);
        final deviceCubit = _makeOnlineDeviceCubit(outputs: [output]);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DeviceControlsSection(deviceCubit: deviceCubit),
            ),
          ),
        );

        final rangeSlider = tester.widget<RangeSlider>(
          find.byType(RangeSlider),
        );
        expect(rangeSlider.divisions, 100);
        rangeSlider.onChanged!(
          const RangeValues(28.999999999999996, 56.00000000000001),
        );
        await tester.pump();
        expect(output.currentMin, 29.0);
        expect(output.currentMax, 56.0);

        final durationSlider = tester.widget<Slider>(find.byType(Slider));
        durationSlider.onChanged!(1499.9999999999998);
        await tester.pump();
        expect(output.currentDuration, 1500.0);
      },
    );
  });

  group('DeviceDetailPage connection status', () {
    testWidgets(
      'shows Disconnected status and controls notice when engine is stopped',
      (tester) async {
        final userConfigCubit = MockUserDeviceConfigurationCubit();
        final device = singleVibrator();
        stubUserDeviceConfigurationCubit(
          userConfigCubit,
          configs: {device.identifier: device.definition},
        );

        await pumpApp(
          tester,
          child: Scaffold(
            body: Column(
              children: [
                DeviceDetailPage(identifier: device.identifier, onBack: () {}),
              ],
            ),
          ),
          userConfigCubit: userConfigCubit,
        );

        expect(find.text('Disconnected'), findsOneWidget);
        expect(find.text('Connected'), findsNothing);
        expect(find.byIcon(Icons.bluetooth_disabled), findsWidgets);
        expect(find.text('Device disconnected'), findsOneWidget);
        expect(
          find.text(
            'Start the engine and connect this device to use device controls.',
          ),
          findsOneWidget,
        );
        expect(find.byType(DeviceControlsSection), findsNothing);
      },
    );

    testWidgets(
      'shows Disconnected status and connect notice when engine is running',
      (tester) async {
        final userConfigCubit = MockUserDeviceConfigurationCubit();
        final device = singleVibrator();
        stubUserDeviceConfigurationCubit(
          userConfigCubit,
          configs: {device.identifier: device.definition},
        );

        final engineControlBloc = MockEngineControlBloc();
        when(() => engineControlBloc.state).thenReturn(EngineStartedState());
        when(() => engineControlBloc.isRunning).thenReturn(true);

        await pumpApp(
          tester,
          child: Scaffold(
            body: Column(
              children: [
                DeviceDetailPage(identifier: device.identifier, onBack: () {}),
              ],
            ),
          ),
          engineControlBloc: engineControlBloc,
          userConfigCubit: userConfigCubit,
        );

        expect(find.text('Disconnected'), findsOneWidget);
        expect(find.text('Device disconnected'), findsOneWidget);
        expect(
          find.text('Connect this device to use device controls.'),
          findsOneWidget,
        );
        expect(find.byType(DeviceControlsSection), findsNothing);
      },
    );

    testWidgets(
      'shows Connected status and DeviceControlsSection when device is online',
      (tester) async {
        final userConfigCubit = MockUserDeviceConfigurationCubit();
        final device = singleVibrator();
        stubUserDeviceConfigurationCubit(
          userConfigCubit,
          configs: {device.identifier: device.definition},
        );

        final feature = _makeFeature(
          type: OutputType.vibrate,
          minSteps: 0,
          maxSteps: 20,
        );
        final output = ValueOutputCubit(feature, OutputType.vibrate);
        addTearDown(output.close);
        final onlineCubit = _makeOnlineDeviceCubit(
          index: device.definition.index,
          outputs: [output],
        );

        final engineControlBloc = MockEngineControlBloc();
        when(() => engineControlBloc.state).thenReturn(EngineStartedState());
        when(() => engineControlBloc.isRunning).thenReturn(true);

        final deviceManagerBloc = MockDeviceManagerBloc();
        when(
          () => deviceManagerBloc.state,
        ).thenReturn(DeviceManagerDeviceOnlineState(onlineCubit));
        when(() => deviceManagerBloc.devices).thenReturn([onlineCubit]);
        when(() => deviceManagerBloc.scanning).thenReturn(false);

        await pumpApp(
          tester,
          child: Scaffold(
            body: Column(
              children: [
                DeviceDetailPage(identifier: device.identifier, onBack: () {}),
              ],
            ),
          ),
          engineControlBloc: engineControlBloc,
          deviceManagerBloc: deviceManagerBloc,
          userConfigCubit: userConfigCubit,
        );

        expect(find.text('Connected'), findsOneWidget);
        expect(find.text('Disconnected'), findsNothing);
        expect(find.byIcon(Icons.bluetooth_connected), findsOneWidget);
        expect(find.text('Device disconnected'), findsNothing);
        expect(find.byType(DeviceControlsSection), findsOneWidget);
        expect(find.byType(Slider), findsOneWidget);
      },
    );
  });

  group('DeviceControlsSection sensors', () {
    testWidgets(
      'renders battery bar and updates when Read Sensor is pressed',
      (tester) async {
        final feature = MockButtplugClientDeviceFeature();
        final reading = InputDataType()..value = 75;
        when(
          () => feature.readInput(InputType.battery),
        ).thenAnswer((_) async => {InputType.battery: reading});

        final input = InputReadBloc(
          feature,
          'Battery Level',
          const [
            [0, 100],
          ],
          InputType.battery,
        );
        addTearDown(input.close);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DeviceControlsSection(
                deviceCubit: _makeOnlineDeviceCubit(inputs: [input]),
              ),
            ),
          ),
        );

        expect(find.byIcon(Icons.battery_std), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(find.text('0%'), findsOneWidget);
        expect(find.text('Read Sensor'), findsOneWidget);

        await tester.tap(find.text('Read Sensor'));
        await tester.pumpAndSettle();

        expect(find.text('75%'), findsOneWidget);
        final bar = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(bar.value, 0.75);
      },
    );

    testWidgets(
      'renders non-battery sensor readout and updates on Read Sensor',
      (tester) async {
        final feature = MockButtplugClientDeviceFeature();
        final reading = InputDataType()..value = 42;
        when(
          () => feature.readInput(InputType.pressure),
        ).thenAnswer((_) async => {InputType.pressure: reading});

        final input = InputReadBloc(
          feature,
          'Pressure Sensor',
          const [
            [0, 100],
          ],
          InputType.pressure,
        );
        addTearDown(input.close);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DeviceControlsSection(
                deviceCubit: _makeOnlineDeviceCubit(inputs: [input]),
              ),
            ),
          ),
        );

        expect(find.byIcon(Icons.sensors), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(find.text('Value: 0'), findsOneWidget);

        await tester.tap(find.text('Read Sensor'));
        await tester.pumpAndSettle();

        expect(find.text('Value: 42'), findsOneWidget);
      },
    );
  });
}
