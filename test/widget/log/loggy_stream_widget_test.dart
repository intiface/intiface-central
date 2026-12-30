import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/util/logging.dart';
import 'package:intiface_central/widget/log/widgets/loggy_stream_widget.dart';
import 'package:loggy/loggy.dart';
import 'package:material_ui/material_ui.dart';

class _DiscardingLogPrinter extends LoggyPrinter {
  @override
  void onLog(LogRecord record) {}
}

void main() {
  late IntifaceStreamPrinter printer;
  String? clipboardText;

  setUp(() {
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

    printer = IntifaceStreamPrinter(_DiscardingLogPrinter());
    Loggy.initLoggy(
      logPrinter: printer,
      logOptions: const LogOptions(
        LogLevel.all,
        stackTraceLevel: LogLevel.error,
      ),
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    printer.dispose();
  });

  group('formatLogRecords', () {
    test('formats records chronologically separated by newlines', () {
      final first = LogRecord(
        LogLevel.info,
        'First message',
        'test',
        null,
        null,
        null,
        RecordMetadata(0.125),
      );
      final second = LogRecord(
        LogLevel.error,
        'Second message',
        'test',
        null,
        null,
        null,
        RecordMetadata(1.5),
      );

      // IntifaceStreamPrinter stores records newest-first.
      final formatted = formatLogRecords([second, first]);
      expect(
        formatted,
        '0.125 [Info] First message\n1.500 [Error] Second message',
      );
    });
  });

  group('LoggyStreamWidget', () {
    testWidgets(
      'selecting all rows separates timestamp and message with space and rows with newline',
      (tester) async {
        printer.onLog(LogRecord(LogLevel.info, 'Alpha log', 'test'));
        printer.onLog(LogRecord(LogLevel.warning, 'Beta log', 'test'));

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  Expanded(child: LoggyStreamWidget(logLevel: LogLevel.all)),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('Alpha log'), findsOneWidget);
        expect(find.text('Beta log'), findsOneWidget);

        final regionState = tester.state<SelectableRegionState>(
          find.byType(SelectableRegion),
        );
        regionState.selectAll(SelectionChangedCause.keyboard);
        await tester.pump();
        Actions.invoke(
          tester.element(find.byType(ListView)),
          CopySelectionTextIntent.copy,
        );
        await tester.pumpAndSettle();

        expect(clipboardText, isNotNull);
        final lines = clipboardText!.trimRight().split('\n');
        expect(lines, hasLength(2));
        expect(
          lines,
          containsAll([
            matches(RegExp(r'^\d+\.\d{3} Alpha log$')),
            matches(RegExp(r'^\d+\.\d{3} Beta log$')),
          ]),
        );
      },
    );
  });
}
