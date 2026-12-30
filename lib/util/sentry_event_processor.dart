import 'dart:convert';

import 'package:loggy/loggy.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'repeat_event_limiter.dart';

final _uuid = RegExp(
  r'\b[\da-f]{8}-(?:[\da-f]{4}-){3}[\da-f]{12}\b',
  caseSensitive: false,
);
// Leave eight-digit HRESULTs and other short hexadecimal codes intact.
final _address = RegExp(r'\b0x[\da-f]{10,16}\b', caseSensitive: false);
final _appHang = RegExp(r'^app[ _-]?hang$', caseSensitive: false);

String _signature(SentryEvent event, SentryException exception) {
  final frame = exception.stackTrace?.frames.reversed
      .where(
        (frame) =>
            frame.inApp == true &&
            (frame.function != null || frame.fileName != null),
      )
      .firstOrNull;
  return jsonEncode([
    exception.mechanism?.type ?? event.logger,
    exception.type,
    exception.value ?? event.message?.formatted,
    event.culprit,
    frame?.function,
    frame?.fileName,
  ]).replaceAll(_uuid, '<uuid>').replaceAll(_address, '<address>');
}

Future<void> initializeReporting(
  SharedPreferences preferences,
  String version,
  List<bool Function(SentryEvent, {Hint? hint})> processors, {
  Future<void> Function(void Function(SentryOptions)) startFlutter =
      SentryFlutter.init,
  Future<void> Function(void Function(SentryOptions)) startDart = Sentry.init,
}) async {
  void configure(SentryOptions options) {
    options.dsn = const String.fromEnvironment('SENTRY_DSN');
    options.release = 'intiface_central@$version';
    options.tracesSampleRate = 0.0;
    configureSentryEvents(options, preferences, processors);
  }

  // The platform SDK sends native crashes independently of Dart's beforeSend.
  // Keep only the Dart transport for explicit log submissions without consent.
  if (preferences.get('crashReporting2') == true) {
    await startFlutter(configure);
  } else {
    await startDart(configure);
  }
}

void configureSentryEvents(
  SentryOptions options,
  SharedPreferences preferences,
  List<bool Function(SentryEvent, {Hint? hint})> processors, {
  Duration Function()? now,
}) {
  final limiter = RepeatEventLimiter(now: now);

  SentryEvent? filterEvent(SentryEvent event, Hint hint) {
    final manual = event.tags?['ManualLogSubmit'] == 'true';
    // The configuration cubit updates this same in-memory cache synchronously.
    if (!manual && preferences.get('crashReporting2') != true) return null;
    for (final process in processors) {
      if (!process(event, hint: hint)) return null;
    }
    final exceptions = event.exceptions;
    if (manual || exceptions == null || exceptions.isEmpty) return event;
    if (exceptions.any(
      (e) =>
          _appHang.hasMatch(e.mechanism?.type ?? '') ||
          _appHang.hasMatch(e.type ?? ''),
    )) {
      return event;
    }
    final decision = limiter.check(_signature(event, exceptions.last));
    if (decision.reason != null) return null;
    final suppressed = decision.cooldownDrops + decision.globalDrops;
    if (suppressed > 0) {
      event.contexts['repeat_suppression'] = {
        'source': 'dart',
        'window_seconds': RepeatEventLimiter.window.inSeconds,
        'suppressed': suppressed,
        'cooldown_drops': decision.cooldownDrops,
        'global_drops': decision.globalDrops,
      };
    }
    return event;
  }

  options.beforeSend = (event, hint) {
    final filtered = filterEvent(event, hint);
    if (filtered != null) {
      logInfo(
        'Sentry event submitted (ID: ${filtered.eventId}). Include this ID when reporting an issue.',
      );
    }
    return filtered;
  };
}
