import 'dart:convert';
import 'dart:io';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:buttplug/buttplug.dart';
import 'package:buttplug/messages/messages.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:intiface_central/bloc/engine/engine_messages.dart';
import 'package:intiface_central/bloc/engine/engine_repository.dart';
import 'package:intiface_central/src/rust/api/device_config.dart';
import 'package:intiface_central/src/rust/api/runtime.dart';
import 'package:loggy/loggy.dart';

abstract class EngineControlState {}

class EngineStartingState extends EngineControlState {}

class EngineStartedState extends EngineControlState {}

class EngineServerCreatedState extends EngineControlState {
  final EngineServerCreated? service;

  EngineServerCreatedState([this.service]);
}

class EngineStoppedState extends EngineControlState {}

class ClientConnectingState extends EngineControlState {}

class ClientConnectedState extends EngineControlState {
  final String clientName;
  ClientConnectedState(this.clientName);
}

class ClientDisconnectedState extends EngineControlState {}

class DeviceConnectedState extends EngineControlState {
  final String name;
  final String? displayName;
  final int index;
  final ExposedUserDeviceIdentifier identifier;
  final bool needsKeepalive;

  DeviceConnectedState(
    this.name,
    this.displayName,
    this.index,
    this.identifier, {
    this.needsKeepalive = false,
  });
}

class DeviceDisconnectedState extends EngineControlState {
  final int index;
  DeviceDisconnectedState(this.index);
}

class ButtplugServerMessageState extends EngineControlState {
  final ButtplugServerMessage message;
  ButtplugServerMessageState(this.message);
}

class ProviderLogMessageState extends EngineControlState {
  final EngineProviderLog message;
  ProviderLogMessageState(this.message);
}

class EnginePortInUseState extends EngineControlState {
  final String error;
  final int? port;
  final String? address;

  EnginePortInUseState(this.error, {this.port, this.address});
}

class EngineErrorState extends EngineControlState {
  final String error;

  EngineErrorState(this.error);
}

class EngineControlEvent {}

class EngineControlEventStart extends EngineControlEvent {
  final EngineOptionsExternal options;

  EngineControlEventStart({required this.options});
}

class EngineControlEventStop extends EngineControlEvent {}

class EngineControlEventBackdoorMessage extends EngineControlEvent {
  final String message;
  EngineControlEventBackdoorMessage(this.message);
}

class EngineDevice {
  final int index;
  final String name;
  final ExposedUserDeviceIdentifier identifier;
  final bool needsKeepalive;

  const EngineDevice(
    this.index,
    this.name,
    this.identifier, {
    this.needsKeepalive = false,
  });
}

class EngineControlBloc extends Bloc<EngineControlEvent, EngineControlState> {
  final EngineRepository _repo;
  final Map<int, EngineDevice> _devices = {};
  int _keepaliveDeviceCount = 0;

  bool get anyDeviceNeedsKeepalive => _keepaliveDeviceCount > 0;

  void _updateWakelockIfNeeded(bool previouslyNeeded) {
    if (!Platform.isAndroid) return;
    if (anyDeviceNeedsKeepalive == previouslyNeeded) return;
    FlutterForegroundTask.updateService(
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: anyDeviceNeedsKeepalive,
        allowWifiLock: true,
        allowAutoRestart: false,
      ),
    );
  }

  // HACK We have the engine control bloc representing too many things right now, as it handles both the engine control
  // and messages about the engine sessions. This should be divided out into a EngineControlBloc that handles engine
  // started/stopped/etc, and an EngineSessionBloc that handles events while the engine is running. However, that's a
  // good bit of refactoring and I just want to get foregrounding out, so for now we're doing this the gross way.
  bool get isRunning => state is! EngineStoppedState;

  EngineControlBloc(this._repo) : super(EngineStoppedState()) {
    on<EngineControlEventStart>((event, emit) async {
      logInfo("EngineControlEventStart: currentState=${state.runtimeType}");
      logInfo("Trying to start engine...");
      try {
        await _repo.start(options: event.options);
      } catch (e) {
        logError("Failed to start engine repo: $e");
        emit(EngineStoppedState());
        return;
      }
      emit(EngineStartingState());
      await emit.forEach(
        _repo.messageStream,
        onData: (EngineOutput message) {
          if (message.engineMessage != null) {
            var engineMessage = message.engineMessage!;
            if (engineMessage.engineStarted != null) {
              // Query for message version.
              logDebug("Got engine started, sending message version request");
              emit(EngineStartedState());
              emit(ClientDisconnectedState());
              var msg = IntifaceMessage();
              msg.requestEngineVersion = RequestEngineVersion();
              _repo.send(jsonEncode(msg));
              return state;
            }
            if (engineMessage.engineServerCreated != null) {
              return EngineServerCreatedState(
                engineMessage.engineServerCreated,
              );
            }
            if (engineMessage.engineProviderLog != null) {
              return ProviderLogMessageState(engineMessage.engineProviderLog!);
            }
            if (engineMessage.engineError != null) {
              var engineError = engineMessage.engineError!;
              var detail = engineError.detail;
              logError("Engine error: ${engineError.error}");
              if (detail?.code == "port_in_use") {
                return EnginePortInUseState(
                  engineError.error,
                  port: detail?.port,
                  address: detail?.address,
                );
              }
              return EngineErrorState(engineError.error);
            }
            if (engineMessage.messageVersion != null) {
              logDebug("Got message version return");
              return state;
            }
            if (engineMessage.clientConnecting != null) {
              return ClientConnectingState();
            }
            if (engineMessage.clientConnected != null) {
              return ClientConnectedState(
                engineMessage.clientConnected!.clientName,
              );
            }
            if (engineMessage.clientDisconnected != null) {
              return ClientDisconnectedState();
            }
            if (engineMessage.deviceConnected != null) {
              var deviceInfo = engineMessage.deviceConnected!;
              _devices[deviceInfo.index] = EngineDevice(
                deviceInfo.index,
                deviceInfo.name,
                deviceInfo.identifier.toExposedUserDeviceIdentifier(),
                needsKeepalive: deviceInfo.needsKeepalive,
              );
              if (deviceInfo.needsKeepalive) {
                var wasPreviouslyNeeded = anyDeviceNeedsKeepalive;
                _keepaliveDeviceCount++;
                _updateWakelockIfNeeded(wasPreviouslyNeeded);
              }
              return DeviceConnectedState(
                deviceInfo.name,
                deviceInfo.displayName,
                deviceInfo.index,
                deviceInfo.identifier.toExposedUserDeviceIdentifier(),
                needsKeepalive: deviceInfo.needsKeepalive,
              );
            }
            if (engineMessage.deviceDisconnected != null) {
              var removedDevice = _devices.remove(
                engineMessage.deviceDisconnected!.index,
              );
              if (removedDevice != null && removedDevice.needsKeepalive) {
                var wasPreviouslyNeeded = anyDeviceNeedsKeepalive;
                _keepaliveDeviceCount--;
                _updateWakelockIfNeeded(wasPreviouslyNeeded);
              }
              return DeviceDisconnectedState(
                engineMessage.deviceDisconnected!.index,
              );
            }
            if (engineMessage.engineStopped != null) {
              logInfo("Received EngineStopped message");
              return state;
            }
          } else if (message.buttplugServerMessage != null) {
            return ButtplugServerMessageState(message.buttplugServerMessage!);
          }
          return state;
        },
      );
      _keepaliveDeviceCount = 0;
      _devices.clear();
      emit(EngineStoppedState());
    }, transformer: droppable());
    on<EngineControlEventBackdoorMessage>((event, emit) async {
      _repo.sendBackdoorMessage(event.message);
    });
    on<EngineControlEventStop>((event, emit) async {
      logInfo("EngineControlEventStop: currentState=${state.runtimeType}");
      if (!isRunning) {
        logInfo("EngineControlEventStop: already stopped, ignoring");
        return;
      }
      try {
        await _repo.stop();
      } on Exception catch (error, stackTrace) {
        logError('Failed to stop engine: $error', error, stackTrace);
        addError(error, stackTrace);
        if (isRunning) emit(EngineErrorState(error.toString()));
        return;
      }
      logInfo("EngineControlEventStop: repo stop complete");
    });
  }

  List<EngineDevice> get devices => _devices.values.toList();
}
