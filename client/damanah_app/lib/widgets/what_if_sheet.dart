import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/project_service.dart';
import 'ui.dart';
import '../i18n/i18n.dart';

num? _n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}');

/// "What if" for an estimate: switch the type of each material and see the
/// new total at once. Nothing is saved unless the client taps "Use this estimate".
/// Pops with true when the project's estimate was replaced.
class WhatIfSheet extends StatefulWidget {
  const WhatIfSheet({super.key, required this.projectId, required this.estimation, required this.canSave});
  final String projectId;
  final Map<String, dynamic> estimation;
  final bool canSave;

  @override
  State<WhatIfSheet> createState() => _WhatIfSheetState();
}

class _WhatIfSheetState extends State<WhatIfSheet> {
  final _service = ProjectService();
  late final Map<String, String> _original; // materialId -> variantKey
  late final Map<String, String> _choice;
  List<Map<String, dynamic>> _materials = [];
  Map<String, dynamic>? _preview;
  bool _loading = true;
  bool _pricing = false;
  bool _saving = false;
  String? _error;
  Timer? _debounce;
  int _req = 0;

  List<Map<String, dynamic>> get _items => (widget.estimation['items'] is List ? widget.estimation['items'] as List : const [])
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();

  // Older estimates have no labour, so grandTotal is 0 there
  num _totalOf(Map<String, dynamic> est) {
    final g = _n(est['grandTotal']) ?? 0;
    return g > 0 ? g : (_n(est['totalCost']) ?? 0);
  }

  bool get _changed => _choice.entries.any((e) => _original[e.key] != e.value);

  @override
  void initState() {
    super.initState();
    _original = {
      for (final i in _items)
        if (i['materialId'] != null && i['variantKey'] != null) '${i['materialId']}': '${i['variantKey']}',
    };
    _choice = Map.of(_original);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final all = await _service.getMaterials();
      final byId = {for (final m in all.whereType<Map>()) '${m['_id']}': Map<String, dynamic>.from(m)};
      // Keep the estimate's order; only materials that still exist and have a choice to make
      _materials = [
        for (final id in _original.keys)
          if (byId[id] != null) byId[id]!,
      ];
      // Price the current choice too, so labour shows even on estimates made before it existed
      await _price();
    } catch (e) {
      _error = '$e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, String>> get _selections => [
        for (final e in _choice.entries) {'materialId': e.key, 'variantKey': e.value},
      ];

  Future<void> _price() async {
    final id = ++_req;
    setState(() => _pricing = true);
    try {
      final est = await _service.previewEstimate(projectId: widget.projectId, selections: _selections);
      if (!mounted || id != _req) return;
      setState(() {
        _preview = est;
        _error = null;
      });
    } catch (e) {
      if (!mounted || id != _req) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted && id == _req) setState(() => _pricing = false);
    }
  }

  void _pick(String materialId, String key) {
    if (_choice[materialId] == key) return;
    setState(() => _choice[materialId] = key);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _price);
  }

  void _reset() {
    setState(() => _choice
      ..clear()
      ..addAll(_original));
    _price();
  }

  Future<void> _save() async {
    final ok = await confirmDialog(context,
        title: tr('Use this estimate?'),
        message: tr('Your project estimate is replaced with these materials. Contractors see the new figures.'),
        confirm: tr('Use it'));
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      await _service.estimateProject(projectId: widget.projectId, selections: _selections);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      showDSnack(context, tr('Could not save: {e}', {'e': e}), tone: DTone.negative);
      setState(() => _saving = false);
    }
  }

  Map<String, dynamic>? _previewLine(String materialId) {
    final list = _preview?['items'];
    if (list is! List) return null;
    for (final i in list.whereType<Map>()) {
      if ('${i['materialId']}' == materialId) return Map<String, dynamic>.from(i);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final current = _totalOf(widget.estimation);
    final next = _preview == null ? null : _totalOf(_preview!);
    final delta = next == null ? null : next - current;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x5, DSpace.page, DSpace.x3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(child: Text(tr('Try other materials'), style: DText.heading)),
                  if (_changed) TextButton(onPressed: _saving ? null : _reset, child: Text(tr('Reset'))),
                ]),
                Text(tr('Change a type and the total updates. Nothing is saved until you choose to'),
                    style: DText.caption),
                const SizedBox(height: DSpace.x4),
                _TotalsStrip(current: current, next: next, delta: delta, pricing: _pricing, changed: _changed),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const DLoading()
                : _materials.isEmpty
                    ? DErrorState(message: _error ?? tr('No materials to change'), onRetry: _load)
                    : ListView.separated(
                        controller: scroll,
                        padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x3, DSpace.page, DSpace.x5),
                        itemCount: _materials.length,
                        separatorBuilder: (_, _) => const Divider(height: DSpace.x6),
                        itemBuilder: (_, i) => _materialRow(_materials[i]),
                      ),
          ),
          if (_error != null && !_loading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: DSpace.page),
              child: Text(_error!, style: DText.caption.copyWith(color: DColors.negative)),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x3, DSpace.page, DSpace.x4),
              child: widget.canSave
                  ? DPrimaryButton(
                      label: tr('Use this estimate'),
                      loading: _saving,
                      onPressed: (_changed && !_pricing && !_saving && _preview != null) ? _save : null,
                    )
                  : Text(tr('An offer is already accepted, so this is for comparison only'),
                      style: DText.caption, textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }

  Widget _materialRow(Map<String, dynamic> m) {
    final id = '${m['_id']}';
    final variants = (m['variants'] is List ? m['variants'] as List : const []).whereType<Map>().toList();
    final line = _previewLine(id);
    final unit = '${m['unit'] ?? ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text('${m['name'] ?? ''}', style: DText.bodyStrong)),
            if (line != null)
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(formatJod(_n(line['total'])), style: DText.figureSmall),
                Text('${line['quantity']} ${line['unit'] ?? ''}', style: DText.meta.copyWith(fontSize: 11)),
              ]),
          ],
        ),
        const SizedBox(height: DSpace.x2),
        Wrap(
          spacing: DSpace.x2,
          runSpacing: DSpace.x2,
          children: [
            for (final v in variants)
              _VariantChip(
                label: '${v['label'] ?? v['key']}',
                price: '${formatJod(_n(v['pricePerUnit']))} / $unit',
                selected: _choice[id] == '${v['key']}',
                original: _original[id] == '${v['key']}',
                onTap: _saving ? null : () => _pick(id, '${v['key']}'),
              ),
          ],
        ),
      ],
    );
  }
}

class _TotalsStrip extends StatelessWidget {
  const _TotalsStrip({required this.current, required this.next, required this.delta, required this.pricing, required this.changed});
  final num current;
  final num? next;
  final num? delta;
  final bool pricing;
  final bool changed;

  @override
  Widget build(BuildContext context) {
    final pct = (delta != null && current > 0) ? (delta! / current * 100) : null;
    final cheaper = (delta ?? 0) < -0.5;
    final deltaText = delta == null || delta!.abs() < 0.5
        ? tr('Same as now')
        : '${delta! > 0 ? '+' : '−'}${formatJod(delta!.abs())} (${pct! > 0 ? '+' : '−'}${pct.abs().toStringAsFixed(1)}%)';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DColors.raised,
        borderRadius: BorderRadius.circular(DRadius.control),
        border: Border.all(color: DColors.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(DSpace.x4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: DFigure(label: tr('Now'), value: formatJod(current, withUnit: false), unit: tr('JOD'))),
            const Padding(
              padding: EdgeInsetsDirectional.only(bottom: 6, start: DSpace.x2, end: DSpace.x2),
              child: Icon(Icons.arrow_forward_rounded, size: 16, color: DColors.textMuted),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                DFigure(
                  label: changed ? tr('With your changes') : tr('Total'),
                  value: next == null ? '—' : formatJod(next, withUnit: false),
                  unit: tr('JOD'),
                  accent: changed && cheaper,
                ),
                const SizedBox(height: 2),
                Text(
                  pricing ? tr('Pricing…') : deltaText,
                  style: DText.meta.copyWith(fontSize: 11, color: cheaper ? DColors.positive : DColors.textSecondary),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _VariantChip extends StatelessWidget {
  const _VariantChip({required this.label, required this.price, required this.selected, required this.original, this.onTap});
  final String label;
  final String price;
  final bool selected;
  final bool original;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: DMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: DSpace.x3, vertical: DSpace.x2),
          decoration: BoxDecoration(
            color: selected ? DColors.accentSoft : DColors.raised,
            borderRadius: BorderRadius.circular(DRadius.control),
            border: Border.all(color: selected ? DColors.accent : DColors.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(original ? tr('{label} · now', {'label': label}) : label,
                  style: DText.body.copyWith(fontSize: 13, color: selected ? DColors.accent : DColors.text)),
              Text(price, style: DText.meta.copyWith(fontSize: 11)),
            ],
          ),
        ),
      );
}
