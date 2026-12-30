import 'package:flutter_test/flutter_test.dart';
import 'package:intiface_central/widget/feature_range_slider.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final commits = <(int, int)>[];
  setUp(commits.clear);
  Widget app({int max = 10, (int, int) limits = (1, 9), bool enabled = true}) =>
      MaterialApp(
        home: Scaffold(
          body: FeatureRangeSlider(
            max: max,
            limits: limits,
            onCommit: enabled ? commits.add : null,
          ),
        ),
      );
  RangeSlider slider(WidgetTester tester) =>
      tester.widget(find.byType(RangeSlider));

  testWidgets(
    'previews integer steps and commits only the last valid pair on release',
    (tester) async {
      await tester.pumpWidget(app());
      expect(slider(tester).divisions, 10);
      slider(tester).onChanged!(const RangeValues(2, 9));
      slider(tester).onChanged!(const RangeValues(3, 9));
      await tester.pump(const Duration(milliseconds: 100));
      expect(slider(tester).values, const RangeValues(3, 9));
      expect(commits, isEmpty);
      slider(tester).onChanged!(const RangeValues(9, 9));
      slider(tester).onChangeEnd!(const RangeValues(9, 9));
      expect(commits, [(3, 9)]);
      slider(tester).onChanged!(const RangeValues(1, 9));
      slider(tester).onChangeEnd!(const RangeValues(1, 9));
      expect(commits, [(3, 9), (1, 9)]);
    },
  );

  testWidgets('a refresh during another drag preserves the new draft', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    slider(tester).onChanged!(const RangeValues(3, 8));
    await tester.pumpWidget(app(limits: (2, 8)));
    expect(slider(tester).values, const RangeValues(3, 8));
    slider(tester).onChangeEnd!(const RangeValues(3, 8));
    expect(commits, [(3, 8)]);
    await tester.pumpWidget(app(limits: (4, 7)));
    expect(slider(tester).values, const RangeValues(4, 7));
  });

  testWidgets('disabling cancels drafts; empty bounds are safe', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    slider(tester).onChanged!(const RangeValues(2, 8));
    await tester.pumpWidget(app(enabled: false));
    expect(slider(tester).onChanged, isNull);
    expect(slider(tester).values, const RangeValues(1, 9));
    await tester.pumpWidget(app(max: 0));
    expect(slider(tester).onChanged, isNull);
    expect(slider(tester).divisions, isNull);
    expect(commits, isEmpty);
  });
}
