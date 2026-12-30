import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/bloc/configuration/intiface_configuration_cubit.dart';
import 'package:intiface_central/bloc/util/gui_settings_cubit.dart';
import 'package:intiface_central/intiface_central_app.dart';
import 'package:intiface_central/util/intiface_util.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

class MockWindow extends Mock implements Window {
  @override
  String get title => '';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Window maximize state persistence and restore', () {
    late Directory tempDir;
    late GuiSettingsCubit guiSettingsCubit;
    late IntifaceConfigurationCubit configCubit;
    late MockWindow mockWindow;
    late IntifaceCentralApp app;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('intiface_window_test_');
      await IntifacePaths.initForTest(tempDir);
      SharedPreferences.setMockInitialValues({});

      mockWindow = MockWindow();
      when(() => mockWindow.isMaximized).thenReturn(false);
      when(() => mockWindow.bounds).thenReturn(const Rect.fromLTWH(100, 120, 900, 700).toNative());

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

      guiSettingsCubit = await GuiSettingsCubit.create();
      configCubit = await IntifaceConfigurationCubit.create();
      app = IntifaceCentralApp.forTest(
        guiSettingsCubit: guiSettingsCubit,
        configCubit: configCubit,
        window: mockWindow,
      );
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', null);
      await guiSettingsCubit.close();
      await configCubit.close();
      await tempDir.delete(recursive: true);
    });

    test('WindowMaximizedEvent persists windowMaximized = true', () {
      expect(configCubit.windowMaximized, false);
      app.handleWindowEvent(const WindowMaximizedEvent(windowId: 1));
      expect(configCubit.windowMaximized, true);
    });

    test('WindowRestoredEvent persists windowMaximized = false and updates bounds', () {
      configCubit.windowMaximized = true;
      when(() => mockWindow.isMaximized).thenReturn(false);
      when(() => mockWindow.bounds).thenReturn(const Rect.fromLTWH(250, 180, 1024, 768).toNative());

      app.handleWindowEvent(const WindowRestoredEvent(windowId: 1));

      expect(configCubit.windowMaximized, false);
      expect(guiSettingsCubit.getWindowPosition(), const Offset(250, 180));
      expect(guiSettingsCubit.getWindowSize(), const Size(1024, 768));
    });

    test('WindowResizedEvent and WindowMovedEvent save bounds when not maximized', () {
      when(() => mockWindow.isMaximized).thenReturn(false);

      app.handleWindowEvent(WindowMovedEvent(windowId: 1, newPosition: const Offset(150, 200).toNative()));
      app.handleWindowEvent(WindowResizedEvent(windowId: 1, newSize: const Size(1100, 820).toNative()));

      expect(guiSettingsCubit.getWindowPosition(), const Offset(150, 200));
      expect(guiSettingsCubit.getWindowSize(), const Size(1100, 820));
    });

    test('WindowResizedEvent and WindowMovedEvent do not overwrite bounds while maximized', () {
      guiSettingsCubit.setWindowPosition(const Offset(100, 120));
      guiSettingsCubit.setWindowSize(const Size(900, 700));
      when(() => mockWindow.isMaximized).thenReturn(true);

      app.handleWindowEvent(WindowMovedEvent(windowId: 1, newPosition: Offset.zero.toNative()));
      app.handleWindowEvent(WindowResizedEvent(windowId: 1, newSize: const Size(2560, 1440).toNative()));

      expect(guiSettingsCubit.getWindowPosition(), const Offset(100, 120));
      expect(guiSettingsCubit.getWindowSize(), const Size(900, 700));
    });

    test('showWindowWithRestoredState maximizes when restoreWindowLocation and windowMaximized are true', () {
      configCubit.restoreWindowLocation = true;
      configCubit.windowMaximized = true;

      app.showWindowWithRestoredState(configCubit);

      verifyInOrder([
        () => mockWindow.show(),
        () => mockWindow.maximize(),
        () => mockWindow.focus(),
      ]);
    });

    test('showWindowWithRestoredState does not maximize when windowMaximized is false', () {
      configCubit.restoreWindowLocation = true;
      configCubit.windowMaximized = false;

      app.showWindowWithRestoredState(configCubit);

      verifyInOrder([
        () => mockWindow.show(),
        () => mockWindow.focus(),
      ]);
      verifyNever(() => mockWindow.maximize());
    });

    test('showWindowWithRestoredState does not maximize when restoreWindowLocation is false', () {
      configCubit.restoreWindowLocation = false;
      configCubit.windowMaximized = true;

      app.showWindowWithRestoredState(configCubit);

      verifyInOrder([
        () => mockWindow.show(),
        () => mockWindow.focus(),
      ]);
      verifyNever(() => mockWindow.maximize());
    });
  });
}
