import 'dart:async';
import 'dart:convert';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:intiface_central/bloc/engine/engine_control_bloc.dart';
import 'package:intiface_central/bloc/engine/engine_repository.dart';
import 'package:intiface_central/bloc/engine/foreground_task_library_engine_provider.dart';
import 'package:intiface_central/bloc/engine/engine_messages.dart';
import 'package:intiface_central/src/rust/api/runtime.dart';

import '../../helpers/ffi_fixtures.dart';
import '../../helpers/mocks.dart';
import '../../helpers/rust_lib_mock.dart';

class FakeEngineOptionsExternal extends Fake implements EngineOptionsExternal {}

void main() {
  late MockEngineRepository mockRepo;
  late StreamController<EngineOutput> streamController;

  late MockRustLibApi mockRustApi;

  setUpAll(() {
    registerFallbackValue(FakeEngineOptionsExternal());

    // Set up RustLib mock for the entire test file — needed for
    // ExposedUserDeviceIdentifier factory constructor calls.
    mockRustApi = MockRustLibApi();
    setUpRustLibMock(mockRustApi);
    final fakeId = fakeDeviceIdentifier();
    when(
      () => mockRustApi.crateApiDeviceConfigExposedUserDeviceIdentifierNew(
        address: any(named: 'address'),
        protocol: any(named: 'protocol'),
        identifier: any(named: 'identifier'),
      ),
    ).thenReturn(fakeId);
  });

  tearDownAll(() {
    tearDownRustLibMock();
  });

  EngineControlBloc buildBloc() {
    mockRepo = MockEngineRepository();
    streamController = StreamController<EngineOutput>();
    when(
      () => mockRepo.messageStream,
    ).thenAnswer((_) => streamController.stream);
    when(
      () => mockRepo.start(options: any(named: 'options')),
    ).thenAnswer((_) async {});
    when(() => mockRepo.stop()).thenAnswer((_) async {});
    when(() => mockRepo.send(any())).thenReturn(null);
    return EngineControlBloc(mockRepo);
  }

  group('EngineControlBloc', () {
    test('ClientConnecting deserializes from EngineMessage JSON', () {
      final message = EngineMessage.fromJson(
        jsonDecode('{"ClientConnecting":{}}') as Map<String, dynamic>,
      );

      expect(message.clientConnecting, isA<ClientConnecting>());
    });

    test('EngineServerCreated deserializes optional service metadata', () {
      final message = EngineMessage.fromJson({
        'EngineServerCreated': {
          'service_type': '_intiface_engine._tcp',
          'instance_name': 'Intiface Test',
          'port': 12345,
          'txt_records': ['path=/'],
        },
      });

      final service = message.engineServerCreated;
      expect(service, isNotNull);
      expect(service!.serviceType, '_intiface_engine._tcp');
      expect(service.instanceName, 'Intiface Test');
      expect(service.port, 12345);
      expect(service.txtRecords, ['path=/']);
    });

    blocTest<EngineControlBloc, EngineControlState>(
      'foreground stop timeout reports the failure without declaring a stop',
      build: buildBloc,
      seed: () => EngineStartedState(),
      act: (bloc) {
        when(() => mockRepo.stop()).thenAnswer((_) async {
          throw const ForegroundShutdownException(
            'native stop: EngineCleanupTimeout: generation 1 did not finish within 10s',
          );
        });
        bloc.add(EngineControlEventStop());
      },
      expect: () => [
        isA<EngineErrorState>().having(
          (state) => state.error,
          'error',
          contains(
            'EngineCleanupTimeout: generation 1 did not finish within 10s',
          ),
        ),
      ],
      errors: () => [isA<ForegroundShutdownException>()],
      verify: (bloc) => expect(bloc.isRunning, isTrue),
    );

    test('initial state is EngineStoppedState', () {
      final bloc = buildBloc();
      expect(bloc.state, isA<EngineStoppedState>());
      bloc.close();
    });

    test('isRunning is false when stopped', () {
      final bloc = buildBloc();
      expect(bloc.isRunning, isFalse);
      bloc.close();
    });

    test('devices list is initially empty', () {
      final bloc = buildBloc();
      expect(bloc.devices, isEmpty);
      bloc.close();
    });

    blocTest<EngineControlBloc, EngineControlState>(
      'emits EngineStartingState then EngineStartedState on engine started',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(EngineControlEventStart(options: FakeEngineOptionsExternal()));
        await Future.delayed(const Duration(milliseconds: 50));

        final msg = EngineMessage()..engineStarted = EngineStarted();
        streamController.add(EngineOutput(msg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        await streamController.close();
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => [
        isA<EngineStartingState>(),
        isA<EngineStartedState>(),
        isA<ClientDisconnectedState>(),
        isA<EngineStoppedState>(),
      ],
      verify: (_) {
        verify(() => mockRepo.start(options: any(named: 'options'))).called(1);
      },
    );

    blocTest<EngineControlBloc, EngineControlState>(
      'emits EngineServerCreatedState',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(EngineControlEventStart(options: FakeEngineOptionsExternal()));
        await Future.delayed(const Duration(milliseconds: 50));

        final msg = EngineMessage()
          ..engineServerCreated = (EngineServerCreated()
            ..serviceType = '_intiface_engine._tcp'
            ..instanceName = 'Intiface Test'
            ..port = 12345
            ..txtRecords = ['path=/']);
        streamController.add(EngineOutput(msg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        await streamController.close();
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => [
        isA<EngineStartingState>(),
        isA<EngineServerCreatedState>()
            .having(
              (state) => state.service?.serviceType,
              'serviceType',
              '_intiface_engine._tcp',
            )
            .having(
              (state) => state.service?.instanceName,
              'instanceName',
              'Intiface Test',
            )
            .having((state) => state.service?.port, 'port', 12345)
            .having((state) => state.service?.txtRecords, 'txtRecords', [
              'path=/',
            ]),
        isA<EngineStoppedState>(),
      ],
    );

    blocTest<EngineControlBloc, EngineControlState>(
      'emits EngineStoppedState when repo.start throws',
      build: () {
        final bloc = buildBloc();
        when(
          () => mockRepo.start(options: any(named: 'options')),
        ).thenThrow(Exception('start failed'));
        return bloc;
      },
      act: (bloc) async {
        bloc.add(EngineControlEventStart(options: FakeEngineOptionsExternal()));
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => [isA<EngineStoppedState>()],
    );

    blocTest<EngineControlBloc, EngineControlState>(
      'emits ClientConnectingState then ClientConnectedState then ClientDisconnectedState',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(EngineControlEventStart(options: FakeEngineOptionsExternal()));
        await Future.delayed(const Duration(milliseconds: 50));

        final connectingMsg = EngineMessage()
          ..clientConnecting = ClientConnecting();
        streamController.add(EngineOutput(connectingMsg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        final connectMsg = EngineMessage()
          ..clientConnected = (ClientConnected()..clientName = 'Test Client');
        streamController.add(EngineOutput(connectMsg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        final disconnectMsg = EngineMessage()
          ..clientDisconnected = ClientDisconnected();
        streamController.add(EngineOutput(disconnectMsg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        await streamController.close();
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => [
        isA<EngineStartingState>(),
        isA<ClientConnectingState>(),
        isA<ClientConnectedState>().having(
          (s) => s.clientName,
          'clientName',
          'Test Client',
        ),
        isA<ClientDisconnectedState>(),
        isA<EngineStoppedState>(),
      ],
    );

    blocTest<EngineControlBloc, EngineControlState>(
      'emits ClientConnectingState then ClientDisconnectedState when handshake does not complete',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(EngineControlEventStart(options: FakeEngineOptionsExternal()));
        await Future.delayed(const Duration(milliseconds: 50));

        final connectingMsg = EngineMessage()
          ..clientConnecting = ClientConnecting();
        streamController.add(EngineOutput(connectingMsg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        final disconnectMsg = EngineMessage()
          ..clientDisconnected = ClientDisconnected();
        streamController.add(EngineOutput(disconnectMsg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        await streamController.close();
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => [
        isA<EngineStartingState>(),
        isA<ClientConnectingState>(),
        isA<ClientDisconnectedState>(),
        isA<EngineStoppedState>(),
      ],
    );

    blocTest<EngineControlBloc, EngineControlState>(
      'emits ClientConnectedState then ClientDisconnectedState',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(EngineControlEventStart(options: FakeEngineOptionsExternal()));
        await Future.delayed(const Duration(milliseconds: 50));

        final connectMsg = EngineMessage()
          ..clientConnected = (ClientConnected()..clientName = 'Test Client');
        streamController.add(EngineOutput(connectMsg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        final disconnectMsg = EngineMessage()
          ..clientDisconnected = ClientDisconnected();
        streamController.add(EngineOutput(disconnectMsg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        await streamController.close();
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => [
        isA<EngineStartingState>(),
        isA<ClientConnectedState>().having(
          (s) => s.clientName,
          'clientName',
          'Test Client',
        ),
        isA<ClientDisconnectedState>(),
        isA<EngineStoppedState>(),
      ],
    );

    blocTest<EngineControlBloc, EngineControlState>(
      'emits EnginePortInUseState on port_in_use engine error',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(EngineControlEventStart(options: FakeEngineOptionsExternal()));
        await Future.delayed(const Duration(milliseconds: 50));

        final msg = EngineMessage()
          ..engineError = (EngineError()
            ..error = 'Port already in use'
            ..detail = (EngineErrorDetail()
              ..code = 'port_in_use'
              ..port = 12345
              ..address = '127.0.0.1'));
        streamController.add(EngineOutput(msg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        await streamController.close();
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => [
        isA<EngineStartingState>(),
        isA<EnginePortInUseState>()
            .having((s) => s.error, 'error', 'Port already in use')
            .having((s) => s.port, 'port', 12345)
            .having((s) => s.address, 'address', '127.0.0.1'),
        isA<EngineStoppedState>(),
      ],
      verify: (_) {
        verify(() => mockRepo.start(options: any(named: 'options'))).called(1);
      },
    );

    blocTest<EngineControlBloc, EngineControlState>(
      'emits EngineErrorState on engine error without a detail code',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(EngineControlEventStart(options: FakeEngineOptionsExternal()));
        await Future.delayed(const Duration(milliseconds: 50));

        final msg = EngineMessage()
          ..engineError = (EngineError()..error = 'Engine exploded');
        streamController.add(EngineOutput(msg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        await streamController.close();
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => [
        isA<EngineStartingState>(),
        isA<EngineErrorState>().having(
          (s) => s.error,
          'error',
          'Engine exploded',
        ),
        isA<EngineStoppedState>(),
      ],
    );

    blocTest<EngineControlBloc, EngineControlState>(
      'emits EngineErrorState on engine error with an unrecognized detail code',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(EngineControlEventStart(options: FakeEngineOptionsExternal()));
        await Future.delayed(const Duration(milliseconds: 50));

        final msg = EngineMessage()
          ..engineError = (EngineError()
            ..error = 'Something else went wrong'
            ..detail = (EngineErrorDetail()..code = 'generic_engine_error'));
        streamController.add(EngineOutput(msg, null));
        await Future.delayed(const Duration(milliseconds: 50));

        await streamController.close();
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => [
        isA<EngineStartingState>(),
        isA<EngineErrorState>().having(
          (s) => s.error,
          'error',
          'Something else went wrong',
        ),
        isA<EngineStoppedState>(),
      ],
    );

    blocTest<EngineControlBloc, EngineControlState>(
      'stop when already stopped is a no-op',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(EngineControlEventStop());
        await Future.delayed(const Duration(milliseconds: 50));
      },
      expect: () => [],
      verify: (_) {
        verifyNever(() => mockRepo.stop());
      },
    );

    group('device events', () {
      blocTest<EngineControlBloc, EngineControlState>(
        'emits DeviceConnectedState on device connected message',
        build: buildBloc,
        act: (bloc) async {
          bloc.add(
            EngineControlEventStart(options: FakeEngineOptionsExternal()),
          );
          await Future.delayed(const Duration(milliseconds: 50));

          final msg = EngineMessage()
            ..deviceConnected = DeviceConnected(
              name: 'Test Device',
              index: 0,
              identifier: const SerializableUserConfigDeviceIdentifier(
                'test-addr',
                'lovense',
                null,
              ),
            );
          streamController.add(EngineOutput(msg, null));
          await Future.delayed(const Duration(milliseconds: 50));

          await streamController.close();
          await Future.delayed(const Duration(milliseconds: 50));
        },
        expect: () => [
          isA<EngineStartingState>(),
          isA<DeviceConnectedState>()
              .having((s) => s.name, 'name', 'Test Device')
              .having((s) => s.index, 'index', 0),
          isA<EngineStoppedState>(),
        ],
      );

      blocTest<EngineControlBloc, EngineControlState>(
        'emits DeviceDisconnectedState after device disconnected',
        build: buildBloc,
        act: (bloc) async {
          bloc.add(
            EngineControlEventStart(options: FakeEngineOptionsExternal()),
          );
          await Future.delayed(const Duration(milliseconds: 50));

          final connectMsg = EngineMessage()
            ..deviceConnected = DeviceConnected(
              name: 'Test Device',
              index: 0,
              identifier: const SerializableUserConfigDeviceIdentifier(
                'test-addr',
                'lovense',
                null,
              ),
            );
          streamController.add(EngineOutput(connectMsg, null));
          await Future.delayed(const Duration(milliseconds: 50));

          final disconnectMsg = EngineMessage()
            ..deviceDisconnected = (DeviceDisconnected()..index = 0);
          streamController.add(EngineOutput(disconnectMsg, null));
          await Future.delayed(const Duration(milliseconds: 50));

          await streamController.close();
          await Future.delayed(const Duration(milliseconds: 50));
        },
        expect: () => [
          isA<EngineStartingState>(),
          isA<DeviceConnectedState>(),
          isA<DeviceDisconnectedState>().having((s) => s.index, 'index', 0),
          isA<EngineStoppedState>(),
        ],
      );
    });
  });
}
