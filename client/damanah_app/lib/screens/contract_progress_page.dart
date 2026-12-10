import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../services/progress_service.dart';
import '../services/session_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/rating.dart';
import '../widgets/disputes_section.dart';
import '../widgets/ui.dart';
import '../i18n/i18n.dart';

num _n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
String _id(dynamic v) => '${v is Map ? (v['_id'] ?? v['id']) : v}';

List<String> get _months => monthsShort();
String _date(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  if (d == null) return '';
  return '${d.day} ${_months[d.month - 1]}';
}

String _ago(dynamic v) {
  final d = DateTime.tryParse('${v ?? ''}')?.toLocal();
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return tr('just now');
  if (diff.inHours < 1) return tr('{inMinutes} min ago', {'inMinutes': diff.inMinutes});
  if (diff.inDays < 1) return tr('{inHours} h ago', {'inHours': diff.inHours});
  if (diff.inDays < 7) return tr('{inDays} d ago', {'inDays': diff.inDays});
  return '${_date(v)} ${d.year}';
}

// Stage status: label and colour.
(String, Color) _stageLook(String s) => switch (s) {
      'submitted' => (tr('Waiting for review'), DColors.warning),
      'approved' => (tr('Approved, payment due'), DColors.accent),
      'paid' => (tr('Paid'), DColors.positive),
      'rejected' => (tr('Changes requested'), DColors.negative),
      _ => (tr('Not started'), DColors.textMuted),
    };

Map<String, String> get _actionLabels => {
  'offer_sent': tr('Offer sent'),
  'offer_updated': tr('Offer updated'),
  'offer_accepted': tr('Offer accepted'),
  'offer_rejected': tr('Offer rejected'),
  'contract_created': tr('Contract created'),
  'milestone_submitted': tr('Stage submitted'),
  'milestone_approved': tr('Stage approved'),
  'milestone_rejected': tr('Changes requested'),
  'milestone_paid': tr('Payment recorded'),
  'project_completed': tr('Project completed'),
  'project_cancelled': tr('Project cancelled'),
  'review_created': tr('Review posted'),
  'dispute_opened': tr('Problem reported'),
  'dispute_resolved': tr('Dispute resolved'),
};

/// Contract after signing: payment stages with site photos, approvals,
/// payments, the activity log and (once completed) the client's review.
class ContractProgressPage extends StatefulWidget {
  const ContractProgressPage({super.key, required this.contractId});
  final String contractId;

  @override
  State<ContractProgressPage> createState() => _ContractProgressPageState();
}

class _ContractProgressPageState extends State<ContractProgressPage> {
  final _svc = ProgressService();
  Map<String, dynamic>? _contract;
  List<Map<String, dynamic>> _activity = [];
  Map<String, dynamic>? _review;
  String? _myId;
  String? _error;
  bool _loading = true;
  String? _busyStage; // stage id with an action in flight

  @override
  void initState() {
    super.initState();
    _load();
  }

  Map get _project => _contract?['project'] is Map ? _contract!['project'] as Map : const {};
  String get _projectId => _id(_contract?['project']);
  bool get _isClient => _id(_contract?['client']) == _myId;
  bool get _isActive => '${_contract?['status']}' == 'active';
  bool get _isCompleted => '${_contract?['status']}' == 'completed' || '${_project['status']}' == 'completed';
  List<Map<String, dynamic>> get _stages =>
      (_contract?['milestones'] as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await SessionService.getUser();
      _myId = _id(user);
      _contract = await _svc.getContract(widget.contractId);
      final results = await Future.wait([
        _svc.getActivity(_projectId),
        _svc.getProjectReview(_projectId),
      ]);
      _activity = results[0] as List<Map<String, dynamic>>;
      _review = results[1] as Map<String, dynamic>?;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // Action responses carry the contract unpopulated: keep parties, take stages and status.
  Future<void> _apply(Map<String, dynamic> updated) async {
    _contract = {..._contract!, 'milestones': updated['milestones'], 'status': updated['status']};
    try {
      _activity = await _svc.getActivity(_projectId);
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _run(String stageId, Future<Map<String, dynamic>> Function() action, String done) async {
    setState(() => _busyStage = stageId);
    try {
      await _apply(await action());
      if (mounted) showDSnack(context, done, tone: DTone.positive);
    } catch (e) {
      if (mounted) showDSnack(context, e.toString().replaceFirst('Exception: ', ''), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _busyStage = null);
    }
  }

  Future<void> _submit(Map<String, dynamic> stage) async {
    final result = await showModalBottomSheet<(List<PickedPhoto>, String)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DColors.card,
      builder: (_) => _SubmitSheet(stage: stage),
    );
    if (result == null) return;
    await _run('${stage['_id']}', () => _svc.submitStage(widget.contractId, '${stage['_id']}', result.$1, result.$2),
        tr('Sent to the client for review'));
  }

  Future<void> _approve(Map<String, dynamic> stage) async {
    final ok = await confirmDialog(context,
        title: tr('Approve "{title}"?', {'title': tr('${stage['title']}')}),
        message: tr('You confirm this stage is done as agreed. Its payment of {amount} becomes due.',
            {'amount': formatJod(_n(stage['amount']))}),
        confirm: tr('Approve'));
    if (ok) await _run('${stage['_id']}', () => _svc.approveStage(widget.contractId, '${stage['_id']}'), tr('Stage approved'));
  }

  Future<void> _requestChanges(Map<String, dynamic> stage) async {
    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DColors.card,
      builder: (_) => _NoteSheet(title: tr('Request changes'), hint: tr('What needs to change before you approve?')),
    );
    if (note == null) return;
    await _run('${stage['_id']}', () => _svc.rejectStage(widget.contractId, '${stage['_id']}', note), tr('Sent back to the contractor'));
  }

  Future<void> _markPaid(Map<String, dynamic> stage) async {
    final ok = await confirmDialog(context,
        title: tr('Record payment'),
        message: tr('Record that you paid {amount} for "{title}". Damanah does not move money; this keeps a shared record for both sides.',
            {'amount': formatJod(_n(stage['amount'])), 'title': tr('${stage['title']}')}),
        confirm: tr('Record payment'));
    if (ok) await _run('${stage['_id']}', () => _svc.markStagePaid(widget.contractId, '${stage['_id']}'), tr('Payment recorded'));
  }

  Future<void> _rate() async {
    final contractor = _contract?['contractor'] is Map ? _contract!['contractor'] as Map : const {};
    final review = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DColors.card,
      builder: (_) => _ReviewSheet(projectId: _projectId, contractorName: '${contractor['name'] ?? tr('the contractor')}'),
    );
    if (review != null) {
      setState(() => _review = review);
      try {
        _activity = await _svc.getActivity(_projectId);
        if (mounted) setState(() {});
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Progress'))),
      body: _loading
          ? const DLoading()
          : _error != null
              ? DErrorState(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  color: DColors.accent,
                  backgroundColor: DColors.raised,
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x10),
                    children: [
                      FadeRise(child: _summary()),
                      const SizedBox(height: DSpace.x8),
                      DSectionHeader(tr('Stages')),
                      const SizedBox(height: DSpace.x3),
                      ..._stageList(),
                      const SizedBox(height: DSpace.x8),
                      DisputesSection(projectId: _projectId, stages: _stages, canReport: _isActive || _isCompleted),
                      if (_isCompleted) ...[
                        const SizedBox(height: DSpace.x8),
                        DSectionHeader(tr('Review')),
                        const SizedBox(height: DSpace.x3),
                        _reviewBlock(),
                      ],
                      const SizedBox(height: DSpace.x8),
                      DSectionHeader(tr('Activity')),
                      const SizedBox(height: DSpace.x3),
                      _activityBlock(),
                    ],
                  ),
                ),
    );
  }

  Widget _summary() {
    final total = _n(_contract?['agreedPrice']);
    final stages = _stages;
    final paid = stages.where((s) => s['status'] == 'paid').fold<num>(0, (a, s) => a + _n(s['amount']));
    final approved = stages.where((s) => s['status'] == 'approved').fold<num>(0, (a, s) => a + _n(s['amount']));
    final doneCount = stages.where((s) => s['status'] == 'paid' || s['status'] == 'approved').length;
    final other = _contract![_isClient ? 'contractor' : 'client'];
    final otherName = other is Map ? '${other['name'] ?? ''}' : '';

    return DCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${_project['title'] ?? tr('Project')}',
                    style: DText.heading, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: DSpace.x3),
              DStatus('${_contract?['status'] ?? ''}'),
            ],
          ),
          if (otherName.isNotEmpty) ...[
            const SizedBox(height: DSpace.x1),
            Text('${_isClient ? tr('Contractor') : tr('Client')} · $otherName', style: DText.caption),
          ],
          const SizedBox(height: DSpace.x5),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: DFigure(label: tr('Paid'), value: formatJod(paid, withUnit: false), unit: tr('JOD'), large: true, accent: true)),
              Text(tr('of {p1}', {'p1': formatJod(total)}), style: DText.meta),
            ],
          ),
          const SizedBox(height: DSpace.x4),
          RepaintBoundary(child: _ProgressBar(total: total, paid: paid, approved: approved)),
          const SizedBox(height: DSpace.x3),
          Wrap(
            spacing: DSpace.x4,
            runSpacing: DSpace.x1,
            children: [
              _legend(DColors.positive, tr('Paid')),
              _legend(DColors.accent.withValues(alpha: 0.45), tr('Approved {p1}', {'p1': formatJod(approved)})),
              Text(tr('{doneCount} of {length} stages done', {'doneCount': doneCount, 'length': stages.length}), style: DText.meta),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 6),
        Text(label, style: DText.meta),
      ]);

  List<Widget> _stageList() {
    final stages = _stages;
    if (stages.isEmpty) {
      return [DEmptyState(icon: Icons.flag_outlined, title: tr('No stages on this contract'))];
    }
    // The next stage that can move is the first not approved/paid.
    final nextIdx = stages.indexWhere((s) => s['status'] != 'approved' && s['status'] != 'paid');
    return [
      for (var i = 0; i < stages.length; i++)
        FadeRise(
          index: i + 1,
          child: _StageTile(
            index: i,
            last: i == stages.length - 1,
            stage: stages[i],
            busy: _busyStage == '${stages[i]['_id']}',
            actions: _actionsFor(stages[i], i == nextIdx),
          ),
        ),
    ];
  }

  List<Widget> _actionsFor(Map<String, dynamic> s, bool isNext) {
    if (!_isActive) return const [];
    final status = '${s['status']}';
    if (!_isClient && isNext && (status == 'pending' || status == 'rejected')) {
      return [
        DPrimaryButton(
          label: status == 'rejected' ? tr('Resubmit') : tr('Submit for review'),
          icon: Icons.add_a_photo_outlined,
          onPressed: () => _submit(s),
        ),
      ];
    }
    if (_isClient && status == 'submitted') {
      return [
        DPrimaryButton(label: tr('Approve'), icon: Icons.check_rounded, onPressed: () => _approve(s)),
        const SizedBox(height: DSpace.x2),
        DSecondaryButton(label: tr('Request changes'), onPressed: () => _requestChanges(s)),
      ];
    }
    if (_isClient && status == 'approved') {
      return [DSecondaryButton(label: tr('Record payment'), icon: Icons.payments_outlined, onPressed: () => _markPaid(s))];
    }
    return const [];
  }

  Widget _reviewBlock() {
    if (_review != null) {
      final r = _review!;
      return DCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              DStars(_n(r['overall']), size: 18),
              const SizedBox(width: DSpace.x2),
              Text(_n(r['overall']).toStringAsFixed(1), style: DText.figureSmall),
              const Spacer(),
              Text(_ago(r['createdAt']), style: DText.meta),
            ]),
            const SizedBox(height: DSpace.x3),
            DInfoRow(tr('Quality'), '${r['quality']}/5', mono: true),
            DInfoRow(tr('On time'), '${r['timeliness']}/5', mono: true),
            DInfoRow(tr('Value for price'), '${r['value']}/5', mono: true),
            if ('${r['comment'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: DSpace.x3),
              Text('${r['comment']}', style: DText.secondary),
            ],
          ],
        ),
      );
    }
    if (_isClient) {
      return DCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('How did the contractor do?'), style: DText.bodyStrong),
            const SizedBox(height: DSpace.x1),
            Text(tr('Your rating helps other clients choose'), style: DText.caption),
            const SizedBox(height: DSpace.x4),
            DPrimaryButton(label: tr('Rate the contractor'), icon: Icons.star_outline_rounded, onPressed: _rate),
          ],
        ),
      );
    }
    return Text(tr('The client has not rated this project yet'), style: DText.caption);
  }

  Widget _activityBlock() {
    if (_activity.isEmpty) return Text(tr('Nothing yet'), style: DText.caption);
    return DCard(
      padding: const EdgeInsets.symmetric(horizontal: DSpace.x5, vertical: DSpace.x3),
      child: Column(
        children: [
          for (var i = 0; i < _activity.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: DColors.hairline),
            _ActivityRow(item: _activity[i], myId: _myId),
          ],
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.total, required this.paid, required this.approved});
  final num total, paid, approved;

  @override
  Widget build(BuildContext context) {
    final p = total > 0 ? (paid / total).clamp(0.0, 1.0).toDouble() : 0.0;
    final a = total > 0 ? (approved / total).clamp(0.0, 1.0 - p).toDouble() : 0.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: Row(children: [
          if (p > 0) Expanded(flex: (p * 1000).round(), child: const ColoredBox(color: DColors.positive)),
          if (a > 0) Expanded(flex: (a * 1000).round(), child: ColoredBox(color: DColors.accent.withValues(alpha: 0.45))),
          if (1 - p - a > 0.0005) Expanded(flex: ((1 - p - a) * 1000).round(), child: const ColoredBox(color: DColors.raised)),
        ]),
      ),
    );
  }
}

/// One stage: a numbered marker on a rail, details, photos and the actions for the viewer.
class _StageTile extends StatelessWidget {
  const _StageTile({
    required this.index,
    required this.last,
    required this.stage,
    required this.busy,
    required this.actions,
  });
  final int index;
  final bool last;
  final Map<String, dynamic> stage;
  final bool busy;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final status = '${stage['status']}';
    final (label, color) = _stageLook(status);
    final done = status == 'approved' || status == 'paid';
    final photos = (stage['photos'] as List? ?? const []).whereType<Map>().map((p) => '${p['url']}').toList();
    final contractorNote = '${stage['contractorNote'] ?? ''}';
    final clientNote = '${stage['clientNote'] ?? ''}';
    final when = switch (status) {
      'paid' => tr('Paid {date}', {'date': _date(stage['paidAt'])}),
      'approved' => tr('Approved {date}', {'date': _date(stage['approvedAt'])}),
      'submitted' || 'rejected' => tr('Submitted {date}', {'date': _date(stage['submittedAt'])}),
      _ => '',
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Rail with the stage number
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: done ? DColors.accentSoft : DColors.raised,
                    shape: BoxShape.circle,
                    border: Border.all(color: done ? DColors.accent : DColors.hairlineStrong),
                  ),
                  child: done
                      ? const Icon(Icons.check_rounded, size: 16, color: DColors.accent)
                      : Text('${index + 1}', style: DText.meta.copyWith(color: DColors.textSecondary)),
                ),
                if (!last)
                  Expanded(
                    child: Container(width: 1, color: done ? DColors.accent.withValues(alpha: 0.4) : DColors.hairlineStrong),
                  ),
              ],
            ),
          ),
          const SizedBox(width: DSpace.x3),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : DSpace.x4),
              child: DCard(
                padding: const EdgeInsets.all(DSpace.x4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Text(tr('${stage['title']}'), style: DText.bodyStrong)),
                        const SizedBox(width: DSpace.x3),
                        Text(formatJod(_n(stage['amount'])), style: DText.figureSmall),
                      ],
                    ),
                    const SizedBox(height: DSpace.x1),
                    Row(children: [
                      Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                      const SizedBox(width: 6),
                      Text(label, style: DText.label.copyWith(fontSize: 12)),
                      const Spacer(),
                      Text('${_n(stage['percent'])}%${when.isEmpty ? '' : '  ·  $when'}', style: DText.meta),
                    ]),
                    if (photos.isNotEmpty) ...[
                      const SizedBox(height: DSpace.x3),
                      _PhotoStrip(urls: photos),
                    ],
                    if (contractorNote.isNotEmpty) ...[
                      const SizedBox(height: DSpace.x3),
                      Text(contractorNote, style: DText.secondary),
                    ],
                    if (clientNote.isNotEmpty) ...[
                      const SizedBox(height: DSpace.x3),
                      _ClientNote(note: clientNote, negative: status == 'rejected'),
                    ],
                    if (actions.isNotEmpty) ...[
                      const SizedBox(height: DSpace.x4),
                      if (busy) const SizedBox(height: 44, child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: DColors.accent)))) else ...actions,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClientNote extends StatelessWidget {
  const _ClientNote({required this.note, required this.negative});
  final String note;
  final bool negative;

  @override
  Widget build(BuildContext context) {
    final c = negative ? DColors.negative : DColors.textMuted;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DColors.raised,
        borderRadius: BorderRadius.circular(DRadius.control),
        border: Border(left: BorderSide(color: c, width: 2)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DSpace.x3, vertical: DSpace.x2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Client'), style: DText.meta.copyWith(color: c)),
            const SizedBox(height: 2),
            Text(note, style: DText.secondary),
          ],
        ),
      ),
    );
  }
}

class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({required this.urls});
  final List<String> urls;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: urls.length,
        separatorBuilder: (context, i) => const SizedBox(width: DSpace.x2),
        itemBuilder: (context, i) => Pressable(
          onTap: () => showDialog(
            context: context,
            barrierColor: Colors.black87,
            builder: (ctx) => GestureDetector(
              onTap: () => Navigator.pop(ctx),
              child: InteractiveViewer(child: Center(child: Image.network(urls[i], fit: BoxFit.contain))),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(DRadius.control),
            child: Image.network(
              urls[i],
              width: 72,
              height: 72,
              fit: BoxFit.cover,
              cacheWidth: 216,
              errorBuilder: (context, e, s) => Container(
                width: 72,
                height: 72,
                color: DColors.raised,
                child: const Icon(Icons.broken_image_outlined, size: 18, color: DColors.textMuted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.item, required this.myId});
  final Map<String, dynamic> item;
  final String? myId;

  @override
  Widget build(BuildContext context) {
    final action = '${item['action']}';
    final actor = item['actor'];
    final mine = actor is Map && _id(actor) == myId;
    final who = mine ? tr('You') : (actor is Map ? '${actor['name'] ?? ''}' : '');
    final msg = '${item['message'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DSpace.x3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_actionLabels[action] ?? DStatus.labelOf(action), style: DText.body),
                if (msg.isNotEmpty || who.isNotEmpty)
                  Text([if (who.isNotEmpty) who, if (msg.isNotEmpty) msg].join(' · '),
                      style: DText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: DSpace.x3),
          Text(_ago(item['createdAt']), style: DText.meta),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheets
// ---------------------------------------------------------------------------

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x5, DSpace.page, DSpace.x5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Text(title, style: DText.heading), const SizedBox(height: DSpace.x4), ...children],
          ),
        ),
      ),
    );
  }
}

class _SubmitSheet extends StatefulWidget {
  const _SubmitSheet({required this.stage});
  final Map<String, dynamic> stage;

  @override
  State<_SubmitSheet> createState() => _SubmitSheetState();
}

class _SubmitSheetState extends State<_SubmitSheet> {
  final _note = TextEditingController();
  final _photos = <PickedPhoto>[];
  static const _max = 6;

  bool get _hasOld => (widget.stage['photos'] as List? ?? const []).isNotEmpty;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final files = await ImagePicker().pickMultiImage(maxWidth: 1920, imageQuality: 80, limit: _max - _photos.length);
    for (final f in files.take(_max - _photos.length)) {
      final name = f.name.contains('.') ? f.name : '${f.name}.jpg';
      _photos.add(PickedPhoto(name, await f.readAsBytes()));
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final canSend = _photos.isNotEmpty || _hasOld;
    return _SheetFrame(
      title: widget.stage['title'] == null ? tr('Submit stage') : tr('Submit "{title}"', {'title': tr('${widget.stage['title']}')}),
      children: [
        Text(tr('Add photos of the finished work. The client reviews them before approving the payment.'),
            style: DText.secondary),
        const SizedBox(height: DSpace.x4),
        SizedBox(
          height: 72,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (var i = 0; i < _photos.length; i++) ...[
                Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(DRadius.control),
                    child: Image.memory(_photos[i].bytes, width: 72, height: 72, fit: BoxFit.cover, cacheWidth: 216),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: InkResponse(
                      onTap: () => setState(() => _photos.removeAt(i)),
                      child: const CircleAvatar(radius: 10, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 12, color: Colors.white)),
                    ),
                  ),
                ]),
                const SizedBox(width: DSpace.x2),
              ],
              if (_photos.length < _max)
                Pressable(
                  onTap: _pick,
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: DColors.raised,
                      borderRadius: BorderRadius.circular(DRadius.control),
                      border: Border.all(color: DColors.hairlineStrong),
                    ),
                    child: const Icon(Icons.add_a_photo_outlined, size: 20, color: DColors.textSecondary),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: DSpace.x1),
        Text(_hasOld ? tr('{length}/{max} new · earlier photos stay attached', {'length': _photos.length, 'max': _max}) : tr('{length}/{max} photos', {'length': _photos.length, 'max': _max}),
            style: DText.meta),
        const SizedBox(height: DSpace.x4),
        DField(label: tr('Note for the client'), controller: _note, hint: tr('What was done in this stage'), maxLines: 3),
        const SizedBox(height: DSpace.x5),
        DPrimaryButton(
          label: tr('Send for review'),
          onPressed: canSend ? () => Navigator.pop(context, (_photos, _note.text.trim())) : null,
        ),
      ],
    );
  }
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.title, required this.hint});
  final String title;
  final String hint;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = _c.text.trim().length >= 3;
    return _SheetFrame(
      title: widget.title,
      children: [
        DField(label: tr('Note'), controller: _c, hint: widget.hint, maxLines: 4, onChanged: (_) => setState(() {})),
        const SizedBox(height: DSpace.x5),
        DPrimaryButton(label: tr('Send'), onPressed: ok ? () => Navigator.pop(context, _c.text.trim()) : null),
      ],
    );
  }
}

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.projectId, required this.contractorName});
  final String projectId;
  final String contractorName;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  int _quality = 0, _time = 0, _value = 0;
  final _comment = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      final r = await ProgressService().createReview(widget.projectId,
          quality: _quality, timeliness: _time, value: _value, comment: _comment.text.trim());
      if (mounted) {
        Navigator.pop(context, r);
        showDSnack(context, tr('Thanks for your review'), tone: DTone.positive);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showDSnack(context, e.toString().replaceFirst('Exception: ', ''), tone: DTone.negative);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _quality > 0 && _time > 0 && _value > 0;
    return _SheetFrame(
      title: tr('Rate {contractorName}', {'contractorName': widget.contractorName}),
      children: [
        DStarInput(label: tr('Quality of work'), value: _quality, onChanged: (v) => setState(() => _quality = v)),
        DStarInput(label: tr('On time'), value: _time, onChanged: (v) => setState(() => _time = v)),
        DStarInput(label: tr('Value for price'), value: _value, onChanged: (v) => setState(() => _value = v)),
        const SizedBox(height: DSpace.x4),
        DField(label: tr('Comment'), controller: _comment, hint: tr('Optional, shown on their profile'), maxLines: 3),
        const SizedBox(height: DSpace.x5),
        DPrimaryButton(label: tr('Post review'), loading: _sending, onPressed: ready && !_sending ? _send : null),
      ],
    );
  }
}

/// Row on a project page that opens its contract's progress (looked up on tap).
class ProgressEntry extends StatefulWidget {
  const ProgressEntry({super.key, required this.projectId});
  final String projectId;

  @override
  State<ProgressEntry> createState() => _ProgressEntryState();
}

class _ProgressEntryState extends State<ProgressEntry> {
  bool _busy = false;

  Future<void> _open() async {
    setState(() => _busy = true);
    try {
      final c = await ProgressService().contractForProject(widget.projectId);
      if (!mounted) return;
      if (c == null) {
        showDSnack(context, tr('Stages appear once the contractor creates the contract'));
        return;
      }
      await Navigator.push(context, MaterialPageRoute(builder: (_) => ContractProgressPage(contractId: _id(c))));
    } catch (e) {
      if (mounted) showDSnack(context, e.toString().replaceFirst('Exception: ', ''), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DCard(
      onTap: _busy ? null : _open,
      child: Row(
        children: [
          const DIconBox(Icons.timeline_rounded),
          const SizedBox(width: DSpace.x3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Progress and payments'), style: DText.bodyStrong),
                Text(tr('Stages, site photos and the activity log'), style: DText.caption),
              ],
            ),
          ),
          _busy
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: DColors.accent))
              : const Icon(Icons.chevron_right_rounded, color: DColors.textMuted),
        ],
      ),
    );
  }
}
