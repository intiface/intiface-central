import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/util/repeat_event_limiter.dart';
import 'package:intiface_central/util/sentry_event_processor.dart';
import 'package:loggy/loggy.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingPrinter extends LoggyPrinter {
  final records = <LogRecord>[];

  @override
  void onLog(LogRecord record) => records.add(record);
}

SentryEvent failure(
  String value, {
  String type = 'StateError',
  String mechanism = 'FlutterError',
  String? manual,
}) => SentryEvent(
  tags: {'ManualLogSubmit': ?manual},
  exceptions: [
    SentryException(
      type: type,
      value: value,
      mechanism: Mechanism(type: mechanism),
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const window = Duration(minutes: 5);
  const epsilon = Duration(microseconds: 1);
  late Duration now;
  late SharedPreferences prefs;
  late SentryOptions options;
  final processors = <bool Function(SentryEvent, {Hint? hint})>[];
  Future<SentryEvent?> send(SentryEvent event) async =>
      options.beforeSend!(event, Hint());

  test('only initialises the platform SDK with consent', () async {
    final modes = <String>[];
    Future<void> start() => initializeReporting(
      prefs,
      '1.0',
      processors,
      startFlutter: (_) async {
        modes.add('flutter');
      },
      startDart: (_) async {
        modes.add('dart');
      },
    );
    await prefs.remove('crashReporting2');
    await start();
    await prefs.setBool('crashReporting2', true);
    await start();
    await prefs.setBool('crashReporting2', false);
    await start();
    expect(modes, ['dart', 'flutter', 'dart']);
  });

  setUp(() async {
    now = Duration.zero;
    processors.clear();
    SharedPreferences.setMockInitialValues({'crashReporting2': true});
    prefs = await SharedPreferences.getInstance();
    options = SentryOptions();
    configureSentryEvents(options, prefs, processors, now: () => now);
  });

  test('paint loop cooldown and allowed follow-up metadata', () async {
    SentryEvent paint() =>
        failure('Bad state: No element')..culprit = 'Slider.paint';
    expect((await send(paint()))!.contexts['repeat_suppression'], isNull);
    now = window - epsilon;
    expect(await send(paint()), isNull);
    expect(
      await send(failure('Cannot emit new states after calling close')),
      isNotNull,
    );
    now = window;
    final next = paint();
    expect(await send(next), same(next));
    expect(next.contexts['repeat_suppression'], {
      'source': 'dart',
      'window_seconds': 300,
      'suppressed': 1,
      'cooldown_drops': 1,
      'global_drops': 0,
    });
    now += window;
    expect((await send(paint()))!.contexts['repeat_suppression'], isNull);
  });

  test(
    'global budget expires individual timestamps and counts eligible drops only',
    () {
      final limiter = RepeatEventLimiter(now: () => now);
      expect(limiter.check('first').reason, isNull);
      now = epsilon;
      for (var i = 1; i < 20; i++) {
        expect(limiter.check('$i').reason, isNull);
      }
      now = window - epsilon;
      expect(limiter.check('first').reason, RepeatDropReason.cooldown);
      expect(limiter.check('21').reason, RepeatDropReason.globalBudget);
      expect(limiter.check('21').globalDrops, 2);
      now = window;
      expect(limiter.check('21'), (
        key: '21',
        reason: null,
        cooldownDrops: 0,
        globalDrops: 2,
      ));
      expect(limiter.check('first').reason, RepeatDropReason.globalBudget);
      now += epsilon;
      expect(limiter.check('first'), (
        key: 'first',
        reason: null,
        cooldownDrops: 1,
        globalDrops: 1,
      ));
    },
  );

  test(
    'capacity eviction keeps active cooldowns and most recent suppressed counts',
    () {
      final limiter = RepeatEventLimiter(now: () => now);
      for (var i = 0; i < 300; i++) {
        expect(
          limiter.check('$i').reason,
          i < 20 ? null : RepeatDropReason.globalBudget,
        );
      }
      expect(limiter.retainedSignatures, 256);
      expect(limiter.check('0').reason, RepeatDropReason.cooldown);
      now = window;
      expect(limiter.check('20').globalDrops, 0);
      expect(limiter.check('299').globalDrops, 1);
    },
  );

  test(
    'startup filesystem error and runtime consent use one live callback',
    () async {
      SentryEvent startup() =>
          failure('errno = 13', type: 'FileSystemException');
      expect(await send(startup()), isNotNull);
      expect(await send(startup()), isNull);
      await prefs.remove('crashReporting2');
      for (final tag in [null, '', 'false', 'True', '1']) {
        expect(await send(failure('new', manual: tag)), isNull);
      }
      expect(await send(failure('new', manual: 'true')), isNotNull);
      await prefs.setBool('crashReporting2', true);
      expect(await send(failure('new')), isNotNull);
      await prefs.setBool('crashReporting2', false);
      expect(await send(failure('different')), isNull);
      expect(
        await send(
          SentryEvent(
            tags: {'ManualLogSubmit': 'true'},
            message: SentryMessage('logs'),
          ),
        ),
        isNotNull,
      );
    },
  );

  test(
    'manual, app hangs and messages bypass limits but still run processors',
    () async {
      processors.add((event, {hint}) {
        event.tags = {...?event.tags, 'processed': 'true'};
        return true;
      });
      for (var i = 0; i < 22; i++) {
        for (final event in [
          failure('x', manual: 'true'),
          failure('x', mechanism: 'AppHang'),
          failure('x', type: 'App Hang'),
          SentryEvent(message: SentryMessage('message')),
        ]) {
          expect((await send(event))?.tags?['processed'], 'true');
        }
      }
      for (var i = 0; i < 20; i++) {
        expect(await send(failure('$i')), isNotNull);
      }
      expect(await send(failure('21')), isNull);
      expect(await send(failure('21', manual: 'true')), isNotNull);
      expect(await send(failure('21', mechanism: 'AppHang')), isNotNull);
    },
  );

  test(
    'normalization ignores volatile IDs but retains semantic differences',
    () async {
      expect(
        await send(
          failure('0x123456789abc 01234567-1234-4567-9876-123456789abc'),
        ),
        isNotNull,
      );
      expect(
        await send(
          failure('0x123456789def 01234567-1234-4567-9876-123456789def'),
        ),
        isNull,
      );
      for (final value in [
        'EmptyHost',
        'InvalidIpv4Address',
        'index 1',
        'index 2',
        '0x80070001',
        '0x80070002',
        'errno 2',
        'errno 13',
      ]) {
        expect(await send(failure(value)), isNotNull);
      }
    },
  );

  test('logs Sentry event ID when allowed and omits when dropped', () async {
    final printer = _RecordingPrinter();
    Loggy.initLoggy(logPrinter: printer);
    addTearDown(() => Loggy.initLoggy(logPrinter: const DefaultPrinter()));

    final allowedEvents = [
      failure('crash'),
      failure('manual', manual: 'true'),
      failure('hang', mechanism: 'AppHang'),
      SentryEvent(message: SentryMessage('msg')),
    ];
    for (final event in allowedEvents) {
      printer.records.clear();
      expect(await send(event), same(event));
      expect(printer.records, hasLength(1));
      expect(printer.records.single.level, LogLevel.info);
      expect(
        printer.records.single.message,
        contains(event.eventId.toString()),
      );
    }

    // Dropped by repeat limiter cooldown
    printer.records.clear();
    expect(await send(failure('crash')), isNull);
    expect(printer.records, isEmpty);

    // Dropped by processor
    processors.add((event, {hint}) => false);
    printer.records.clear();
    expect(await send(failure('blocked by processor')), isNull);
    expect(printer.records, isEmpty);
    processors.clear();

    // Dropped by disabled consent
    await prefs.setBool('crashReporting2', false);
    printer.records.clear();
    expect(await send(failure('no consent')), isNull);
    expect(printer.records, isEmpty);
  });
}
