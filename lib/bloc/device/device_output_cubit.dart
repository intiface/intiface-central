import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:buttplug/buttplug.dart' as buttplug_dart;
import 'package:buttplug/client/client_device_feature.dart';
import 'package:buttplug/messages/messages.dart';
import 'package:loggy/loggy.dart';

class DeviceOutputState {}

class DeviceOutputStateInitial extends DeviceOutputState {}

class DeviceOutputStateUpdate extends DeviceOutputState {
  int value;

  DeviceOutputStateUpdate(this.value);
}

abstract class DeviceOutputCubit extends Cubit<DeviceOutputState> {
  final buttplug_dart.ButtplugClientDeviceFeature feature;
  final OutputType type;
  int _currentValue = 0;

  DeviceOutputCubit(this.feature, this.type)
    : super(DeviceOutputStateInitial());

  int get currentValue => _currentValue;
}

class ValueOutputCubit extends DeviceOutputCubit {
  int _lastConfirmedValue = 0;
  int _commandGeneration = 0;
  int _lastConfirmedGeneration = 0;
  bool _latestValuePending = false;

  ValueOutputCubit(super._feature, super._type);

  Future<void> setValue(int value) async {
    if (isClosed) {
      return;
    }
    final generation = ++_commandGeneration;
    _latestValuePending = true;
    _currentValue = value;
    emit(DeviceOutputStateUpdate(_currentValue));
    try {
      await feature.runOutput(
        buttplug_dart.DeviceOutputValueConstructor(type).steps(value),
      );
      if (generation > _lastConfirmedGeneration) {
        _lastConfirmedGeneration = generation;
        _lastConfirmedValue = value;
      }
    } catch (e, st) {
      logError(
        'Failed to set ${type.name} output for ${feature.feature.featureDescription}: $e',
        e,
        st,
      );
    }
    if (generation == _commandGeneration) _latestValuePending = false;
    if (!isClosed &&
        !_latestValuePending &&
        _currentValue != _lastConfirmedValue) {
      _currentValue = _lastConfirmedValue;
      emit(DeviceOutputStateUpdate(_currentValue));
    }
  }
}

class PositionWithDurationOutputCubit extends DeviceOutputCubit {
  double _currentMin = 0;
  double _lastConfirmedMin = 0;
  late double _currentMax;
  late double _lastConfirmedMax;
  double _currentDuration = 3000;
  double _lastConfirmedDuration = 3000;
  int _positionGeneration = 0;
  int _lastConfirmedPositionGeneration = 0;
  int _durationGeneration = 0;
  int _lastConfirmedDurationGeneration = 0;
  int _oscillationGeneration = 0;
  bool _latestPositionPending = false;
  bool _latestDurationPending = false;
  bool _running = false;
  final Future<void> Function(Duration) _delay;

  PositionWithDurationOutputCubit(
    ButtplugClientDeviceFeature feature, {
    Future<void> Function(Duration)? delay,
  }) : _delay = delay ?? Future.delayed,
       super(feature, buttplug_dart.OutputType.hwPositionWithDuration) {
    _currentMax = feature
        .feature
        .output![buttplug_dart.OutputType.hwPositionWithDuration]!
        .value![1]
        .toDouble();
    _lastConfirmedMax = _currentMax;
  }

  Future<void> setPosition(double min, double max) async {
    if (isClosed) {
      return;
    }
    final generation = ++_positionGeneration;
    _latestPositionPending = true;
    _currentMin = min;
    _currentMax = max;
    emit(DeviceOutputStateUpdate(_currentValue));
    try {
      await feature.runOutput(
        buttplug_dart.DeviceOutputPositionWithDurationConstructor().steps(
          _currentValue,
          _currentDuration.toInt(),
        ),
      );
      if (generation > _lastConfirmedPositionGeneration) {
        _lastConfirmedPositionGeneration = generation;
        _lastConfirmedMin = min;
        _lastConfirmedMax = max;
      }
    } catch (e, st) {
      logError(
        'Failed to set position output for ${feature.feature.featureDescription}: $e',
        e,
        st,
      );
    }
    if (generation == _positionGeneration) _latestPositionPending = false;
    if (!isClosed &&
        !_latestPositionPending &&
        (_currentMin != _lastConfirmedMin ||
            _currentMax != _lastConfirmedMax)) {
      _currentMin = _lastConfirmedMin;
      _currentMax = _lastConfirmedMax;
      emit(DeviceOutputStateUpdate(_currentValue));
    }
  }

  Future<void> duration(double duration) async {
    if (isClosed) {
      return;
    }
    final generation = ++_durationGeneration;
    _latestDurationPending = true;
    _currentDuration = duration;
    emit(DeviceOutputStateUpdate(_currentValue));
    try {
      await feature.runOutput(
        buttplug_dart.DeviceOutputPositionWithDurationConstructor().steps(
          _currentValue,
          _currentDuration.toInt(),
        ),
      );
      if (generation > _lastConfirmedDurationGeneration) {
        _lastConfirmedDurationGeneration = generation;
        _lastConfirmedDuration = duration;
      }
    } catch (e, st) {
      logError(
        'Failed to set duration output for ${feature.feature.featureDescription}: $e',
        e,
        st,
      );
    }
    if (generation == _durationGeneration) _latestDurationPending = false;
    if (!isClosed &&
        !_latestDurationPending &&
        _currentDuration != _lastConfirmedDuration) {
      _currentDuration = _lastConfirmedDuration;
      emit(DeviceOutputStateUpdate(_currentValue));
    }
  }

  Future<void> runOscillation() async {
    final generation = ++_oscillationGeneration;
    bool toMin = false;
    while (_running && !isClosed && generation == _oscillationGeneration) {
      final target = toMin ? _currentMin.toInt() : _currentMax.toInt();
      try {
        await feature.runOutput(
          buttplug_dart.DeviceOutputPositionWithDurationConstructor().steps(
            target,
            _currentDuration.toInt(),
          ),
        );
      } catch (e, st) {
        logError(
          'Failed to run oscillation output for ${feature.feature.featureDescription}: $e',
          e,
          st,
        );
        if (generation == _oscillationGeneration) {
          _running = false;
          if (!isClosed) {
            emit(DeviceOutputStateUpdate(_currentValue));
          }
        }
        return;
      }
      toMin = !toMin;
      if (!_running || isClosed || generation != _oscillationGeneration) {
        return;
      }
      await _delay(Duration(milliseconds: _currentDuration.toInt()));
    }
  }

  void toggleRunning() {
    if (isClosed) {
      return;
    }
    if (_running) {
      _running = false;
      _oscillationGeneration++;
      emit(DeviceOutputStateUpdate(_currentValue));
    } else {
      _running = true;
      emit(DeviceOutputStateUpdate(_currentValue));
      unawaited(runOscillation());
    }
  }

  @override
  Future<void> close() {
    _running = false;
    _oscillationGeneration++;
    return super.close();
  }

  bool get running => _running;
  double get currentMin => _currentMin;
  double get currentMax => _currentMax;
  double get currentDuration => _currentDuration;
}
