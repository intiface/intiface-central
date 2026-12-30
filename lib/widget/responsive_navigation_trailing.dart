import 'package:material_ui/material_ui.dart';

class ResponsiveNavigationTrailing extends StatelessWidget {
  final String value;
  final bool showWhenEmpty;

  const ResponsiveNavigationTrailing({
    super.key,
    required this.value,
    this.showWhenEmpty = false,
  });

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxValueWidth = constraints.hasBoundedWidth
            ? (constraints.maxWidth / 2 - 28).clamp(0.0, 200.0)
            : 200.0;

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (value.isNotEmpty || showWhenEmpty) ...[
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxValueWidth),
                child: Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: textStyle,
                ),
              ),
              const SizedBox(width: 4),
            ],
            const Icon(Icons.chevron_right),
          ],
        );
      },
    );
  }
}
