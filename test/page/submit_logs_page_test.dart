import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/bloc/util/navigation_cubit.dart';
import 'package:intiface_central/page/submit_logs_page.dart';
import 'package:loggy/loggy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sentry/sentry_io.dart';

import '../helpers/pump_app.dart';

class _RecordingPrinter extends LoggyPrinter {
  final records = <LogRecord>[];

  @override
  void onLog(LogRecord record) => records.add(record);
}

void main() {
  group('SendLogsPage', () {
    testWidgets(
      'disables Send Logs button when issue report is blank or whitespace',
      (tester) async {
        var sendCalls = 0;

        await pumpApp(
          tester,
          child: Scaffold(
            body: Column(
              children: [
                SendLogsPage(
                  sendLogs: (message, {withScope}) async {
                    sendCalls++;
                    return SentryId.newId();
                  },
                ),
              ],
            ),
          ),
        );

        final sendButtonFinder = find.widgetWithText(
          TextButton,
          'Send Logs...',
        );
        expect(tester.widget<TextButton>(sendButtonFinder).onPressed, isNull);

        await tester.tap(sendButtonFinder);
        await tester.pump();
        expect(sendCalls, 0);
        expect(find.byType(AlertDialog), findsNothing);

        final contactField = find.widgetWithText(
          TextField,
          'Put contact info here',
        );
        final reportField = find.widgetWithText(
          TextField,
          'Put issue report here',
        );

        await tester.enterText(contactField, 'user@example.com');
        await tester.enterText(reportField, '   \n\t  ');
        await tester.pump();

        expect(tester.widget<TextButton>(sendButtonFinder).onPressed, isNull);
        await tester.tap(sendButtonFinder);
        await tester.pump();
        expect(sendCalls, 0);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'submits logs, logs and displays selectable/copyable Sentry ID, and navigates to settings',
      (tester) async {
        final printer = _RecordingPrinter();
        Loggy.initLoggy(logPrinter: printer);
        addTearDown(() => Loggy.initLoggy(logPrinter: const DefaultPrinter()));

        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                copiedText = (call.arguments as Map)['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final expectedId = SentryId.fromId('1234567890abcdef1234567890abcdef');
        final completer = Completer<SentryId>();
        String? capturedMessage;
        Scope? capturedScope;
        final navCubit = NavigationCubit()..goSendLogs();

        await pumpApp(
          tester,
          navigationCubit: navCubit,
          child: Scaffold(
            body: Column(
              children: [
                SendLogsPage(
                  sendLogs: (message, {withScope}) {
                    capturedMessage = message;
                    if (withScope != null) {
                      capturedScope = Scope(SentryOptions());
                      withScope(capturedScope!);
                    }
                    return completer.future;
                  },
                ),
              ],
            ),
          ),
        );

        await tester.enterText(
          find.widgetWithText(TextField, 'Put contact info here'),
          'fox@example.com',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Put issue report here'),
          'Device disconnects after 10 seconds',
        );
        await tester.pump();

        final sendButtonFinder = find.widgetWithText(
          TextButton,
          'Send Logs...',
        );
        expect(
          tester.widget<TextButton>(sendButtonFinder).onPressed,
          isNotNull,
        );

        await tester.tap(sendButtonFinder);
        await tester.pump();

        expect(find.text('Sending logs...'), findsOneWidget);
        expect(
          tester
              .widget<TextButton>(find.widgetWithText(TextButton, 'Ok'))
              .onPressed,
          isNull,
        );
        expect(capturedScope?.tags['ManualLogSubmit'], 'true');
        expect(capturedMessage, contains('Contact Info: fox@example.com'));
        expect(
          capturedMessage,
          contains('Device disconnects after 10 seconds'),
        );

        completer.complete(expectedId);
        await tester.pumpAndSettle();

        expect(find.text('Logs sent!'), findsOneWidget);
        expect(
          find.widgetWithText(SelectableText, expectedId.toString()),
          findsOneWidget,
        );
        expect(
          printer.records.any(
            (r) =>
                r.level == LogLevel.info &&
                r.message.contains(expectedId.toString()),
          ),
          isTrue,
        );

        await tester.tap(find.byIcon(Icons.copy));
        await tester.pump();

        expect(copiedText, expectedId.toString());
        expect(find.byIcon(Icons.check), findsOneWidget);

        await tester.tap(find.widgetWithText(TextButton, 'Ok'));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(navCubit.state, NavigationPage.settings);
      },
    );

    testWidgets(
      'shows error dialog without Sentry ID or navigation on submission failure',
      (tester) async {
        final navCubit = NavigationCubit()..goSendLogs();

        await pumpApp(
          tester,
          navigationCubit: navCubit,
          child: Scaffold(
            body: Column(
              children: [
                SendLogsPage(
                  sendLogs: (message, {withScope}) async {
                    throw Exception('network failure');
                  },
                ),
              ],
            ),
          ),
        );

        await tester.enterText(
          find.widgetWithText(TextField, 'Put issue report here'),
          'Crash on startup',
        );
        await tester.pump();

        await tester.tap(find.widgetWithText(TextButton, 'Send Logs...'));
        await tester.pumpAndSettle();

        expect(
          find.text('Error sending logs, please try again.'),
          findsOneWidget,
        );
        expect(find.byType(SelectableText), findsNothing);

        await tester.tap(find.widgetWithText(TextButton, 'Ok'));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(navCubit.state, NavigationPage.sendLogs);
      },
    );
  });
}
