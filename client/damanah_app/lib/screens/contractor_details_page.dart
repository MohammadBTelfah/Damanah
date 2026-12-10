import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../services/progress_service.dart';
import '../widgets/rating.dart';
import '../widgets/ui.dart';
import '../i18n/i18n.dart';

class ContractorDetailsPage extends StatelessWidget {
  final Map<String, dynamic> contractor;
  final String? baseUrl;
  const ContractorDetailsPage({super.key, required this.contractor, this.baseUrl});

  /// Jordan numbers in wa.me form: 0778… -> 962778…
  String _toWhatsAppPhone(String phone) {
    var p = phone.replaceAll(RegExp(r'[\s-]+'), '');
    if (p.startsWith('0')) p = '962${p.substring(1)}';
    return p;
  }

  @override
  Widget build(BuildContext context) {
    final c = contractor;
    final name = (c['name'] ?? tr('Contractor')).toString();
    final phone = (c['phone'] ?? '').toString().trim();
    final email = (c['email'] ?? '').toString().trim();
    final specialty = (c['specialty'] ?? c['type'] ?? '').toString();
    final city = (c['city'] ?? '').toString().trim();
    final raw = (c['profileImageUrl'] ?? c['profileImage'] ?? '').toString().trim();
    final img = raw.isEmpty ? null : (raw.startsWith('http') ? raw : ApiConfig.join(raw));

    return Scaffold(
      appBar: AppBar(title: Text(tr('Contractor'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x10),
        children: [
          FadeRise(
            child: Row(
              children: [
                DAvatar(name: name, imageUrl: img, size: 64),
                const SizedBox(width: DSpace.x4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: DText.title),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.verified_outlined, size: 14, color: DColors.accent),
                          const SizedBox(width: DSpace.x1),
                          Text(tr('Licence checked by Damanah'), style: DText.caption.copyWith(fontSize: 12)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: DSpace.x6),
          FadeRise(
            index: 1,
            child: DCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DInfoRow(tr('Phone'), phone.isEmpty ? '—' : phone, mono: true),
                  if (email.isNotEmpty) DInfoRow(tr('E-mail'), email),
                  if (city.isNotEmpty) DInfoRow(tr('City'), city),
                  if (specialty.isNotEmpty) DInfoRow(tr('Specialty'), specialty),
                ],
              ),
            ),
          ),
          if (phone.isNotEmpty) ...[
            const SizedBox(height: DSpace.x6),
            DPrimaryButton(
              label: tr('Call'),
              icon: Icons.call_outlined,
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone), mode: LaunchMode.externalApplication),
            ),
            const SizedBox(height: DSpace.x3),
            Row(
              children: [
                Expanded(
                  child: DSecondaryButton(
                    label: tr('WhatsApp'),
                    icon: Icons.chat_outlined,
                    onPressed: () => launchUrl(Uri.parse('https://wa.me/${_toWhatsAppPhone(phone)}'),
                        mode: LaunchMode.externalApplication),
                  ),
                ),
                const SizedBox(width: DSpace.x3),
                Expanded(
                  child: DSecondaryButton(
                    label: tr('Copy number'),
                    icon: Icons.copy_rounded,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: phone));
                      if (context.mounted) showDSnack(context, tr('Number copied'));
                    },
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: DSpace.x8),
          DSectionHeader(tr('Reviews')),
          const SizedBox(height: DSpace.x3),
          _ReviewsSection(contractorId: '${c['_id'] ?? c['id']}'),
        ],
      ),
    );
  }
}

/// Reputation summary and the latest client reviews.
class _ReviewsSection extends StatefulWidget {
  const _ReviewsSection({required this.contractorId});
  final String contractorId;

  @override
  State<_ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<_ReviewsSection> {
  late final Future<Map<String, dynamic>> _future = ProgressService().getContractorReviews(widget.contractorId);

  static num _n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox(height: 96, child: DLoading());
        }
        if (snap.hasError) return Text(tr('Could not load reviews'), style: DText.caption);
        final summary = snap.data?['summary'] is Map ? snap.data!['summary'] as Map : const {};
        final reviews = (snap.data?['reviews'] as List? ?? const []).whereType<Map>().toList();
        final count = _n(summary['ratingCount']).toInt();
        final done = _n(summary['completedProjects']).toInt();

        if (count == 0) {
          return DCard(
            child: Row(children: [
              const DIconBox(Icons.star_outline_rounded),
              const SizedBox(width: DSpace.x3),
              Expanded(
                child: Text(
                  done > 0 ? tr('{done} completed on Damanah, no reviews yet', {'done': done}) : tr('No reviews yet'),
                  style: DText.secondary,
                ),
              ),
            ]),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_n(summary['ratingAvg']).toStringAsFixed(1), style: DText.figureXL),
                      const SizedBox(height: DSpace.x1),
                      DStars(_n(summary['ratingAvg'])),
                      const SizedBox(height: DSpace.x1),
                      Text(tr(count == 1 ? '{count} review · {done} completed' : '{count} reviews · {done} completed', {'count': count, 'done': done}), style: DText.meta),
                    ],
                  ),
                  const SizedBox(width: DSpace.x6),
                  Expanded(
                    child: Column(children: [
                      _bar(tr('Quality'), _n(summary['quality'])),
                      _bar(tr('On time'), _n(summary['timeliness'])),
                      _bar(tr('Value'), _n(summary['value'])),
                    ]),
                  ),
                ],
              ),
            ),
            for (final r in reviews.take(10)) ...[
              const SizedBox(height: DSpace.x3),
              DCard(
                padding: const EdgeInsets.all(DSpace.x4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      DStars(_n(r['overall'])),
                      const SizedBox(width: DSpace.x2),
                      Expanded(
                        child: Text('${r['clientName'] ?? tr('Client')} · ${r['projectTitle'] ?? ''}',
                            style: DText.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ]),
                    if ('${r['comment'] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(height: DSpace.x2),
                      Text('${r['comment']}', style: DText.secondary),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _bar(String label, num v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        SizedBox(width: 56, child: Text(label, style: DText.meta)),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: (v / 5).clamp(0, 1).toDouble(),
              minHeight: 4,
              backgroundColor: DColors.raised,
              color: DColors.warning,
            ),
          ),
        ),
        const SizedBox(width: DSpace.x2),
        Text(v.toStringAsFixed(1), style: DText.meta),
      ]),
    );
  }
}
