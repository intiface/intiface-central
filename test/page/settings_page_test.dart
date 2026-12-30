import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/bloc/configuration/intiface_configuration_cubit.dart';
import 'package:intiface_central/bloc/engine/engine_control_bloc.dart';
import 'package:intiface_central/bloc/update/update_bloc.dart';
import 'package:intiface_central/bloc/util/gui_settings_cubit.dart';
import 'package:intiface_central/bloc/util/navigation_cubit.dart';
import 'package:intiface_central/page/device_detail_page.dart';
import 'package:intiface_central/page/settings_page.dart';
import 'package:intiface_central/widget/engine_config_widget.dart';
import 'package:intiface_central/widget/settings_section_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/device_fixtures.dart';
import '../helpers/fake_blocs.dart';
import '../helpers/mocks.dart';
import '../helpers/pump_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<
    ({
      IntifaceConfigurationCubit configCubit,
      GuiSettingsCubit guiSettingsCubit,
    })
  >
  createRealCubits([Map<String, Object> initialPrefs = const {}]) async {
    SharedPreferences.setMockInitialValues(initialPrefs);
    final configCubit = await IntifaceConfigurationCubit.create();
    final guiSettingsCubit = await GuiSettingsCubit.create();
    return (configCubit: configCubit, guiSettingsCubit: guiSettingsCubit);
  }

  MockEngineControlBloc makeEngineBloc({required bool running}) {
    final mock = MockEngineControlBloc();
    when(
      () => mock.state,
    ).thenReturn(running ? EngineStartedState() : EngineStoppedState());
    when(() => mock.isRunning).thenReturn(running);
    return mock;
  }

  group('SettingPage', () {
    testWidgets(
      'controlled SwitchListTile updates cubit and rebuilds with new value',
      (tester) async {
        final cubits = (await tester.runAsync(
          () => createRealCubits({
            'useSideNavigationBar': true,
            'allowExperimentalRestServer': false,
          }),
        ))!;
        addTearDown(cubits.configCubit.close);
        addTearDown(cubits.guiSettingsCubit.close);

        await pumpApp(
          tester,
          child: const Scaffold(body: Column(children: [SettingPage()])),
          configCubit: cubits.configCubit,
          guiSettingsCubit: cubits.guiSettingsCubit,
          engineControlBloc: makeEngineBloc(running: false),
        );

        final sideNavFinder = find.widgetWithText(
          SwitchListTile,
          'Side Navigation Bar',
        );
        expect(tester.widget<SwitchListTile>(sideNavFinder).value, isTrue);

        await tester.tap(sideNavFinder);
        await tester.pumpAndSettle();

        expect(cubits.configCubit.useSideNavigationBar, isFalse);
        expect(tester.widget<SwitchListTile>(sideNavFinder).value, isFalse);

        final restFinder = find.widgetWithText(SwitchListTile, 'REST Server');
        await tester.scrollUntilVisible(
          restFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.widget<SwitchListTile>(restFinder).value, isFalse);

        await tester.tap(restFinder);
        await tester.pumpAndSettle();

        expect(cubits.configCubit.allowExperimentalRestServer, isTrue);
        expect(tester.widget<SwitchListTile>(restFinder).value, isTrue);
      },
    );

    testWidgets(
      'disables Crash Reporting when unavailable and disables reset tiles while engine is running',
      (tester) async {
        final configCubit = MockIntifaceConfigurationCubit();
        stubConfigurationCubit(
          configCubit,
          canUseCrashReporting: false,
          crashReporting: false,
        );

        await pumpApp(
          tester,
          child: const Scaffold(body: Column(children: [SettingPage()])),
          configCubit: configCubit,
          engineControlBloc: makeEngineBloc(running: true),
        );

        expect(
          find.text(
            'Some settings may be unavailable while server is running.',
          ),
          findsOneWidget,
        );

        final crashFinder = find.widgetWithText(
          SwitchListTile,
          'Crash Reporting',
        );
        await tester.scrollUntilVisible(
          crashFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.widget<SwitchListTile>(crashFinder).onChanged, isNull);

        final resetFinder = find.widgetWithText(
          ListTile,
          'Reset User Device Configuration',
        );
        await tester.scrollUntilVisible(
          resetFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        final resetTile = tester.widget<ListTile>(resetFinder);
        expect(resetTile.enabled, isFalse);
        expect(resetTile.onTap, isNull);
      },
    );

    testWidgets('renders cleanly in both light and dark themes', (
      tester,
    ) async {
      final configCubit = MockIntifaceConfigurationCubit();
      stubConfigurationCubit(configCubit);
      final updateBloc = MockUpdateBloc();
      when(() => updateBloc.state).thenReturn(UpdaterInitialized());
      final navigationCubit = NavigationCubit();
      addTearDown(navigationCubit.close);

      for (final brightness in [Brightness.light, Brightness.dark]) {
        final theme = ThemeData(brightness: brightness, useMaterial3: true);
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<EngineControlBloc>.value(
                value: makeEngineBloc(running: false),
              ),
              BlocProvider<IntifaceConfigurationCubit>.value(
                value: configCubit,
              ),
              BlocProvider<UpdateBloc>.value(value: updateBloc),
              BlocProvider<NavigationCubit>.value(value: navigationCubit),
            ],
            child: MaterialApp(
              theme: theme,
              home: const Scaffold(body: Column(children: [SettingPage()])),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final heading = find.text('Versions and Updates');
        final style = tester.widget<Text>(heading).style!;
        expect(style.fontWeight, FontWeight.bold);
        expect(style.color, theme.colorScheme.onPrimaryContainer);
        expect(
          find.ancestor(
            of: heading,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.header == true,
            ),
          ),
          findsOneWidget,
        );
        final cards = tester.widgetList<Card>(
          find.descendant(
            of: find.byType(SettingsSectionCard),
            matching: find.byType(Card),
          ),
        );
        expect(cards, isNotEmpty);
        for (final card in cards) {
          final shape = card.shape as RoundedRectangleBorder;
          expect(shape.side.color, theme.colorScheme.outlineVariant);
        }
      }
    });
  });

  group('EngineConfigWidget', () {
    testWidgets(
      'toggles switches and expands advanced settings when engine is stopped',
      (tester) async {
        final cubits = (await tester.runAsync(
          () => createRealCubits({
            'startServerOnStartup': false,
            'advanced-settings': false,
          }),
        ))!;
        addTearDown(cubits.configCubit.close);
        addTearDown(cubits.guiSettingsCubit.close);

        await pumpApp(
          tester,
          child: const Scaffold(body: Column(children: [EngineConfigWidget()])),
          configCubit: cubits.configCubit,
          guiSettingsCubit: cubits.guiSettingsCubit,
          engineControlBloc: makeEngineBloc(running: false),
        );

        final startupFinder = find.widgetWithText(
          SwitchListTile,
          'Start Server when Intiface Central Launches',
        );
        expect(tester.widget<SwitchListTile>(startupFinder).value, isFalse);

        await tester.tap(startupFinder);
        await tester.pumpAndSettle();

        expect(cubits.configCubit.startServerOnStartup, isTrue);
        expect(tester.widget<SwitchListTile>(startupFinder).value, isTrue);

        expect(find.text('Advanced Device Managers'), findsNothing);
        final advancedFinder = find.widgetWithText(
          SwitchListTile,
          'Show Advanced/Experimental Settings',
        );
        await tester.scrollUntilVisible(
          advancedFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(advancedFinder);
        await tester.pumpAndSettle();

        expect(
          cubits.guiSettingsCubit.getExpansionValue('advanced-settings'),
          isTrue,
        );
        await tester.scrollUntilVisible(
          find.text('Advanced Device Managers'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Advanced Device Managers'), findsOneWidget);
      },
    );

    testWidgets('disables server and device settings while engine is running', (
      tester,
    ) async {
      await pumpApp(
        tester,
        child: const Scaffold(body: Column(children: [EngineConfigWidget()])),
        engineControlBloc: makeEngineBloc(running: true),
      );

      final startupTile = tester.widget<SwitchListTile>(
        find.widgetWithText(
          SwitchListTile,
          'Start Server when Intiface Central Launches',
        ),
      );
      expect(startupTile.onChanged, isNull);

      final serverNameTile = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'Server Name'),
      );
      expect(serverNameTile.enabled, isFalse);
      expect(serverNameTile.onTap, isNull);

      expect(
        find.text('Some settings may be unavailable while server is running.'),
        findsOneWidget,
      );
    });
  });

  group('DeviceDetailPage configuration section', () {
    testWidgets(
      'has a single Scrollable owner and disables config controls when engine is running',
      (tester) async {
        final userConfigCubit = MockUserDeviceConfigurationCubit();
        final device = singleVibrator();
        stubUserDeviceConfigurationCubit(
          userConfigCubit,
          configs: {device.identifier: device.definition},
        );

        await pumpApp(
          tester,
          child: Scaffold(
            body: Column(
              children: [
                DeviceDetailPage(identifier: device.identifier, onBack: () {}),
              ],
            ),
          ),
          engineControlBloc: makeEngineBloc(running: true),
          userConfigCubit: userConfigCubit,
        );

        expect(find.byType(Scrollable), findsOneWidget);
        expect(find.byType(SettingsSectionCard), findsOneWidget);

        final connectTile = tester.widget<SwitchListTile>(
          find.widgetWithText(SwitchListTile, 'Connect to this device'),
        );
        expect(connectTile.onChanged, isNull);

        final displayNameTile = tester.widget<ListTile>(
          find.widgetWithText(ListTile, 'Display Name'),
        );
        expect(displayNameTile.enabled, isFalse);
        expect(displayNameTile.onTap, isNull);
      },
    );
  });
}
