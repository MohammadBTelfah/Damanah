import 'package:material_ui/material_ui.dart';

import 'rating.dart';
import 'ui.dart';
import '../i18n/i18n.dart';

num? _n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}');

/// How an offer's price sits against the project's estimate.
enum PriceSignal { none, normal, veryLow, veryHigh }

/// Below -25%: likely missing scope or cheaper materials. Above +30%: worth asking why.
const kLowThreshold = -25;
const kHighThreshold = 30;

int? pctVsEstimate(num? price, num? estimate) {
  if (price == null || estimate == null || estimate <= 0) return null;
  return ((price - estimate) / estimate * 100).round();
}

PriceSignal priceSignal(num? price, num? estimate) {
  final p = pctVsEstimate(price, estimate);
  if (p == null) return PriceSignal.none;
  if (p <= kLowThreshold) return PriceSignal.veryLow;
  if (p >= kHighThreshold) return PriceSignal.veryHigh;
  return PriceSignal.normal;
}

String pctLabel(int? p) => p == null ? '—' : (p == 0 ? tr('Same as estimate') : '${p > 0 ? '+' : ''}$p% vs estimate');

String monthsLabel(dynamic v) {
  final m = _n(v)?.toInt();
  if (m == null || m <= 0) return tr('Not given');
  return m == 1 ? tr('1 month') : tr('{m} months', {'m': m});
}

/// Short note under an offer when its price is far from the estimate.
class OfferPriceNote extends StatelessWidget {
  const OfferPriceNote({super.key, required this.price, required this.estimate});
  final num? price;
  final num? estimate;

  @override
  Widget build(BuildContext context) {
    final s = priceSignal(price, estimate);
    if (s != PriceSignal.veryLow && s != PriceSignal.veryHigh) return const SizedBox.shrink();
    final low = s == PriceSignal.veryLow;
    final color = low ? DColors.warning : DColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(top: DSpace.x3),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: DColors.raised,
          borderRadius: BorderRadius.circular(DRadius.control),
          border: Border(left: BorderSide(color: color, width: 2)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DSpace.x3, vertical: DSpace.x2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(low ? Icons.warning_amber_rounded : Icons.info_outline_rounded, size: 16, color: color),
              const SizedBox(width: DSpace.x2),
              Expanded(
                child: Text(
                  low
                      ? tr('Much lower than the estimate. Ask what is included and which materials before accepting')
                      : tr('Well above the estimate. Ask what the extra covers'),
                  style: DText.caption.copyWith(color: low ? DColors.text : DColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Side-by-side comparison of pending offers. Pops with the offer id to accept, or null.
class OfferCompareSheet extends StatelessWidget {
  const OfferCompareSheet({super.key, required this.offers, required this.estimate});
  final List<Map> offers;
  final num? estimate;

  static const _colW = 156.0;
  static const _labelW = 104.0;

  Map get _c => const {};
  Map _contractor(Map o) => o['contractor'] is Map ? o['contractor'] as Map : _c;

  // Index of the best offer for a metric, or -1 when it does not tell offers apart.
  int _best(List<num?> values, {required bool lowerWins}) {
    var best = -1;
    num? bv;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == null) continue;
      if (bv == null || (lowerWins ? v < bv : v > bv)) {
        bv = v;
        best = i;
      }
    }
    final ties = values.where((v) => v != null && v == bv).length;
    return ties == 1 ? best : -1;
  }

  @override
  Widget build(BuildContext context) {
    final prices = offers.map((o) => _n(o['price'])).toList();
    // A suspiciously low price does not win "lowest price"
    final fairPrices = [
      for (final o in offers)
        priceSignal(_n(o['price']), estimate) == PriceSignal.veryLow ? null : _n(o['price'])
    ];
    final months = offers.map((o) => _n(o['durationMonths'])).toList();
    final ratings = offers.map((o) => (_n(_contractor(o)['ratingCount']) ?? 0) > 0 ? _n(_contractor(o)['ratingAvg']) : null).toList();
    final done = offers.map((o) => _n(_contractor(o)['completedProjects'])).toList();

    final bestPrice = _best(fairPrices, lowerWins: true);
    final bestTime = _best(months, lowerWins: true);
    final bestRating = _best(ratings, lowerWins: false);
    final bestDone = _best(done.map((d) => (d ?? 0) > 0 ? d : null).toList(), lowerWins: false);

    Widget cell(Widget child, {bool best = false, double h = 52}) => Container(
          width: _colW,
          height: h,
          padding: const EdgeInsets.symmetric(horizontal: DSpace.x3),
          alignment: AlignmentDirectional.centerStart,
          decoration: BoxDecoration(
            color: best ? DColors.accentSoft : null,
            border: const Border(bottom: BorderSide(color: DColors.hairline)),
          ),
          child: child,
        );
    Widget label(String t, {double h = 52}) => Container(
          width: _labelW,
          height: h,
          alignment: AlignmentDirectional.centerStart,
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: DColors.hairline))),
          child: Text(t, style: DText.caption),
        );
    Text bestText(String t, bool best, {TextStyle? style}) =>
        Text(t, style: (style ?? DText.body).copyWith(color: best ? DColors.accent : null), maxLines: 2, overflow: TextOverflow.ellipsis);

    const nameH = 64.0;
    final rows = <(String, double, Widget Function(int))>[
      (tr('Price'), 52, (i) => cell(bestText(formatJod(prices[i]), i == bestPrice, style: DText.figureSmall), best: i == bestPrice)),
      (tr('Vs estimate'), 52, (i) {
        final p = pctVsEstimate(prices[i], estimate);
        final s = priceSignal(prices[i], estimate);
        return cell(Row(children: [
          if (s == PriceSignal.veryLow) const Padding(padding: EdgeInsetsDirectional.only(end: 4), child: Icon(Icons.warning_amber_rounded, size: 14, color: DColors.warning)),
          Flexible(child: Text(p == null ? '—' : '${p > 0 ? '+' : ''}$p%', style: DText.meta.copyWith(color: s == PriceSignal.veryLow ? DColors.warning : DColors.textSecondary))),
        ]));
      }),
      (tr('Completion'), 52, (i) => cell(bestText(monthsLabel(months[i]), i == bestTime), best: i == bestTime)),
      (tr('Rating'), 52, (i) {
        final c = _contractor(offers[i]);
        return cell(DRating(avg: c['ratingAvg'], count: c['ratingCount']), best: i == bestRating);
      }),
      (tr('Completed'), 52, (i) => cell(bestText(tr('{p1} projects', {'p1': done[i]?.toInt() ?? 0}), i == bestDone), best: i == bestDone)),
      (tr('Message'), 88, (i) {
        final msg = '${offers[i]['message'] ?? ''}'.trim();
        return cell(Text(msg.isEmpty ? '—' : msg, style: DText.caption, maxLines: 3, overflow: TextOverflow.ellipsis), h: 88);
      }),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x5, 0, DSpace.x4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: DSpace.page),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Compare {length} offers', {'length': offers.length}), style: DText.heading),
                const SizedBox(height: DSpace.x1),
                Text(estimate != null ? tr('Estimate {p1}. Green marks the best in each row', {'p1': formatJod(estimate)}) : tr('Green marks the best in each row'),
                    style: DText.caption),
              ]),
            ),
            const SizedBox(height: DSpace.x4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(children: [
                  label('', h: nameH),
                  for (final r in rows) label(r.$1, h: r.$2),
                ]),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < offers.length; i++)
                          Column(children: [
                            cell(
                              Row(children: [
                                DAvatar(name: '${_contractor(offers[i])['name'] ?? '?'}', size: 28),
                                const SizedBox(width: DSpace.x2),
                                Expanded(
                                  child: Text('${_contractor(offers[i])['name'] ?? tr('Contractor')}',
                                      style: DText.bodyStrong, maxLines: 2, overflow: TextOverflow.ellipsis),
                                ),
                              ]),
                              h: nameH,
                            ),
                            for (final r in rows) r.$3(i),
                            Container(
                              width: _colW,
                              padding: const EdgeInsets.fromLTRB(DSpace.x2, DSpace.x3, DSpace.x2, 0),
                              child: DSecondaryButton(
                                label: tr('Accept'),
                                onPressed: () => Navigator.pop(context, '${offers[i]['_id'] ?? offers[i]['id']}'),
                              ),
                            ),
                          ]),
                        const SizedBox(width: DSpace.page),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
