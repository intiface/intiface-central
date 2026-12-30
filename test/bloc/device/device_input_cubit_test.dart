import 'package:bloc_test/bloc_test.dart';
import 'package:buttplug/buttplug.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/bloc/device/device_cubit.dart';
import 'package:intiface_central/bloc/device/device_input_cubit.dart';
import 'package:intiface_central/bloc/engine/engine_messages.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

InputDataType _inputData(int value) => InputDataType()..value = value;

void main() {
  late MockButtplugClientDeviceFeature feature;

  setUp(() {
    feature = MockButtplugClientDeviceFeature();
  });

  group('InputReadBloc', () {
    blocTest<InputReadBloc, DeviceInputState>(
      'reads battery input via feature.readInput and emits update',
      setUp: () {
        when(
          () => feature.readInput(InputType.battery),
        ).thenAnswer((_) async => {InputType.battery: _inputData(85)});
      },
      build: () => InputReadBloc(feature, 'Battery Level', [
        [0, 100],
      ], InputType.battery),
      act: (bloc) => bloc.add(DeviceInputReadEvent()),
      expect: () => [
        isA<DeviceInputStateUpdate>().having((s) => s.value, 'value', 85),
      ],
      verify: (bloc) {
        expect(bloc.currentData, 85);
        verify(() => feature.readInput(InputType.battery)).called(1);
      },
    );

    blocTest<InputReadBloc, DeviceInputState>(
      'reads pressure input via feature.readInput instead of battery',
      setUp: () {
        when(
          () => feature.readInput(InputType.pressure),
        ).thenAnswer((_) async => {InputType.pressure: _inputData(42)});
      },
      build: () => InputReadBloc(feature, 'Pressure Sensor', [
        [0, 100],
      ], InputType.pressure),
      act: (bloc) => bloc.add(DeviceInputReadEvent()),
      expect: () => [
        isA<DeviceInputStateUpdate>().having((s) => s.value, 'value', 42),
      ],
      verify: (bloc) {
        expect(bloc.currentData, 42);
        verify(() => feature.readInput(InputType.pressure)).called(1);
        verifyNever(() => feature.readInput(InputType.battery));
      },
    );

    blocTest<InputReadBloc, DeviceInputState>(
      'only emits when reading value changes',
      setUp: () {
        var callCount = 0;
        when(() => feature.readInput(InputType.rssi)).thenAnswer((_) async {
          callCount++;
          if (callCount <= 2) {
            return {InputType.rssi: _inputData(-55)};
          }
          return {InputType.rssi: _inputData(-60)};
        });
      },
      build: () => InputReadBloc(feature, 'RSSI', [
        [-100, 0],
      ], InputType.rssi),
      act: (bloc) {
        bloc
          ..add(DeviceInputReadEvent())
          ..add(DeviceInputReadEvent())
          ..add(DeviceInputReadEvent());
      },
      expect: () => [
        isA<DeviceInputStateUpdate>().having((s) => s.value, 'value', -55),
        isA<DeviceInputStateUpdate>().having((s) => s.value, 'value', -60),
      ],
      verify: (bloc) {
        expect(bloc.currentData, -60);
        verify(() => feature.readInput(InputType.rssi)).called(3);
      },
    );

    blocTest<InputReadBloc, DeviceInputState>(
      'does not emit when reading map does not contain inputType',
      setUp: () {
        when(
          () => feature.readInput(InputType.pressure),
        ).thenAnswer((_) async => {});
      },
      build: () => InputReadBloc(feature, 'Pressure Sensor', [
        [0, 100],
      ], InputType.pressure),
      act: (bloc) => bloc.add(DeviceInputReadEvent()),
      expect: () => <DeviceInputState>[],
      verify: (bloc) {
        expect(bloc.currentData, 0);
      },
    );

    blocTest<InputReadBloc, DeviceInputState>(
      'handles readInput exceptions gracefully without crashing',
      setUp: () {
        var callCount = 0;
        when(() => feature.readInput(InputType.pressure)).thenAnswer((_) async {
          callCount++;
          if (callCount == 1) {
            throw Exception('Device disconnected');
          }
          return {InputType.pressure: _inputData(30)};
        });
      },
      build: () => InputReadBloc(feature, 'Pressure Sensor', [
        [0, 100],
      ], InputType.pressure),
      act: (bloc) {
        bloc
          ..add(DeviceInputReadEvent())
          ..add(DeviceInputReadEvent());
      },
      expect: () => [
        isA<DeviceInputStateUpdate>().having((s) => s.value, 'value', 30),
      ],
      errors: () => isEmpty,
      verify: (bloc) {
        expect(bloc.currentData, 30);
        verify(() => feature.readInput(InputType.pressure)).called(2);
      },
    );
  });

  group('DeviceCubit input wiring', () {
    test(
      'wires each InputReadBloc to its own feature and input type',
      () async {
        final device = MockButtplugClientDevice();
        final batteryFeature = MockButtplugClientDeviceFeature();
        final pressureFeature = MockButtplugClientDeviceFeature();

        final batteryDescriptor = ClientDeviceFeature()
          ..featureIndex = 0
          ..featureDescription = 'Battery'
          ..input = {
            InputType.battery: ClientDeviceFeatureInputInfo()
              ..value = [
                [0, 100],
              ]
              ..command = ['Read'],
          };
        final pressureDescriptor = ClientDeviceFeature()
          ..featureIndex = 1
          ..featureDescription = 'Pressure'
          ..input = {
            InputType.pressure: ClientDeviceFeatureInputInfo()
              ..value = [
                [0, 100],
              ]
              ..command = ['Read'],
          };

        when(() => batteryFeature.feature).thenReturn(batteryDescriptor);
        when(() => pressureFeature.feature).thenReturn(pressureDescriptor);
        when(
          () => pressureFeature.readInput(InputType.pressure),
        ).thenAnswer((_) async => {InputType.pressure: _inputData(73)});
        when(
          () => device.features,
        ).thenReturn({0: batteryFeature, 1: pressureFeature});

        final cubit = DeviceCubit(
          device,
          const Stream<DeviceOutputObservation>.empty(),
        );
        addTearDown(cubit.close);

        expect(cubit.inputs, hasLength(2));
        final pressureBloc =
            cubit.inputs.firstWhere((b) => b.inputType == InputType.pressure)
                as InputReadBloc;
        addTearDown(pressureBloc.close);

        final updateFuture = pressureBloc.stream.firstWhere(
          (s) => s is DeviceInputStateUpdate,
        );
        pressureBloc.add(DeviceInputReadEvent());
        final state = await updateFuture as DeviceInputStateUpdate;

        expect(state.value, 73);
        expect(pressureBloc.currentData, 73);
        verify(() => pressureFeature.readInput(InputType.pressure)).called(1);
        verifyNever(() => batteryFeature.readInput(InputType.battery));
        verifyNever(() => device.battery());
      },
    );
  });
}
