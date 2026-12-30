import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/bloc/configuration/intiface_configuration_cubit.dart';
import 'package:intiface_central/bloc/util/gui_settings_cubit.dart';
import 'package:intiface_central/intiface_central_app.dart';
import 'package:intiface_central/util/intiface_util.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const windowManagerChannel = MethodChannel('window_manager');

  group('Window maximize state persistence and restore', () {
    late Directory tempDir;
    late GuiSettingsCubit guiSettingsCubit;
    late IntifaceConfigurationCubit configCubit;
    late IntifaceCentralApp app;

    late bool isMaximized;
    late Rect currentBounds;
    late List<String> invokedMethods;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('intiface_window_test_');
      await IntifacePaths.initForTest(tempDir);
      SharedPreferences.setMockInitialValues({});

      isMaximized = false;
      currentBounds = const Rect.fromLTWH(100, 120, 900, 700);
      invokedMethods = [];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', (message) async {
            final key = utf8.decode(message!.buffer.asUint8List());
            if (key == 'pubspec.yaml') {
              return ByteData.sublistView(
                utf8.encode(
                  'name: intiface_central\nversion: 3.0.0+1\n'
                  'environment:\n  sdk: ">=3.8.0 <4.0.0"\n',
                ),
              );
            }
            return null;
          });

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(windowManagerChannel, (call) async {
            switch (call.method) {
              case 'isMaximized':
                return isMaximized;
              case 'isMinimized':
                return false;
              case 'getBounds':
                return <String, double>{
                  'x': currentBounds.left,
                  'y': currentBounds.top,
                  'width': currentBounds.width,
                  'height': currentBounds.height,
                };
              case 'show':
              case 'focus':
              case 'maximize':
                invokedMethods.add(call.method);
                return null;
              default:
                return null;
            }
          });

      guiSettingsCubit = await GuiSettingsCubit.create();
      configCubit = await IntifaceConfigurationCubit.create();
      app = IntifaceCentralApp.forTest(
        guiSettingsCubit: guiSettingsCubit,
        configCubit: configCubit,
      );
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(windowManagerChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', null);
      await guiSettingsCubit.close();
      await configCubit.close();
      await tempDir.delete(recursive: true);
    });

    test('onWindowMaximize persists windowMaximized = true', () {
      expect(configCubit.windowMaximized, false);
      app.onWindowMaximize();
      expect(configCubit.windowMaximized, true);
    });

    test('onWindowUnmaximize persists windowMaximized = false and updates bounds', () async {
      configCubit.windowMaximized = true;
      currentBounds = const Rect.fromLTWH(250, 180, 1024, 768);

      app.onWindowUnmaximize();
      await Future<void>.delayed(Duration.zero);

      expect(configCubit.windowMaximized, false);
      expect(guiSettingsCubit.getWindowPosition(), const Offset(250, 180));
      expect(guiSettingsCubit.getWindowSize(), const Size(1024, 768));
    });

    test('onWindowResize and onWindowMove save bounds when not maximized', () async {
      isMaximized = false;
      currentBounds = const Rect.fromLTWH(150, 200, 1100, 820);

      app.onWindowMove();
      app.onWindowResize();
      await Future<void>.delayed(Duration.zero);

      expect(guiSettingsCubit.getWindowPosition(), const Offset(150, 200));
      expect(guiSettingsCubit.getWindowSize(), const Size(1100, 820));
    });

    test('onWindowResize and onWindowMove do not overwrite bounds while maximized', () async {
      guiSettingsCubit.setWindowPosition(const Offset(100, 120));
      guiSettingsCubit.setWindowSize(const Size(900, 700));

      isMaximized = true;
      currentBounds = const Rect.fromLTWH(0, 0, 2560, 1440);

      app.onWindowMove();
      app.onWindowResize();
      await Future<void>.delayed(Duration.zero);

      expect(guiSettingsCubit.getWindowPosition(), const Offset(100, 120));
      expect(guiSettingsCubit.getWindowSize(), const Size(900, 700));
    });

    test('showWindowWithRestoredState maximizes when restoreWindowLocation and windowMaximized are true', () async {
      configCubit.restoreWindowLocation = true;
      configCubit.windowMaximized = true;

      await app.showWindowWithRestoredState(configCubit);

      expect(invokedMethods, ['show', 'maximize', 'focus']);
    });

    test('showWindowWithRestoredState does not maximize when windowMaximized is false', () async {
      configCubit.restoreWindowLocation = true;
      configCubit.windowMaximized = false;

      await app.showWindowWithRestoredState(configCubit);

      expect(invokedMethods, ['show', 'focus']);
    });

    test('showWindowWithRestoredState does not maximize when restoreWindowLocation is false', () async {
      configCubit.restoreWindowLocation = false;
      configCubit.windowMaximized = true;

      await app.showWindowWithRestoredState(configCubit);

      expect(invokedMethods, ['show', 'focus']);
    });
  });
}
