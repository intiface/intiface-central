import 'package:material_ui/material_ui.dart';

class FeatureRangeSlider extends StatefulWidget {
  final int max;
  final (int, int) limits;
  final ValueChanged<(int, int)>? onCommit;

  const FeatureRangeSlider({
    super.key,
    required this.max,
    required this.limits,
    required this.onCommit,
  });

  @override
  State<FeatureRangeSlider> createState() => _FeatureRangeSliderState();
}

class _FeatureRangeSliderState extends State<FeatureRangeSlider> {
  (int, int)? _draft;
  (int, int)? _submitted;

  @override
  void didUpdateWidget(FeatureRangeSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.max != oldWidget.max || widget.onCommit == null) {
      _draft = null;
      _submitted = null;
    } else if (widget.limits != oldWidget.limits) {
      _submitted = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final max = widget.max > 0 ? widget.max : 0;
    final (low, high) = _draft ?? _submitted ?? widget.limits;
    final end = high.clamp(0, max);
    final start = low.clamp(0, end);
    final enabled = widget.onCommit != null && max > 0;
    return RangeSlider(
      max: max.toDouble(),
      divisions: max > 0 ? max : null,
      values: RangeValues(start.toDouble(), end.toDouble()),
      labels: RangeLabels('$start', '$end'),
      onChanged: !enabled
          ? null
          : (values) {
              final next = (values.start.round(), values.end.round());
              if (next.$1 < next.$2) setState(() => _draft = next);
            },
      onChangeEnd: !enabled
          ? null
          : (_) {
              final next = _draft;
              _draft = null;
              if (next == null || next == (_submitted ?? widget.limits)) return;
              _submitted = next;
              widget.onCommit?.call(next);
            },
    );
  }
}
