import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:buttplug/buttplug.dart';
import 'package:discord_rich_presence/discord_rich_presence.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/bloc/device/device_cubit.dart';
import 'package:intiface_central/bloc/util/discord_cubit.dart';
import 'package:mocktail/mocktail.dart';

class _MockDeviceCubit extends MockCubit<DeviceState> implements DeviceCubit {}

class _MockButtplugClientDevice extends Mock implements ButtplugClientDevice {}

class _FakeDiscordClient extends Fake implements Client {
  _FakeDiscordClient(this.clientId);

  @override
  final String clientId;

  final List<Activity> activities = [];
  Completer<Activity>? _nextActivityCompleter;

  Future<Activity> nextActivity() {
    final completer = Completer<Activity>();
    _nextActivityCompleter = completer;
    return completer.future;
  }

  @override
  Future<void> connect() async {}

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> setActivity(Activity activity) async {
    activities.add(activity);
    final completer = _nextActivityCompleter;
    if (completer != null && !completer.isCompleted) {
      _nextActivityCompleter = null;
      completer.complete(activity);
    }
  }
}

DeviceCubit _mockDeviceCubit({
  required String name,
  String? displayName,
  bool connected = true,
}) {
  final device = _MockButtplugClientDevice();
  when(() => device.name).thenReturn(name);
  when(() => device.displayName).thenReturn(displayName);
  when(() => device.connected).thenReturn(connected);

  final cubit = _MockDeviceCubit();
  when(() => cubit.device).thenReturn(device);
  return cubit;
}

void main() {
  group('DiscordBloc', () {
    late _FakeDiscordClient fakeClient;
    late DiscordBloc bloc;

    setUp(() {
      fakeClient = _FakeDiscordClient('test-client-id');
      bloc = DiscordBloc(
        clientId: 'test-client-id',
        clientFactory: (_) => fakeClient,
      );
    });

    tearDown(() async {
      await bloc.close();
    });

    Future<void> startEngine() async {
      final initialActivity = fakeClient.nextActivity();
      bloc.add(DiscordEngineStartedEvent());
      final activity = await initialActivity;
      expect(activity.details, 'No toys connected.');
    }

    test('uses displayName when present', () async {
      await startEngine();

      final activityFuture = fakeClient.nextActivity();
      bloc.add(
        DiscordDeviceAddedEvent(
          _mockDeviceCubit(name: 'Base Toy', displayName: 'Custom Toy'),
        ),
      );

      final activity = await activityFuture;
      expect(activity.details, 'Custom Toy connected.');
    });

    test('trims displayName when surrounded by whitespace', () async {
      await startEngine();

      final activityFuture = fakeClient.nextActivity();
      bloc.add(
        DiscordDeviceAddedEvent(
          _mockDeviceCubit(name: 'Base Toy', displayName: '  Custom Toy  '),
        ),
      );

      final activity = await activityFuture;
      expect(activity.details, 'Custom Toy connected.');
    });

    test('falls back to name when displayName is null', () async {
      await startEngine();

      final activityFuture = fakeClient.nextActivity();
      bloc.add(
        DiscordDeviceAddedEvent(
          _mockDeviceCubit(name: 'Base Toy', displayName: null),
        ),
      );

      final activity = await activityFuture;
      expect(activity.details, 'Base Toy connected.');
    });

    test('falls back to name when displayName is empty', () async {
      await startEngine();

      final activityFuture = fakeClient.nextActivity();
      bloc.add(
        DiscordDeviceAddedEvent(
          _mockDeviceCubit(name: 'Base Toy', displayName: ''),
        ),
      );

      final activity = await activityFuture;
      expect(activity.details, 'Base Toy connected.');
    });

    test('falls back to name when displayName is whitespace', () async {
      await startEngine();

      final activityFuture = fakeClient.nextActivity();
      bloc.add(
        DiscordDeviceAddedEvent(
          _mockDeviceCubit(name: 'Base Toy', displayName: '   \t\n  '),
        ),
      );

      final activity = await activityFuture;
      expect(activity.details, 'Base Toy connected.');
    });
  });
}
