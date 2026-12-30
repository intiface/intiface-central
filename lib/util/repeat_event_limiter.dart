import 'dart:collection';

enum RepeatDropReason { cooldown, globalBudget }

typedef RepeatDecision = ({
  String key,
  RepeatDropReason? reason,
  int cooldownDrops,
  int globalDrops,
});

class _Signature {
  Duration? lastAllowed;
  int cooldownDrops = 0;
  int globalDrops = 0;
}

class RepeatEventLimiter {
  static const window = Duration(minutes: 5);
  static const budget = 20;
  static const capacity = 256;

  final Duration Function() _now;
  final _allowed = Queue<Duration>();
  final _signatures = <String, _Signature>{};

  RepeatEventLimiter({Duration Function()? now})
    : _now = now ?? _monotonicClock();

  static Duration Function() _monotonicClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  int get retainedSignatures => _signatures.length;

  RepeatDecision check(String key) {
    final now = _now();
    final signature = _signatures.remove(key) ?? _Signature();
    if (_signatures.length == capacity) {
      // At most budget records can be cooling down. Keep those even under unique-key floods.
      final oldest = _signatures.keys.firstWhere((key) {
        final last = _signatures[key]!.lastAllowed;
        return last == null || now - last >= window;
      });
      _signatures.remove(oldest);
    }
    _signatures[key] = signature;

    RepeatDecision decision(RepeatDropReason? reason) => (
      key: key,
      reason: reason,
      cooldownDrops: signature.cooldownDrops,
      globalDrops: signature.globalDrops,
    );

    final last = signature.lastAllowed;
    if (last != null && now - last < window) {
      signature.cooldownDrops++;
      return decision(RepeatDropReason.cooldown);
    }
    while (_allowed.isNotEmpty && now - _allowed.first >= window) {
      _allowed.removeFirst();
    }
    if (_allowed.length >= budget) {
      signature.globalDrops++;
      return decision(RepeatDropReason.globalBudget);
    }
    _allowed.addLast(now);
    signature.lastAllowed = now;
    final result = decision(null);
    signature.cooldownDrops = 0;
    signature.globalDrops = 0;
    return result;
  }
}
