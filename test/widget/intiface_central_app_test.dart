import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/bloc/configuration/intiface_configuration_cubit.dart';
import 'package:intiface_central/bloc/device/device_manager_bloc.dart';
import 'package:intiface_central/bloc/device_configuration/user_device_configuration_cubit.dart';
import 'package:intiface_central/bloc/engine/engine_control_bloc.dart';
import 'package:intiface_central/bloc/update/update_bloc.dart';
import 'package:intiface_central/bloc/util/asset_cubit.dart';
import 'package:intiface_central/bloc/util/error_notifier_cubit.dart';
import 'package:intiface_central/bloc/util/gui_settings_cubit.dart';
import 'package:intiface_central/bloc/util/navigation_cubit.dart';
import 'package:intiface_central/bloc/util/network_info_cubit.dart';
import 'package:intiface_central/intiface_central_app.dart';
import 'package:intiface_central/util/intiface_util.dart';
import 'package:mocktail/mocktail.dart';
import 'package:window_manager/window_manager.dart';

import '../helpers/fake_blocs.dart';
import '../helpers/mocks.dart';

class _MockWindow extends Mock implements Window {
  @override
  String get title => '';
}

void main() {
  group('IntifaceCentralApp initialization error handling', () {
    testWidgets('shows error UI with message and retries on Reload', (
      tester,
    ) async {
      final guiSettingsCubit = MockGuiSettingsCubit();
      final mockWindow = _MockWindow();
      var attempts = 0;
      late Completer<Widget> retryCompleter;

      await tester.pumpWidget(
        IntifaceCentralApp.forTesting(
          guiSettingsCubit: guiSettingsCubit,
          window: mockWindow,
          appBuilder: () {
            attempts++;
            if (attempts == 1) {
              return Future<Widget>.error(
                Exception('Rust library failed to load'),
              );
            }
            retryCompleter = Completer<Widget>();
            return retryCompleter.future;
          },
        ),
      );

      await tester.pumpAndSettle();

      expect(attempts, 1);
      expect(find.byType(Image), findsNothing);
      expect(
        find.text('Failed to initialize Intiface Central'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Rust library failed to load'),
        findsOneWidget,
      );
      expect(find.text('Reload'), findsOneWidget);
      verify(() => mockWindow.show()).called(1);

      await tester.tap(find.text('Reload'));
      await tester.pump();

      expect(attempts, 2);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Failed to initialize Intiface Central'), findsNothing);

      retryCompleter.complete(
        const MaterialApp(home: Scaffold(body: Text('App Initialized'))),
      );
      await tester.pumpAndSettle();

      expect(find.text('App Initialized'), findsOneWidget);
      expect(find.text('Failed to initialize Intiface Central'), findsNothing);
    });

    testWidgets('handles consecutive initialization failures on Reload', (
      tester,
    ) async {
      final guiSettingsCubit = MockGuiSettingsCubit();
      var attempts = 0;

      await tester.pumpWidget(
        IntifaceCentralApp.forTesting(
          guiSettingsCubit: guiSettingsCubit,
          appBuilder: () {
            attempts++;
            return Future<Widget>.error(Exception('Init failure #$attempts'));
          },
        ),
      );

      await tester.pumpAndSettle();
      expect(find.textContaining('Init failure #1'), findsOneWidget);

      await tester.tap(find.text('Reload'));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.textContaining('Init failure #2'), findsOneWidget);
    });
  });

  group('isWindowPositionInDisplayBounds', () {
    const primaryWorkArea = Rect.fromLTWH(0, 0, 1920, 1040);
    const primarySize = Size(1920, 1080);

    test('treats (0, 0) on primary display as in bounds', () {
      expect(
        isWindowPositionInDisplayBounds(
          Offset.zero,
          primaryWorkArea,
          primarySize,
        ),
        isTrue,
      );
    });

    test('treats secondary monitor exact top-left origin as in bounds', () {
      const secondaryWorkArea = Rect.fromLTWH(1920, 0, 2560, 1400);
      const secondarySize = Size(2560, 1440);

      expect(
        isWindowPositionInDisplayBounds(
          const Offset(1920, 0),
          primaryWorkArea,
          primarySize,
        ),
        isFalse,
      );
      expect(
        isWindowPositionInDisplayBounds(
          const Offset(1920, 0),
          secondaryWorkArea,
          secondarySize,
        ),
        isTrue,
      );
    });

    test('handles negative-origin display and out-of-bounds edges', () {
      const leftWorkArea = Rect.fromLTWH(-1920, 0, 1920, 1080);
      const leftSize = Size(1920, 1080);

      expect(
        isWindowPositionInDisplayBounds(
          const Offset(-1920, 0),
          leftWorkArea,
          leftSize,
        ),
        isTrue,
      );
      expect(
        isWindowPositionInDisplayBounds(
          const Offset(-1, -1),
          primaryWorkArea,
          primarySize,
        ),
        isFalse,
      );
      expect(
        isWindowPositionInDisplayBounds(
          const Offset(0, 1080),
          primaryWorkArea,
          primarySize,
        ),
        isFalse,
      );
    });
  });

  group('showWindowWithRestoredState startMinimized', () {
    test(
      'hides window instead of showing when startMinimized and tray enabled',
      () {
        final guiSettingsCubit = MockGuiSettingsCubit();
        final configCubit = MockIntifaceConfigurationCubit();
        final mockWindow = _MockWindow();
        stubConfigurationCubit(
          configCubit,
          trayIconMode: 'both',
          restoreWindowLocation: true,
          windowMaximized: true,
        );
        when(() => configCubit.startMinimized).thenReturn(true);

        final app = IntifaceCentralApp.forTest(
          guiSettingsCubit: guiSettingsCubit,
          configCubit: configCubit,
          window: mockWindow,
        );

        app.setTrayReadyForTesting(supportsTray());
        app.showWindowWithRestoredState(configCubit);

        if (supportsTray()) {
          verify(() => mockWindow.hide()).called(1);
          verifyNever(() => mockWindow.minimize());
        } else {
          verify(() => mockWindow.minimize()).called(1);
          verifyNever(() => mockWindow.hide());
        }
        verifyNever(() => mockWindow.show());
        verifyNever(() => mockWindow.maximize());
        verifyNever(() => mockWindow.focus());
      },
    );

    test(
      'minimizes window without showing when startMinimized and tray disabled',
      () {
        final guiSettingsCubit = MockGuiSettingsCubit();
        final configCubit = MockIntifaceConfigurationCubit();
        final mockWindow = _MockWindow();
        stubConfigurationCubit(
          configCubit,
          trayIconMode: 'none',
          restoreWindowLocation: true,
          windowMaximized: true,
        );
        when(() => configCubit.startMinimized).thenReturn(true);

        final app = IntifaceCentralApp.forTest(
          guiSettingsCubit: guiSettingsCubit,
          configCubit: configCubit,
          window: mockWindow,
        );
        app.setTrayReadyForTesting(false);

        app.showWindowWithRestoredState(configCubit);

        verify(() => mockWindow.minimize()).called(1);
        verifyNever(() => mockWindow.hide());
        verifyNever(() => mockWindow.show());
        verifyNever(() => mockWindow.maximize());
        verifyNever(() => mockWindow.focus());
      },
    );
  });

  group('IntifaceCentralView legacy theme compatibility bridge', () {
    Future<void> pumpView(
      WidgetTester tester, {
      required String themeModeSetting,
    }) async {
      final engineBloc = MockEngineControlBloc();
      when(() => engineBloc.state).thenReturn(EngineStoppedState());
      when(() => engineBloc.isRunning).thenReturn(false);

      final deviceManagerBloc = MockDeviceManagerBloc();
      when(
        () => deviceManagerBloc.state,
      ).thenReturn(DeviceManagerInitialState());
      when(() => deviceManagerBloc.devices).thenReturn([]);
      when(() => deviceManagerBloc.scanning).thenReturn(false);

      final configCubit = MockIntifaceConfigurationCubit();
      stubConfigurationCubit(configCubit, themeModeSetting: themeModeSetting);

      final guiSettingsCubit = MockGuiSettingsCubit();
      stubGuiSettingsCubit(guiSettingsCubit);

      final userConfigCubit = MockUserDeviceConfigurationCubit();
      stubUserDeviceConfigurationCubit(userConfigCubit);

      final updateBloc = MockUpdateBloc();
      when(() => updateBloc.state).thenReturn(UpdaterInitialized());

      final assetCubit = MockAssetCubit();
      stubAssetCubit(assetCubit);
      when(() => assetCubit.newsAsset).thenReturn('');

      final networkInfoCubit = MockNetworkInfoCubit();
      stubNetworkInfoCubit(networkInfoCubit);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<EngineControlBloc>.value(value: engineBloc),
            BlocProvider<DeviceManagerBloc>.value(value: deviceManagerBloc),
            BlocProvider<NavigationCubit>(create: (_) => NavigationCubit()),
            BlocProvider<UpdateBloc>.value(value: updateBloc),
            BlocProvider<AssetCubit>.value(value: assetCubit),
            BlocProvider<IntifaceConfigurationCubit>.value(value: configCubit),
            BlocProvider<NetworkInfoCubit>.value(value: networkInfoCubit),
            BlocProvider<ErrorNotifierCubit>(
              create: (_) => ErrorNotifierCubit(),
            ),
            BlocProvider<UserDeviceConfigurationCubit>.value(
              value: userConfigCubit,
            ),
            BlocProvider<GuiSettingsCubit>.value(value: guiSettingsCubit),
          ],
          child: const IntifaceCentralView(),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('bridges dark theme to legacy Theme.of(context)', (
      tester,
    ) async {
      await pumpView(tester, themeModeSetting: 'dark');

      final context = tester.element(find.byType(IntifaceCentralPage));
      expect(legacy.Theme.of(context).brightness, Brightness.dark);
    });

    testWidgets('bridges light theme to legacy Theme.of(context)', (
      tester,
    ) async {
      await pumpView(tester, themeModeSetting: 'light');

      final context = tester.element(find.byType(IntifaceCentralPage));
      expect(legacy.Theme.of(context).brightness, Brightness.light);
    });
  });
}
