import 'dart:async';

import 'package:buttplug/buttplug.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/bloc/device/device_output_cubit.dart';
import 'package:intiface_central/bloc/util/error_notifier_cubit.dart';
import 'package:intiface_central/util/logging.dart';
import 'package:loggy/loggy.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

class _FakeDeviceOutputCommand extends Fake implements DeviceOutputCommand {}

class _RecordingPrinter extends LoggyPrinter {
  final List<LogRecord> records = [];
  final ErrorNotifier errorNotifier;

  _RecordingPrinter(this.errorNotifier);

  @override
  void onLog(LogRecord record) {
    records.add(record);
    errorNotifier.onLog(record);
  }
}

MockButtplugClientDeviceFeature _makeFeature({
  required OutputType type,
  String description = 'Test Feature',
  int maxSteps = 100,
}) {
  final clientFeature = ClientDeviceFeature()
    ..featureIndex = 0
    ..featureDescription = description
    ..output = {
      type: ClientDeviceFeatureOutputInfo()
        ..value = [0, maxSteps]
        ..duration = type == OutputType.hwPositionWithDuration
            ? [0, 3000]
            : null,
    };

  final feature = MockButtplugClientDeviceFeature();
  when(() => feature.feature).thenReturn(clientFeature);
  return feature;
}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeDeviceOutputCommand());
  });

  late ErrorNotifier errorNotifier;
  late ErrorNotifierCubit errorNotifierCubit;
  late StreamSubscription<LogRecord> errorSub;
  late _RecordingPrinter printer;

  setUp(() {
    errorNotifier = ErrorNotifier();
    errorNotifierCubit = ErrorNotifierCubit();
    errorSub = errorNotifier.stream.listen(errorNotifierCubit.emitError);
    printer = _RecordingPrinter(errorNotifier);
    Loggy.initLoggy(logPrinter: printer);
  });

  tearDown(() async {
    await errorSub.cancel();
    await errorNotifierCubit.close();
  });

  group('ValueOutputCubit', () {
    test('updates value and keeps state when runOutput succeeds', () async {
      final feature = _makeFeature(type: OutputType.vibrate);
      when(() => feature.runOutput(any())).thenAnswer((_) async {});

      final cubit = ValueOutputCubit(feature, OutputType.vibrate);
      addTearDown(cubit.close);

      final states = <DeviceOutputState>[];
      final sub = cubit.stream.listen(states.add);
      addTearDown(sub.cancel);

      await cubit.setValue(42);

      expect(cubit.currentValue, 42);
      expect(states, hasLength(1));
      expect((states.single as DeviceOutputStateUpdate).value, 42);
      verify(() => feature.runOutput(any())).called(1);
      expect(printer.records, isEmpty);
      expect(errorNotifierCubit.state, isA<ErrorNotifierInitialState>());
    });

    test(
      'reverts to last confirmed value and notifies error on runOutput failure',
      () async {
        final feature = _makeFeature(type: OutputType.vibrate);
        var callCount = 0;
        when(() => feature.runOutput(any())).thenAnswer((_) async {
          callCount++;
          if (callCount == 2) {
            throw Exception('device disconnected');
          }
        });

        final cubit = ValueOutputCubit(feature, OutputType.vibrate);
        addTearDown(cubit.close);

        await cubit.setValue(25);
        expect(cubit.currentValue, 25);

        final states = <DeviceOutputState>[];
        final sub = cubit.stream.listen(states.add);
        addTearDown(sub.cancel);

        await cubit.setValue(80);
        await pumpEventQueue();

        expect(cubit.currentValue, 25);
        expect(
          states.map((s) => (s as DeviceOutputStateUpdate).value).toList(),
          [80, 25],
        );
        expect(printer.records, hasLength(1));
        expect(printer.records.single.level, LogLevel.error);
        expect(printer.records.single.message, contains('device disconnected'));
        expect(errorNotifierCubit.state, isA<ErrorNotifierTriggerState>());
      },
    );

    test('handles ButtplugClientException from sendMessageExpectOk', () async {
      final feature = _makeFeature(type: OutputType.vibrate);
      when(() => feature.runOutput(any())).thenAnswer(
        (_) async => throw ButtplugClientException('device disconnected'),
      );

      final cubit = ValueOutputCubit(feature, OutputType.vibrate);
      addTearDown(cubit.close);

      await cubit.setValue(42);
      await pumpEventQueue();

      expect(cubit.currentValue, 0);
      expect(printer.records, hasLength(1));
      expect(printer.records.single.message, contains('device disconnected'));
      expect(errorNotifierCubit.state, isA<ErrorNotifierTriggerState>());
    });

    test(
      'does not revert when superseded by a newer successful command',
      () async {
        final feature = _makeFeature(type: OutputType.vibrate);
        final firstCompleter = Completer<void>();
        final secondCompleter = Completer<void>();
        var callCount = 0;
        when(() => feature.runOutput(any())).thenAnswer((_) {
          callCount++;
          return callCount == 1
              ? firstCompleter.future
              : secondCompleter.future;
        });

        final cubit = ValueOutputCubit(feature, OutputType.vibrate);
        addTearDown(cubit.close);

        final firstFuture = cubit.setValue(30);
        final secondFuture = cubit.setValue(70);

        secondCompleter.complete();
        await secondFuture;

        firstCompleter.completeError(Exception('stale failure'));
        await firstFuture;

        expect(cubit.currentValue, 70);
        expect(printer.records, hasLength(1));
        expect(printer.records.single.level, LogLevel.error);
      },
    );

    test(
      'reverts to last confirmed value when overlapping commands both fail',
      () async {
        final feature = _makeFeature(type: OutputType.vibrate);
        final firstCompleter = Completer<void>();
        final secondCompleter = Completer<void>();
        var callCount = 0;
        when(() => feature.runOutput(any())).thenAnswer((_) {
          callCount++;
          return callCount == 1
              ? firstCompleter.future
              : secondCompleter.future;
        });

        final cubit = ValueOutputCubit(feature, OutputType.vibrate);
        addTearDown(cubit.close);

        final firstFuture = cubit.setValue(30);
        final secondFuture = cubit.setValue(70);

        firstCompleter.completeError(Exception('first failed'));
        await firstFuture;
        expect(cubit.currentValue, 70);

        secondCompleter.completeError(Exception('second failed'));
        await secondFuture;
        expect(cubit.currentValue, 0);
      },
    );

    test('reconciles a late success after an earlier failure', () async {
      final feature = _makeFeature(type: OutputType.vibrate);
      final firstCompleter = Completer<void>();
      final secondCompleter = Completer<void>();
      var callCount = 0;
      when(() => feature.runOutput(any())).thenAnswer((_) {
        callCount++;
        return callCount == 1 ? firstCompleter.future : secondCompleter.future;
      });

      final cubit = ValueOutputCubit(feature, OutputType.vibrate);
      addTearDown(cubit.close);

      final firstFuture = cubit.setValue(80);
      final secondFuture = cubit.setValue(0);

      secondCompleter.completeError(Exception('latest failure'));
      await secondFuture;
      expect(cubit.currentValue, 0);

      firstCompleter.complete();
      await firstFuture;

      expect(cubit.currentValue, 80);
      expect(printer.records, hasLength(1));
    });

    test(
      'does not throw when closed before a failing command completes',
      () async {
        final feature = _makeFeature(type: OutputType.vibrate);
        final completer = Completer<void>();
        when(
          () => feature.runOutput(any()),
        ).thenAnswer((_) => completer.future);

        final cubit = ValueOutputCubit(feature, OutputType.vibrate);
        final future = cubit.setValue(50);

        await cubit.close();
        completer.completeError(Exception('closed mid-flight'));
        await future;

        expect(printer.records, hasLength(1));
        expect(printer.records.single.level, LogLevel.error);
      },
    );
  });

  group('PositionWithDurationOutputCubit', () {
    test('setPosition succeeds and retains updated min/max', () async {
      final feature = _makeFeature(
        type: OutputType.hwPositionWithDuration,
        maxSteps: 100,
      );
      when(() => feature.runOutput(any())).thenAnswer((_) async {});

      final cubit = PositionWithDurationOutputCubit(feature);
      addTearDown(cubit.close);

      await cubit.setPosition(10, 90);

      expect(cubit.currentMin, 10);
      expect(cubit.currentMax, 90);
      expect(printer.records, isEmpty);
    });

    test(
      'setPosition reverts to last confirmed min/max and notifies error on failure',
      () async {
        final feature = _makeFeature(
          type: OutputType.hwPositionWithDuration,
          maxSteps: 100,
        );
        var callCount = 0;
        when(() => feature.runOutput(any())).thenAnswer((_) async {
          callCount++;
          if (callCount == 2) {
            throw Exception('position rejected');
          }
        });

        final cubit = PositionWithDurationOutputCubit(feature);
        addTearDown(cubit.close);

        await cubit.setPosition(15, 85);
        expect(cubit.currentMin, 15);
        expect(cubit.currentMax, 85);

        final states = <DeviceOutputState>[];
        final sub = cubit.stream.listen(states.add);
        addTearDown(sub.cancel);

        await cubit.setPosition(40, 60);
        await pumpEventQueue();

        expect(cubit.currentMin, 15);
        expect(cubit.currentMax, 85);
        expect(states, hasLength(2));
        expect(printer.records, hasLength(1));
        expect(printer.records.single.level, LogLevel.error);
        expect(errorNotifierCubit.state, isA<ErrorNotifierTriggerState>());
      },
    );

    test(
      'setPosition does not revert when superseded by a newer setPosition',
      () async {
        final feature = _makeFeature(
          type: OutputType.hwPositionWithDuration,
          maxSteps: 100,
        );
        final firstCompleter = Completer<void>();
        final secondCompleter = Completer<void>();
        var callCount = 0;
        when(() => feature.runOutput(any())).thenAnswer((_) {
          callCount++;
          return callCount == 1
              ? firstCompleter.future
              : secondCompleter.future;
        });

        final cubit = PositionWithDurationOutputCubit(feature);
        addTearDown(cubit.close);

        final firstFuture = cubit.setPosition(10, 50);
        final secondFuture = cubit.setPosition(20, 80);

        secondCompleter.complete();
        await secondFuture;

        firstCompleter.completeError(Exception('stale position error'));
        await firstFuture;

        expect(cubit.currentMin, 20);
        expect(cubit.currentMax, 80);
      },
    );

    test('reconciles late position success after an earlier failure', () async {
      final feature = _makeFeature(
        type: OutputType.hwPositionWithDuration,
        maxSteps: 100,
      );
      final firstCompleter = Completer<void>();
      final secondCompleter = Completer<void>();
      var callCount = 0;
      when(() => feature.runOutput(any())).thenAnswer((_) {
        callCount++;
        return callCount == 1 ? firstCompleter.future : secondCompleter.future;
      });

      final cubit = PositionWithDurationOutputCubit(feature);
      addTearDown(cubit.close);

      final firstFuture = cubit.setPosition(80, 100);
      final secondFuture = cubit.setPosition(0, 20);

      secondCompleter.completeError(Exception('latest position failure'));
      await secondFuture;
      expect(cubit.currentMin, 0);
      expect(cubit.currentMax, 100);

      firstCompleter.complete();
      await firstFuture;

      expect(cubit.currentMin, 80);
      expect(cubit.currentMax, 100);
    });

    test('reconciles late duration success after an earlier failure', () async {
      final feature = _makeFeature(
        type: OutputType.hwPositionWithDuration,
        maxSteps: 100,
      );
      final firstCompleter = Completer<void>();
      final secondCompleter = Completer<void>();
      var callCount = 0;
      when(() => feature.runOutput(any())).thenAnswer((_) {
        callCount++;
        return callCount == 1 ? firstCompleter.future : secondCompleter.future;
      });

      final cubit = PositionWithDurationOutputCubit(feature);
      addTearDown(cubit.close);

      final firstFuture = cubit.duration(1200);
      final secondFuture = cubit.duration(0);

      secondCompleter.completeError(Exception('latest duration failure'));
      await secondFuture;
      expect(cubit.currentDuration, 3000);

      firstCompleter.complete();
      await firstFuture;

      expect(cubit.currentDuration, 1200);
    });

    test('duration succeeds and retains updated duration', () async {
      final feature = _makeFeature(
        type: OutputType.hwPositionWithDuration,
        maxSteps: 100,
      );
      when(() => feature.runOutput(any())).thenAnswer((_) async {});

      final cubit = PositionWithDurationOutputCubit(feature);
      addTearDown(cubit.close);

      await cubit.duration(1200);

      expect(cubit.currentDuration, 1200);
      expect(printer.records, isEmpty);
    });

    test(
      'duration reverts to last confirmed duration and notifies error on failure',
      () async {
        final feature = _makeFeature(
          type: OutputType.hwPositionWithDuration,
          maxSteps: 100,
        );
        var callCount = 0;
        when(() => feature.runOutput(any())).thenAnswer((_) async {
          callCount++;
          if (callCount == 2) {
            throw Exception('duration rejected');
          }
        });

        final cubit = PositionWithDurationOutputCubit(feature);
        addTearDown(cubit.close);

        await cubit.duration(1500);
        expect(cubit.currentDuration, 1500);

        final states = <DeviceOutputState>[];
        final sub = cubit.stream.listen(states.add);
        addTearDown(sub.cancel);

        await cubit.duration(500);
        await pumpEventQueue();

        expect(cubit.currentDuration, 1500);
        expect(states, hasLength(2));
        expect(printer.records, hasLength(1));
        expect(printer.records.single.level, LogLevel.error);
        expect(errorNotifierCubit.state, isA<ErrorNotifierTriggerState>());
      },
    );

    test(
      'runOscillation stops cleanly and reports error when runOutput fails',
      () async {
        final feature = _makeFeature(
          type: OutputType.hwPositionWithDuration,
          maxSteps: 100,
        );
        var callCount = 0;
        when(() => feature.runOutput(any())).thenAnswer((_) async {
          callCount++;
          if (callCount == 2) {
            throw Exception('oscillation failure');
          }
        });

        final cubit = PositionWithDurationOutputCubit(
          feature,
          delay: (_) async {},
        );
        addTearDown(cubit.close);

        final states = <DeviceOutputState>[];
        final sub = cubit.stream.listen(states.add);
        addTearDown(sub.cancel);

        cubit.toggleRunning();
        await pumpEventQueue();

        expect(callCount, 2);
        expect(cubit.running, isFalse);
        // One state emitted when starting, one when stopping on error.
        expect(states, hasLength(2));
        expect(printer.records, hasLength(1));
        expect(printer.records.single.level, LogLevel.error);
        expect(printer.records.single.message, contains('oscillation failure'));
        expect(errorNotifierCubit.state, isA<ErrorNotifierTriggerState>());
      },
    );

    test('toggleRunning stops oscillation cleanly when toggled off', () async {
      final feature = _makeFeature(
        type: OutputType.hwPositionWithDuration,
        maxSteps: 100,
      );
      final delayCompleter = Completer<void>();
      var callCount = 0;
      when(() => feature.runOutput(any())).thenAnswer((_) async {
        callCount++;
      });

      final cubit = PositionWithDurationOutputCubit(
        feature,
        delay: (_) => delayCompleter.future,
      );
      addTearDown(cubit.close);

      cubit.toggleRunning();
      await pumpEventQueue();
      expect(cubit.running, isTrue);
      expect(callCount, 1);

      cubit.toggleRunning();
      expect(cubit.running, isFalse);

      delayCompleter.complete();
      await pumpEventQueue();
      expect(callCount, 1);
      expect(printer.records, isEmpty);
    });

    test('closing cubit stops an active oscillation loop', () async {
      final feature = _makeFeature(
        type: OutputType.hwPositionWithDuration,
        maxSteps: 100,
      );
      final delayCompleter = Completer<void>();
      var callCount = 0;
      when(() => feature.runOutput(any())).thenAnswer((_) async {
        callCount++;
      });

      final cubit = PositionWithDurationOutputCubit(
        feature,
        delay: (_) => delayCompleter.future,
      );

      cubit.toggleRunning();
      await pumpEventQueue();
      expect(callCount, 1);

      await cubit.close();
      expect(cubit.running, isFalse);

      delayCompleter.complete();
      await pumpEventQueue();
      expect(callCount, 1);
      expect(printer.records, isEmpty);
    });
  });
}
