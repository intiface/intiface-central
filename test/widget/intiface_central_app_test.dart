import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/intiface_central_app.dart';

import '../helpers/mocks.dart';

void main() {
  group('IntifaceCentralApp initialization error handling', () {
    testWidgets('shows error UI with message and retries on Reload', (
      tester,
    ) async {
      final guiSettingsCubit = MockGuiSettingsCubit();
      var attempts = 0;
      late Completer<Widget> retryCompleter;

      await tester.pumpWidget(
        IntifaceCentralApp.forTesting(
          guiSettingsCubit: guiSettingsCubit,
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
      expect(find.text('Failed to initialize Intiface Central'), findsOneWidget);
      expect(
        find.textContaining('Rust library failed to load'),
        findsOneWidget,
      );
      expect(find.text('Reload'), findsOneWidget);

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
}
