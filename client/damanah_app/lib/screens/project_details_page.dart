import 'package:material_ui/material_ui.dart';
import '../widgets/estimate_view.dart';
import 'contract_progress_page.dart';
import '../widgets/ui.dart';
import '../widgets/rating.dart';
import '../widgets/offer_compare.dart';
import '../widgets/what_if_sheet.dart';
import 'chat_screen.dart';
import 'contractor_details_page.dart';
import '../services/project_service.dart';
import '../i18n/i18n.dart';
import '../config/api_config.dart'; // ✅ استيراد ملف الإعدادات

class ProjectDetailsPage extends StatefulWidget {
  final String projectId;
  const ProjectDetailsPage({super.key, required this.projectId});

  @override
  State<ProjectDetailsPage> createState() => _ProjectDetailsPageState();
}

class _ProjectDetailsPageState extends State<ProjectDetailsPage> {
  final _service = ProjectService();

  bool _loading = true;
  bool _downloading = false;
  String? _error;
  Map<String, dynamic>? _data;

  Future<List<dynamic>>? _offersFuture;
  
  // ✅ متغير واحد للتحميل (سواء قبول أو رفض) لتجنب التعارض
  bool _processingOffer = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await _service.getProjectById(widget.projectId);

      final project = (res["project"] is Map)
          ? Map<String, dynamic>.from(res["project"])
          : Map<String, dynamic>.from(res);

      setState(() => _data = project);

      if ((project["status"] ?? "open") == "open") {
        _offersFuture = _service.getProjectOffers(projectId: widget.projectId);
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshOffers() async {
    setState(() {
      _offersFuture = _service.getProjectOffers(projectId: widget.projectId);
    });
  }

  Future<void> _downloadEstimateFile() async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      await _service.openEstimateExcel(projectId: widget.projectId);
    } catch (e) {
      if (!mounted) return;
      showDSnack(context, tr('Download failed: {e}', {'e': e}), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  // ====================== Smart URL Helper ======================
  String _toAbsoluteUrl(String? maybeUrl) {
    if (maybeUrl == null || maybeUrl.trim().isEmpty) return "";
    final v = maybeUrl.trim();
    if (v.startsWith("http")) return v;
    return ApiConfig.join(v);
  }

  @override
  Widget build(BuildContext context) {
    final status = (_data?['status'] ?? '').toString().toLowerCase();
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Project')),
        actions: [
          if (const ['draft', 'open', 'in_progress'].contains(status))
            PopupMenuButton<String>(
              tooltip: tr('More'),
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (v) {
                if (v == 'cancel') _cancelProject();
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'cancel',
                  enabled: !_processingOffer,
                  child: Text(tr('Cancel project'), style: DText.body.copyWith(color: DColors.negative)),
                ),
              ],
            ),
        ],
      ),
      body: _loading
          ? const DLoading()
          : _error != null
              ? DErrorState(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  color: DColors.accent,
                  backgroundColor: DColors.raised,
                  child: _buildContent(),
                ),
    );
  }

  Widget _buildContent() {
    final p = _data ?? {};
    final title = (p['title'] ?? tr('Untitled project')).toString();
    final status = (p['status'] ?? 'open').toString().toLowerCase();
    final location = (p['location'] ?? '').toString();
    final est = p['estimation'] is Map
        ? Map<String, dynamic>.from(p['estimation'])
        : p['estimate'] is Map
            ? Map<String, dynamic>.from(p['estimate'])
            : null;
    final hasEstimate = est != null && ((est['items'] is List && (est['items'] as List).isNotEmpty) || (est['totalCost'] ?? 0) != 0);
    final agreed = p['agreedPrice'];
    var i = 0;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x10),
      children: [
        FadeRise(
          index: i++,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: DText.title),
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: DSpace.x1),
                      Text(location, style: DText.secondary),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: DSpace.x3),
              Padding(padding: const EdgeInsets.only(top: 6), child: DStatus(status)),
            ],
          ),
        ),
        const SizedBox(height: DSpace.x6),

        if (status == 'draft') ...[
          FadeRise(index: i++, child: _buildDraftCard()),
          const SizedBox(height: DSpace.x3),
        ],

        if (agreed is num && agreed > 0) ...[
          FadeRise(
            index: i++,
            child: DCard(
              child: DFigure(label: tr('Agreed price'), value: formatJod(agreed, withUnit: false), unit: tr('JOD'), large: true),
            ),
          ),
          const SizedBox(height: DSpace.x3),
          if (status == 'in_progress' || status == 'completed') ...[
            FadeRise(index: i++, child: ProgressEntry(projectId: '${p['_id']}')),
            const SizedBox(height: DSpace.x3),
          ],
        ],

        FadeRise(
          index: i++,
          child: hasEstimate
              ? EstimateView(
                  estimation: est,
                  onDownload: _downloadEstimateFile,
                  downloading: _downloading,
                  onTryOptions: const ['draft', 'open', 'in_progress'].contains(status)
                      ? () => _openWhatIf(Map<String, dynamic>.from(est), status)
                      : null,
                )
              : DCard(
                  child: Row(
                    children: [
                      DIconBox(Icons.calculate_outlined),
                      SizedBox(width: DSpace.x3),
                      Expanded(child: Text(tr('No estimate yet'), style: TextStyle(color: DColors.textSecondary))),
                    ],
                  ),
                ),
        ),

        const SizedBox(height: DSpace.x8),
        DSectionHeader(tr('Details')),
        FadeRise(index: i++, child: _buildInfoCard(p)),

        if (p['planAnalysis'] is Map) ...[
          const SizedBox(height: DSpace.x8),
          DSectionHeader(tr('Read from your plan')),
          FadeRise(index: i++, child: _buildPlanAnalysisCard(Map<String, dynamic>.from(p['planAnalysis']))),
        ],

        if (p['contractor'] is Map) ...[
          const SizedBox(height: DSpace.x8),
          DSectionHeader(tr('Contractor')),
          _buildContractorCard(Map<String, dynamic>.from(p['contractor'])),
        ],

        if (status == 'open') ...[
          const SizedBox(height: DSpace.x8),
          DSectionHeader(tr('Offers'), action: tr('Refresh'), onAction: _refreshOffers),
          _buildOffersSection(),
        ],
      ],
    );
  }

  Widget _buildInfoCard(Map<String, dynamic> p) {
    String v(dynamic x, [String suffix = '']) =>
        (x == null || '$x'.trim().isEmpty) ? '—' : '$x$suffix';
    String cap(dynamic x) {
      final s = (x ?? '').toString().replaceAll('_', ' ');
      return s.isEmpty ? '—' : s[0].toUpperCase() + s.substring(1);
    }

    final desc = (p['description'] ?? '').toString();
    return DCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DInfoRow(tr('Floor area'), v(p['area'], ' m²'), mono: true),
          DInfoRow(tr('Floors'), v(p['floors']), mono: true),
          if (p['plotArea'] != null) DInfoRow(tr('Plot area'), v(p['plotArea'], ' m²'), mono: true),
          DInfoRow(tr('Building type'), cap(p['buildingType'])),
          DInfoRow(tr('Finishing'), cap(p['finishingLevel'])),
          if (desc.isNotEmpty) ...[
            const DDivider(),
            Text(desc, style: DText.secondary.copyWith(height: 1.5)),
          ],
        ],
      ),
    );
  }

  Widget _buildPlanAnalysisCard(Map<String, dynamic> pa) {
    // Normalized shape (utils/planAnalysis.js); old projects use "openings.*".
    final openings = pa['openings'] is Map ? pa['openings'] as Map : const {};
    final windows = (pa['windows'] ?? openings['windows'] ?? const {}) as Map;
    final doors = (pa['internalDoors'] ?? openings['internalDoors'] ?? const {}) as Map;
    final voids = (pa['voids'] ?? openings['voids'] ?? const {}) as Map;
    final voidArea = voids['area'] ?? voids['totalVoidArea'];
    final walls = pa['wallLengthTotal'] ?? pa['wallPerimeterLinear'] ?? pa['wallPerimeter'];
    final notes = pa['notes'] is List ? (pa['notes'] as List).map((e) => '$e').toList() : <String>[];

    final cells = <(String, String)>[
      (tr('Area'), '${pa['totalArea'] ?? '—'} m²'),
      (tr('Floors'), '${pa['floors'] ?? 1}'),
      (tr('Walls'), '${walls ?? '—'} m'),
      (tr('Ceiling'), '${pa['ceilingHeight'] ?? pa['ceilingHeightDefault'] ?? 3.0} m'),
      (tr('Rooms'), '${pa['rooms'] ?? '—'}'),
      (tr('Bathrooms'), '${pa['bathrooms'] ?? '—'}'),
      (tr('Windows'), '${windows['count'] ?? pa['windowsCount'] ?? '—'}'),
      (tr('Doors'), '${doors['count'] ?? pa['internalDoorsCount'] ?? '—'}'),
      if (voidArea is num && voidArea > 0) (tr('Voids'), '$voidArea m²'),
    ];

    return DCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(builder: (context, c) {
            final w = (c.maxWidth - DSpace.x3 * 2) / 3;
            return Wrap(
              spacing: DSpace.x3,
              runSpacing: DSpace.x4,
              children: [
                for (final (label, value) in cells)
                  SizedBox(
                    width: w,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: DText.caption.copyWith(fontSize: 12)),
                        const SizedBox(height: 2),
                        Text(value, style: DText.meta.copyWith(color: DColors.text, fontSize: 14)),
                      ],
                    ),
                  ),
              ],
            );
          }),
          if (notes.isNotEmpty) ...[
            const DDivider(),
            for (final n in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: DSpace.x1),
                child: Text(n, style: DText.caption),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildContractorCard(Map<String, dynamic> c) {
    final name = (c['name'] ?? tr('Contractor')).toString();
    final phone = (c['phone'] ?? '').toString();
    final email = (c['email'] ?? '').toString();
    final img = _toAbsoluteUrl(c['profileImageUrl'] ?? c['profileImage']);
    return DCard(
      child: Row(
        children: [
          DAvatar(name: name, imageUrl: img.isEmpty ? null : img, size: 44),
          const SizedBox(width: DSpace.x4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: DText.bodyStrong),
                DRating(avg: c['ratingAvg'], count: c['ratingCount'], completed: c['completedProjects']),
                if (phone.isNotEmpty) Text(phone, style: DText.meta),
                if (email.isNotEmpty) Text(email, style: DText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          if (c['_id'] != null)
            IconButton(
              tooltip: tr('Message'),
              icon: const Icon(Icons.chat_bubble_outline_rounded, color: DColors.accent),
              onPressed: () => openProjectChat(context, projectId: widget.projectId, contractorId: '${c['_id']}'),
            ),
        ],
      ),
    );
  }

  Widget _buildOffersSection() {
    return FutureBuilder<List<dynamic>>(
      future: _offersFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const SizedBox(height: 96, child: DLoading());
        }
        if (snap.hasError) return DErrorState(message: '${snap.error}', onRetry: _refreshOffers);
        final offers = snap.data ?? [];
        if (offers.isEmpty) {
          return DCard(
            child: Row(
              children: [
                DIconBox(Icons.inbox_outlined),
                SizedBox(width: DSpace.x3),
                Expanded(
                  child: Text(tr('No offers yet. Contractors see your project now that it is open'),
                      style: TextStyle(color: DColors.textSecondary)),
                ),
              ],
            ),
          );
        }
        // Pending offers first, cheapest first
        final sorted = offers.whereType<Map>().toList()
          ..sort((a, b) {
            final pa = a['status'] == 'pending' ? 0 : 1, pb = b['status'] == 'pending' ? 0 : 1;
            if (pa != pb) return pa - pb;
            return (_numOf(a['price']) ?? 0).compareTo(_numOf(b['price']) ?? 0);
          });
        final pending = sorted.where((o) => o['status'] == 'pending').toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (pending.length >= 2) ...[
              DSecondaryButton(
                label: tr('Compare {length} offers side by side', {'length': pending.length}),
                icon: Icons.table_chart_outlined,
                onPressed: _processingOffer ? null : () => _openCompare(pending),
              ),
              const SizedBox(height: DSpace.x3),
            ],
            for (var i = 0; i < sorted.length; i++) ...[
              if (i > 0) const SizedBox(height: DSpace.x3),
              FadeRise(index: i, child: _buildOfferCard(sorted[i])),
            ],
          ],
        );
      },
    );
  }

  static num? _numOf(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}');

  // Offers include labour, so compare them with materials + labour when the estimate has it
  num? get _estimateTotal {
    final e = _data?['estimation'];
    if (e is! Map) return null;
    final g = _numOf(e['grandTotal']);
    return (g != null && g > 0) ? g : _numOf(e['totalCost']);
  }

  Future<void> _openWhatIf(Map<String, dynamic> est, String status) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: DColors.card,
      builder: (_) => WhatIfSheet(
        projectId: widget.projectId,
        estimation: est,
        canSave: status == 'draft' || status == 'open',
      ),
    );
    if (saved == true && mounted) {
      showDSnack(context, tr('Estimate updated'), tone: DTone.positive);
      await _load();
    }
  }

  Future<void> _openCompare(List<Map> pending) async {
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DColors.card,
      builder: (_) => OfferCompareSheet(offers: pending, estimate: _estimateTotal),
    );
    if (id == null || !mounted) return;
    final offer = pending.firstWhere((o) => '${o['_id'] ?? o['id']}' == id, orElse: () => const {});
    final name = offer['contractor'] is Map ? '${offer['contractor']['name'] ?? tr('this contractor')}' : tr('this contractor');
    final ok = await confirmDialog(context,
        title: tr('Accept {amount} from {name}?', {'amount': formatJod(_numOf(offer['price'])), 'name': name}),
        message: tr('The other pending offers are declined and the contract is created.'),
        confirm: tr('Accept'));
    if (ok) await _acceptOffer(id);
  }

  Widget _buildOfferCard(dynamic o) {
    final m = o as Map;
    final id = (m['_id'] ?? m['id']).toString();
    final price = m['price'] is num ? m['price'] as num : num.tryParse('${m['price']}');
    final msg = (m['message'] ?? '').toString();
    final contractor = m['contractor'] is Map ? m['contractor'] as Map : const {};
    final name = (contractor['name'] ?? tr('Contractor')).toString();
    final img = _toAbsoluteUrl(contractor['profileImage']);
    final offerStatus = (m['status'] ?? 'pending').toString().toLowerCase();
    final est = _estimateTotal;
    final pct = pctVsEstimate(price, est);
    final diff = pct == null ? null : pctLabel(pct);
    final months = _numOf(m['durationMonths']);

    return DCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DAvatar(name: name, imageUrl: img.isEmpty ? null : img, size: 36),
              const SizedBox(width: DSpace.x3),
              Expanded(
                child: Pressable(
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => ContractorDetailsPage(contractor: Map<String, dynamic>.from(contractor)))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: DText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                      DRating(avg: contractor['ratingAvg'], count: contractor['ratingCount'], completed: contractor['completedProjects']),
                    ],
                  ),
                ),
              ),
              if (offerStatus != 'pending') DStatus(offerStatus),
              if (contractor['_id'] != null)
                IconButton(
                  tooltip: tr('Message {name}', {'name': name}),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20, color: DColors.accent),
                  onPressed: () => openProjectChat(context, projectId: widget.projectId, contractorId: '${contractor['_id']}'),
                ),
            ],
          ),
          const SizedBox(height: DSpace.x4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatJod(price), style: DText.figure),
              const Spacer(),
              if (diff != null)
                Text(diff, style: DText.meta.copyWith(
                    color: priceSignal(price, est) == PriceSignal.veryLow ? DColors.warning : null)),
            ],
          ),
          const SizedBox(height: DSpace.x1),
          Text(months == null ? tr('Completion time not given') : tr('Completes in {p1}', {'p1': monthsLabel(months)}), style: DText.caption),
          if (offerStatus == 'pending') OfferPriceNote(price: price, estimate: est),
          if (msg.isNotEmpty) ...[
            const SizedBox(height: DSpace.x3),
            Text(msg, style: DText.secondary.copyWith(fontSize: 14, height: 1.5)),
          ],
          if (offerStatus == 'pending') ...[
            const SizedBox(height: DSpace.x4),
            Row(
              children: [
                Expanded(
                  child: DSecondaryButton(
                    label: tr('Reject'),
                    onPressed: _processingOffer ? null : () => _rejectOffer(id),
                  ),
                ),
                const SizedBox(width: DSpace.x3),
                Expanded(
                  child: DPrimaryButton(
                    label: tr('Accept'),
                    loading: _processingOffer,
                    onPressed: _processingOffer ? null : () => _acceptOffer(id),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  bool _publishing = false;

  // A draft is invisible to contractors until it is published or sent to one of them.
  Widget _buildDraftCard() {
    return DCard(
      borderColor: DColors.accent.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            const Icon(Icons.visibility_off_outlined, size: 18, color: DColors.accent),
            const SizedBox(width: DSpace.x2),
            Expanded(child: Text(tr('Contractors cannot see this draft yet'), style: DText.bodyStrong)),
          ]),
          const SizedBox(height: DSpace.x1),
          Text(tr('Publish it to get offers from every verified contractor, or send it to one you choose'),
              style: DText.caption),
          const SizedBox(height: DSpace.x4),
          DPrimaryButton(
            label: tr('Publish to all contractors'),
            loading: _publishing,
            onPressed: _publishing ? null : _publish,
          ),
          const SizedBox(height: DSpace.x2),
          DSecondaryButton(label: tr('Send to one contractor'), icon: Icons.person_outline, onPressed: _publishing ? null : _pickContractor),
        ],
      ),
    );
  }

  Future<void> _publish() async {
    setState(() => _publishing = true);
    try {
      await _service.publishProject(projectId: widget.projectId);
      if (!mounted) return;
      showDSnack(context, tr('Published. Contractors can now send offers'), tone: DTone.positive);
      await _load();
    } catch (e) {
      if (mounted) showDSnack(context, e.toString().replaceFirst('Exception: ', ''), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _pickContractor() async {
    setState(() => _publishing = true);
    List<dynamic> list = const [];
    try {
      list = await _service.getContractors();
    } catch (e) {
      if (mounted) showDSnack(context, e.toString().replaceFirst('Exception: ', ''), tone: DTone.negative);
    }
    if (!mounted) return;
    setState(() => _publishing = false);
    if (list.isEmpty) return showDSnack(context, tr('No verified contractors yet'));

    final picked = await showModalBottomSheet<Map>(
      context: context,
      backgroundColor: DColors.card,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x5, DSpace.page, DSpace.x3),
                child: Text(tr('Choose a contractor'), style: DText.heading),
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(DSpace.x2, 0, DSpace.x2, DSpace.x4),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, color: DColors.hairline),
                  itemBuilder: (_, i) {
                    final c = list[i] is Map ? list[i] as Map : const {};
                    final name = '${c['name'] ?? tr('Contractor')}';
                    return ListTile(
                      leading: DAvatar(name: name, size: 36),
                      title: Text(name, style: DText.body),
                      subtitle: DRating(avg: c['ratingAvg'], count: c['ratingCount'], completed: c['completedProjects']),
                      trailing: const Icon(Icons.chevron_right_rounded, color: DColors.textMuted),
                      onTap: () => Navigator.pop(ctx, c),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final name = '${picked['name'] ?? tr('this contractor')}';
    final ok = await confirmDialog(context,
        title: tr('Send to {name}?', {'name': name}), message: tr('Only this contractor will see the project and can send an offer.'), confirm: tr('Send'));
    if (!ok) return;
    setState(() => _publishing = true);
    try {
      await _service.assignContractor(projectId: widget.projectId, contractorId: '${picked['_id']}');
      if (!mounted) return;
      showDSnack(context, tr('Sent to {name}', {'name': name}), tone: DTone.positive);
      await _load();
    } catch (e) {
      if (mounted) showDSnack(context, e.toString().replaceFirst('Exception: ', ''), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _acceptOffer(String offerId) async {
    setState(() => _processingOffer = true);
    try {
      await _service.acceptOffer(projectId: widget.projectId, offerId: offerId);
      if (!mounted) return;
      showDSnack(context, tr('Offer accepted. The contract is ready under Progress and payments'), tone: DTone.positive);
      _load();
    } catch (e) {
      if (!mounted) return;
      showDSnack(context, e.toString(), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _processingOffer = false);
    }
  }

  Future<void> _cancelProject() async {
    final ok = await confirmDialog(context,
        title: tr('Cancel this project?'),
        message: tr('Pending offers are rejected and any active contract is cancelled. This cannot be undone.'),
        confirm: tr('Cancel project'),
        danger: true);
    if (!ok) return;

    setState(() => _processingOffer = true);
    try {
      await _service.cancelProject(projectId: widget.projectId);
      if (!mounted) return;
      showDSnack(context, tr('Project cancelled'));
      _load();
    } catch (e) {
      if (!mounted) return;
      showDSnack(context, e.toString(), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _processingOffer = false);
    }
  }

  Future<void> _rejectOffer(String offerId) async {
    final ok = await confirmDialog(context,
        title: tr('Reject this offer?'),
        message: tr('The contractor is told. Your project stays open for other offers.'),
        confirm: tr('Reject'),
        danger: true);
    if (!ok) return;

    setState(() => _processingOffer = true);
    try {
      final msg = await _service.rejectOffer(projectId: widget.projectId, offerId: offerId);

      if (!mounted) return;
      showDSnack(context, msg);
      _load(); 
    } catch (e) {
      if (!mounted) return;
      showDSnack(context, e.toString(), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _processingOffer = false);
    }
  }

}
