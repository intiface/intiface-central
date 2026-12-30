import 'dart:async';
import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/bloc/configuration/intiface_configuration_cubit.dart';
import 'package:intiface_central/bloc/util/error_notifier_cubit.dart';
import 'package:intiface_central/bloc/util/gui_settings_cubit.dart';
import 'package:intiface_central/page/log_page.dart';
import 'package:intiface_central/util/intiface_util.dart';
import 'package:intiface_central/util/logging.dart';
import 'package:loggy/loggy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/fake_blocs.dart';
import '../helpers/mocks.dart';
import '../helpers/pump_app.dart';

class _DiscardingLogPrinter extends LoggyPrinter {
  @override
  void onLog(LogRecord record) {}
}

void main() {
  late IntifaceStreamPrinter printer;
  late Directory tempDir;
  String? clipboardText;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    clipboardText = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardText =
                (call.arguments as Map<dynamic, dynamic>)['text'] as String?;
            return null;
          }
          if (call.method == 'Clipboard.getData') {
            return <String, dynamic>{'text': clipboardText};
          }
          return null;
        });

    tempDir = await Directory.systemTemp.createTemp('log_page_test_');
    await IntifacePaths.initForTest(tempDir);

    printer = IntifaceStreamPrinter(_DiscardingLogPrinter());
    Loggy.initLoggy(
      logPrinter: printer,
      logOptions: const LogOptions(
        LogLevel.all,
        stackTraceLevel: LogLevel.error,
      ),
    );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    printer.dispose();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('LogPage', () {
    testWidgets(
      'clears error notifier once on init and not repeatedly on rebuilds',
      (tester) async {
        final errorNotifierCubit = MockErrorNotifierCubit();
        final triggerRecord = LogRecord(
          LogLevel.error,
          'boom',
          'test',
          null,
          null,
        );
        when(
          () => errorNotifierCubit.state,
        ).thenReturn(ErrorNotifierTriggerState(triggerRecord));
        when(
          () => errorNotifierCubit.stream,
        ).thenAnswer((_) => const Stream.empty());
        when(() => errorNotifierCubit.clearError()).thenReturn(null);

        final configCubit = MockIntifaceConfigurationCubit();
        stubConfigurationCubit(configCubit, displayLogLevel: 'info');
        final configController =
            StreamController<IntifaceConfigurationState>.broadcast();
        addTearDown(configController.close);
        whenListen(
          configCubit,
          configController.stream,
          initialState: IntifaceConfigurationStateNone(),
        );

        final guiSettingsCubit = MockGuiSettingsCubit();
        stubGuiSettingsCubit(guiSettingsCubit);
        final guiController = StreamController<GuiSettingsState>.broadcast();
        addTearDown(guiController.close);
        whenListen(
          guiSettingsCubit,
          guiController.stream,
          initialState: GuiSettingsStateInitial(),
        );

        await pumpApp(
          tester,
          child: const Scaffold(body: Column(children: [LogPage()])),
          errorNotifierCubit: errorNotifierCubit,
          configCubit: configCubit,
          guiSettingsCubit: guiSettingsCubit,
        );
        await tester.pump();

        verify(() => errorNotifierCubit.clearError()).called(1);

        when(() => configCubit.displayLogLevel).thenReturn('debug');
        configController.add(DisplayLogLevelState('debug'));
        await tester.pump();

        guiController.add(GuiSettingStateUpdate(valueName: 'gui_log_settings'));
        await tester.pump();

        verifyNever(() => errorNotifierCubit.clearError());
      },
    );

    testWidgets(
      'Copy All Logs formats buffered records with newlines and shows SnackBar',
      (tester) async {
        printer.onLog(LogRecord(LogLevel.info, 'First entry', 'test'));
        printer.onLog(LogRecord(LogLevel.warning, 'Second entry', 'test'));

        await pumpApp(
          tester,
          child: const Scaffold(body: Column(children: [LogPage()])),
        );
        await tester.pump();

        await tester.tap(find.text('Copy All Logs'));
        await tester.pump();

        expect(clipboardText, isNotNull);
        final lines = clipboardText!.split('\n');
        expect(lines, hasLength(2));
        expect(lines[0], endsWith('[Info] First entry'));
        expect(lines[1], endsWith('[Warning] Second entry'));
        expect(find.text('Logs copied to clipboard'), findsOneWidget);
      },
    );

    testWidgets('Copy All Logs shows message when buffer is empty', (
      tester,
    ) async {
      await pumpApp(
        tester,
        child: const Scaffold(body: Column(children: [LogPage()])),
      );
      await tester.pump();

      await tester.tap(find.text('Copy All Logs'));
      await tester.pump();

      expect(find.text('No logs to copy'), findsOneWidget);
    });

    testWidgets(
      'Copy Log Path copies IntifacePaths.logPath.path to clipboard',
      (tester) async {
        await pumpApp(
          tester,
          child: const Scaffold(body: Column(children: [LogPage()])),
        );
        await tester.pump();

        await tester.tap(find.text('Copy Log Path'));
        await tester.pump();

        expect(clipboardText, IntifacePaths.logPath.path);
        expect(
          find.text('Log path copied: ${IntifacePaths.logPath.path}'),
          findsOneWidget,
        );
      },
    );

    testWidgets('Open Logs Folder launches log directory URI on desktop', (
      tester,
    ) async {
      if (!isDesktop()) {
        return;
      }

      Uri? launchedUri;
      await pumpApp(
        tester,
        child: Scaffold(
          body: Column(
            children: [
              LogPage(
                launchUri: (uri) async {
                  launchedUri = uri;
                  return true;
                },
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Open Logs Folder'));
      await tester.pump();

      expect(launchedUri, Uri.directory(IntifacePaths.logPath.path));
    });

    testWidgets('Open Logs Folder shows SnackBar when launch fails', (
      tester,
    ) async {
      if (!isDesktop()) {
        return;
      }

      await pumpApp(
        tester,
        child: Scaffold(
          body: Column(children: [LogPage(launchUri: (uri) async => false)]),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Open Logs Folder'));
      await tester.pump();

      expect(
        find.text('Could not open logs folder: ${IntifacePaths.logPath.path}'),
        findsOneWidget,
      );
    });
  });
}
