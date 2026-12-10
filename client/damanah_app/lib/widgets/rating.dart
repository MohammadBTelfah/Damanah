import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../i18n/i18n.dart';

num? _num(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}');

/// Compact reputation line: "★ 4.6 (12) · 8 completed". Shows "New" before any review.
class DRating extends StatelessWidget {
  const DRating({super.key, required this.avg, required this.count, this.completed});
  final dynamic avg;
  final dynamic count;
  final dynamic completed;

  @override
  Widget build(BuildContext context) {
    final n = _num(count)?.toInt() ?? 0;
    final a = _num(avg)?.toDouble() ?? 0;
    final done = _num(completed)?.toInt();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, size: 14, color: n > 0 ? DColors.warning : DColors.textMuted),
        const SizedBox(width: 2),
        Text(n > 0 ? a.toStringAsFixed(1) : tr('New'), style: DText.meta.copyWith(color: DColors.textSecondary)),
        if (n > 0) Text(' ($n)', style: DText.meta),
        if (done != null && done > 0) Text(tr('  ·  {done} completed', {'done': done}), style: DText.meta),
      ],
    );
  }
}

/// Read-only row of five stars.
class DStars extends StatelessWidget {
  const DStars(this.value, {super.key, this.size = 14});
  final num value;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final filled = value >= i + 0.75;
        final half = !filled && value >= i + 0.25;
        return Icon(
          filled ? Icons.star_rounded : (half ? Icons.star_half_rounded : Icons.star_outline_rounded),
          size: size,
          color: filled || half ? DColors.warning : DColors.textMuted,
        );
      }),
    );
  }
}

/// One labelled 1–5 star input row.
class DStarInput extends StatelessWidget {
  const DStarInput({super.key, required this.label, required this.value, required this.onChanged});
  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: DText.body)),
        for (var i = 1; i <= 5; i++)
          Semantics(
            button: true,
            label: tr('{label} {i} of 5', {'label': label, 'i': i}),
            child: InkResponse(
              onTap: () => onChanged(i),
              radius: 20,
              child: Padding(
                padding: const EdgeInsets.all(DSpace.x1),
                child: AnimatedScale(
                  scale: i == value ? 1.15 : 1,
                  duration: DMotion.fast,
                  curve: DMotion.curve,
                  child: Icon(
                    i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: 28,
                    color: i <= value ? DColors.warning : DColors.textMuted,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
