import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/widget/responsive_navigation_trailing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('preserves title space for long values at narrow width', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: ListTile(
              title: Text('A usable setting title'),
              trailing: ResponsiveNavigationTrailing(
                value: 'a-very-long-setting-value-that-needs-ellipsis',
                showWhenEmpty: true,
              ),
            ),
          ),
        ),
      ),
    );

    final trailingSize = tester.getSize(
      find.byType(ResponsiveNavigationTrailing),
    );
    final titleSize = tester.getSize(find.text('A usable setting title'));

    expect(trailingSize.width, lessThanOrEqualTo(200));
    expect(titleSize.width, greaterThan(0));
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
  });
}
