import 'package:bloc/bloc.dart';
import 'package:buttplug/buttplug.dart';
import 'package:loggy/loggy.dart';

abstract class DeviceInputState {}

class DeviceInputStateInitial extends DeviceInputState {}

class DeviceInputStateUpdate extends DeviceInputState {
  int value;

  DeviceInputStateUpdate(this.value);
}

class DeviceInputReadEvent {}

class DeviceSubscribeSensorEvent {}

class DeviceSubscribeSensorEventSubscribe extends DeviceSubscribeSensorEvent {}

class DeviceSubscribeSensorEventUnsubscribe
    extends DeviceSubscribeSensorEvent {}

abstract class DeviceInputBloc<T> extends Bloc<T, DeviceInputState> {
  final ButtplugClientDeviceFeature _feature;
  final String descriptor;
  final List<List<int>> sensorRange;
  final InputType inputType;
  int _currentData = 0;

  DeviceInputBloc(
    this._feature,
    this.descriptor,
    this.sensorRange,
    this.inputType,
  ) : super(DeviceInputStateInitial());

  int get currentData => _currentData;
}

class InputReadBloc extends DeviceInputBloc<DeviceInputReadEvent> {
  InputReadBloc(
    super.feature,
    super.descriptor,
    super.sensorRange,
    super.inputType,
  ) {
    on<DeviceInputReadEvent>((event, emit) async {
      try {
        final reading = await _feature.readInput(inputType);
        final newData = reading[inputType]?.value;
        if (newData != null && _currentData != newData) {
          _currentData = newData;
          emit(DeviceInputStateUpdate(_currentData));
        }
      } catch (e) {
        logWarning("Error reading input $inputType: $e");
      }
    });
  }
}
