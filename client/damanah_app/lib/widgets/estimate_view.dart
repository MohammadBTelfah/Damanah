import 'package:material_ui/material_ui.dart';
import 'ui.dart';
import '../i18n/i18n.dart';

num? _n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}');

String _fmtQty(num? v) {
  if (v == null) return '—';
  final r = v.abs() >= 100 ? v.round().toString() : v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);
  return r;
}

// Rates like 3.5 must not round to 4
String _fmtRate(num? v) =>
    v == null ? '—' : (v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), ''));

Map<String, String> get _catLabels => {
  'concrete': tr('Concrete'),
  'steel': tr('Steel'),
  'blocks': tr('Blocks'),
  'masonry': tr('Blocks'),
  'plaster': tr('Plaster'),
  'tiles': tr('Tiles'),
  'flooring': tr('Tiles'),
  'paint': tr('Paint'),
  'stone': tr('Stone'),
  'doors': tr('Doors'),
  'windows': tr('Windows'),
  'insulation': tr('Insulation'),
  'electrical': tr('Electrical'),
  'plumbing': tr('Plumbing'),
};

/// The estimate: total as the key figure, per-m² rate, line items by category,
/// and the basis + assumptions the server used (so the user can check them).
class EstimateView extends StatefulWidget {
  const EstimateView({super.key, required this.estimation, this.onDownload, this.downloading = false, this.onTryOptions});
  final Map<String, dynamic> estimation;
  final VoidCallback? onDownload;
  final bool downloading;
  /// Opens the "try other materials" sheet; hidden when null
  final VoidCallback? onTryOptions;

  @override
  State<EstimateView> createState() => _EstimateViewState();
}

class _EstimateViewState extends State<EstimateView> {
  bool _showAll = false;
  bool _showBasis = false;

  @override
  Widget build(BuildContext context) {
    final est = widget.estimation;
    final total = _n(est['totalCost'] ?? est['total']);
    final labourCost = _n(est['labourCost']) ?? 0;
    final grand = _n(est['grandTotal']);
    final hasLabour = labourCost > 0 && grand != null && grand > 0;
    final labourItems = (est['labour'] is Map && est['labour']['items'] is List ? est['labour']['items'] as List : const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final meta = est['metadata'] is Map ? Map<String, dynamic>.from(est['metadata']) : <String, dynamic>{};
    final items = (est['items'] is List ? est['items'] as List : const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList()
      ..sort((a, b) => (_n(b['total']) ?? 0).compareTo(_n(a['total']) ?? 0));
    final assumptions = (meta['assumptions'] is List ? meta['assumptions'] as List : const []).map((e) => '$e').toList();
    final warnings = (meta['warnings'] is List ? meta['warnings'] as List : const []).map((e) => '$e').toList();
    final visible = _showAll ? items : items.take(6).toList();

    return DCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(DSpace.x5, DSpace.x5, DSpace.x5, DSpace.x4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: DFigure(
                    label: hasLabour ? tr('Estimated cost, materials and labour') : tr('Estimated materials cost'),
                    value: formatJod(hasLabour ? grand : total, withUnit: false),
                    unit: tr('JOD'),
                    large: true,
                    accent: true,
                  ),
                ),
                if (_n(meta[hasLabour ? 'grandCostPerM2' : 'costPerM2']) != null)
                  DFigure(label: tr('Per m²'), value: formatJod(_n(meta[hasLabour ? 'grandCostPerM2' : 'costPerM2']), withUnit: false), unit: tr('JOD')),
              ],
            ),
          ),
          if (meta.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(DSpace.x5, 0, DSpace.x5, DSpace.x4),
              child: Row(
                children: [
                  if (hasLabour) ...[
                    _Stat(tr('Materials'), formatJod(total)),
                    _Stat(tr('Labour'), formatJod(labourCost)),
                  ],
                  _Stat(tr('Built area'), '${_fmtQty(_n(meta['totalBuiltArea']))} m²'),
                  if (!hasLabour) ...[
                    _Stat(tr('Concrete'), '${_fmtQty(_n(meta['concreteM3']))} m³'),
                    _Stat(tr('Steel'), '${_fmtQty(_n(meta['steelTons']))} t'),
                  ],
                ],
              ),
            ),
          const Divider(height: 1),
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: DSpace.x5, endIndent: DSpace.x5),
            _ItemRow(item: visible[i]),
          ],
          if (items.length > 6)
            TextButton(
              onPressed: () => setState(() => _showAll = !_showAll),
              child: Text(_showAll ? tr('Show fewer') : tr('Show all {length} items', {'length': items.length})),
            ),
          if (labourItems.isNotEmpty) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(DSpace.x5, DSpace.x4, DSpace.x5, DSpace.x1),
              child: Text(tr('Labour'), style: DText.label),
            ),
            for (final l in labourItems) _LabourRow(item: l),
            const SizedBox(height: DSpace.x2),
          ],
          const Divider(height: 1),
          // How this was calculated
          Pressable(
            onTap: () => setState(() => _showBasis = !_showBasis),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: DSpace.x5, vertical: DSpace.x4),
              child: Row(
                children: [
                  const Icon(Icons.straighten_rounded, size: 18, color: DColors.textSecondary),
                  const SizedBox(width: DSpace.x3),
                  Expanded(child: Text(tr('How this was calculated'), style: DText.body)),
                  AnimatedRotation(
                    turns: _showBasis ? 0.5 : 0,
                    duration: DMotion.base,
                    curve: DMotion.curve,
                    child: const Icon(Icons.expand_more_rounded, size: 20, color: DColors.textMuted),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: DMotion.base,
            curve: DMotion.curve,
            alignment: Alignment.topCenter,
            child: !_showBasis
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(DSpace.x5, 0, DSpace.x5, DSpace.x5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (meta.isNotEmpty) ...[
                          DInfoRow(tr('Floor area'), '${_fmtQty(_n(meta['floorArea']))} m² × ${_fmtQty(_n(meta['floors']))}', mono: true),
                          DInfoRow(tr('External perimeter'), '${_fmtQty(_n(meta['externalPerimeter']))} m', mono: true),
                          DInfoRow(tr('Internal walls'), '${_fmtQty(_n(meta['internalWallLength']))} m', mono: true),
                          DInfoRow(tr('Windows per floor'), '${_fmtQty(_n(meta['windowAreaPerFloor']))} m²', mono: true),
                          DInfoRow(tr('Concrete per m²'), '${_n(meta['concretePerM2']) ?? '—'} m³', mono: true),
                          DInfoRow(tr('Steel per m²'), '${_n(meta['steelKgPerM2']) ?? '—'} kg', mono: true),
                        ],
                        if (assumptions.isNotEmpty) ...[
                          const SizedBox(height: DSpace.x4),
                          Text(tr('Assumptions'), style: DText.label),
                          const SizedBox(height: DSpace.x2),
                          for (final a in assumptions) _Bullet(a),
                        ],
                        if (warnings.isNotEmpty) ...[
                          const SizedBox(height: DSpace.x4),
                          Text(tr('Check these'), style: DText.label.copyWith(color: DColors.warning)),
                          const SizedBox(height: DSpace.x2),
                          for (final w in warnings) _Bullet(w, color: DColors.warning),
                        ],
                        const SizedBox(height: DSpace.x4),
                        Text(
                          (meta['accuracyNote'] ?? tr('Preliminary estimate. Final quantities need structural drawings')).toString(),
                          style: DText.caption,
                        ),
                      ],
                    ),
                  ),
          ),
          if (widget.onDownload != null || widget.onTryOptions != null) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(DSpace.x4),
              child: Row(
                children: [
                  if (widget.onTryOptions != null)
                    Expanded(
                      child: DSecondaryButton(label: tr('Try other materials'), icon: Icons.tune_rounded, onPressed: widget.onTryOptions),
                    ),
                  if (widget.onTryOptions != null && widget.onDownload != null) const SizedBox(width: DSpace.x3),
                  if (widget.onDownload != null)
                    Expanded(
                      child: DSecondaryButton(
                        label: widget.downloading ? tr('Preparing') : tr('Excel'),
                        icon: Icons.table_view_rounded,
                        onPressed: widget.downloading ? null : widget.onDownload,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: DText.caption.copyWith(fontSize: 12)),
            const SizedBox(height: 2),
            Text(value, style: DText.meta.copyWith(color: DColors.text)),
          ],
        ),
      );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final name = (item['name'] ?? '').toString();
    final variant = (item['variantLabel'] ?? '').toString();
    final cat = _catLabels[(item['category'] ?? '').toString().toLowerCase()];
    final basis = (item['basis'] ?? '').toString();
    final sub = [if (cat != null) cat, if (variant.isNotEmpty) variant].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DSpace.x5, vertical: DSpace.x3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: DText.body.copyWith(fontSize: 14)),
                if (sub.isNotEmpty) Text(sub, style: DText.caption.copyWith(fontSize: 12)),
                if (basis.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(basis, style: DText.meta.copyWith(fontSize: 11)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: DSpace.x3),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatJod(_n(item['total'])), style: DText.figureSmall),
              Text('${_fmtQty(_n(item['quantity']))} ${item['unit'] ?? ''}', style: DText.meta.copyWith(fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}

class _LabourRow extends StatelessWidget {
  const _LabourRow({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: DSpace.x5, vertical: DSpace.x2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${item['label'] ?? ''}', style: DText.body.copyWith(fontSize: 14)),
                  Text('${_fmtQty(_n(item['quantity']))} ${item['unit'] ?? ''} × ${_fmtRate(_n(item['rate']))} JOD',
                      style: DText.meta.copyWith(fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(width: DSpace.x3),
            Text(formatJod(_n(item['total'])), style: DText.figureSmall),
          ],
        ),
      );
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text, {this.color = DColors.textMuted});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: DSpace.x1),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 8, end: DSpace.x2),
              child: Container(width: 4, height: 4, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            ),
            Expanded(child: Text(text, style: DText.secondary.copyWith(fontSize: 13))),
          ],
        ),
      );
}
