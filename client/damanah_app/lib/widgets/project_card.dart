import 'package:material_ui/material_ui.dart';
import 'ui.dart';
import '../i18n/i18n.dart';

/// One project in a list: title and place, status, then the figures that matter
/// (area, floors, and the agreed price or the estimate).
class ProjectCard extends StatelessWidget {
  const ProjectCard({super.key, required this.project, this.onTap, this.trailingNote});
  final Map<String, dynamic> project;
  final VoidCallback? onTap;
  final String? trailingNote;

  num? _num(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}');

  @override
  Widget build(BuildContext context) {
    final p = project;
    final title = (p['title'] ?? tr('Untitled project')).toString();
    final location = (p['location'] ?? '').toString();
    final status = (p['status'] ?? 'draft').toString();
    final area = _num(p['area']);
    final floors = _num(p['floors']);
    final agreed = _num(p['agreedPrice']);
    final e = p['estimation'] is Map ? p['estimation'] as Map : null;
    final grand = e == null ? null : _num(e['grandTotal']);
    final est = (grand != null && grand > 0) ? grand : (e == null ? null : _num(e['totalCost']));
    final offers = p['offerCount'] is num ? (p['offerCount'] as num).toInt() : (p['offers'] is List ? (p['offers'] as List).length : null);

    final priceLabel = agreed != null && agreed > 0 ? tr('Agreed price') : tr('Estimate');
    final price = agreed != null && agreed > 0 ? agreed : (est != null && est > 0 ? est : null);

    return DCard(
      onTap: onTap,
      padding: const EdgeInsets.all(DSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: DText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(location, style: DText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: DSpace.x3),
              Padding(padding: const EdgeInsets.only(top: 4), child: DStatus(status)),
            ],
          ),
          const SizedBox(height: DSpace.x4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Meta(area == null ? '—' : '${area.round()} m²'),
              const SizedBox(width: DSpace.x4),
              _Meta(floors == null ? '—' : tr(floors == 1 ? '{n} floor' : '{n} floors', {'n': floors.round()})),
              if (offers != null && offers > 0) ...[
                const SizedBox(width: DSpace.x4),
                _Meta(tr(offers == 1 ? '{n} offer' : '{n} offers', {'n': offers})),
              ],
              const Spacer(),
              if (price != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(trailingNote ?? priceLabel, style: DText.caption.copyWith(fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(formatJod(price), style: DText.figureSmall),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(text, style: DText.meta.copyWith(color: DColors.textSecondary));
}

/// Horizontal filter chips (one selected).
class DFilterBar extends StatelessWidget {
  const DFilterBar({super.key, required this.options, required this.selected, required this.onSelect});
  final List<(String, String)> options; // (value, label)
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: DSpace.page),
        itemCount: options.length,
        separatorBuilder: (context, i) => const SizedBox(width: DSpace.x2),
        itemBuilder: (context, i) {
          final (value, label) = options[i];
          final on = value == selected;
          return Pressable(
            onTap: () => onSelect(value),
            child: AnimatedContainer(
              duration: DMotion.fast,
              curve: DMotion.curve,
              padding: const EdgeInsets.symmetric(horizontal: DSpace.x3),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? DColors.accentSoft : DColors.card,
                borderRadius: BorderRadius.circular(DRadius.control),
                border: Border.all(color: on ? DColors.accent.withValues(alpha: 0.4) : DColors.hairline),
              ),
              child: Text(label, style: DText.label.copyWith(color: on ? DColors.text : DColors.textSecondary)),
            ),
          );
        },
      ),
    );
  }
}
