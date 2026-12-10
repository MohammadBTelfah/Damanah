import 'package:material_ui/material_ui.dart';

import '../services/dispute_service.dart';
import 'auth_layout.dart' show DField;
import 'ui.dart';
import '../i18n/i18n.dart';

Map<String, String> get _reasons => {
  'quality': tr('Work quality'),
  'delay': tr('Delay'),
  'payment': tr('Payment'),
  'scope': tr('Scope of work'),
  'other': tr('Other'),
};

Map<String, String> get _who => {'client': tr('Client'), 'contractor': tr('Contractor'), 'admin': tr('Damanah team')};

String _statusLabel(String s) => switch (s) {
      'open' => tr('Waiting for review'),
      'in_review' => tr('In review'),
      'resolved' => tr('Resolved'),
      'rejected' => tr('Closed'),
      _ => s,
    };

Color _statusColor(String s) => switch (s) {
      'open' => DColors.warning,
      'in_review' => DColors.accent,
      'resolved' => DColors.positive,
      _ => DColors.textMuted,
    };

String _date(dynamic s) {
  final d = DateTime.tryParse('${s ?? ''}')?.toLocal();
  return d == null ? '' : '${d.day}/${d.month}/${d.year}';
}

/// Problems on this contract: list, report a new one, follow the replies and the decision.
class DisputesSection extends StatefulWidget {
  const DisputesSection({super.key, required this.projectId, required this.stages, required this.canReport});
  final String projectId;
  final List<Map<String, dynamic>> stages;
  final bool canReport;

  @override
  State<DisputesSection> createState() => _DisputesSectionState();
}

class _DisputesSectionState extends State<DisputesSection> {
  final _svc = DisputeService();
  List<Map<String, dynamic>>? _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _svc.forProject(widget.projectId);
      if (mounted) setState(() => _items = list);
    } catch (_) {
      if (mounted) setState(() => _items = const []);
    }
  }

  Future<void> _report() async {
    final created = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DColors.card,
      builder: (_) => _ReportSheet(projectId: widget.projectId, stages: widget.stages),
    );
    if (created != null && mounted) {
      showDSnack(context, tr('Sent. The Damanah team will review it'), tone: DTone.positive);
      _load();
    }
  }

  Future<void> _open(Map<String, dynamic> d) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DColors.card,
      builder: (_) => _DisputeSheet(dispute: d),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DSectionHeader(tr('Problems'), action: widget.canReport ? tr('Report a problem') : null, onAction: widget.canReport ? _report : null),
        const SizedBox(height: DSpace.x3),
        if (items == null)
          const SizedBox(height: 48, child: DLoading())
        else if (items.isEmpty)
          Text(
            widget.canReport
                ? tr('If something goes wrong with the work, a stage or a payment, report it here and the Damanah team will step in')
                : tr('No problems were reported on this contract'),
            style: DText.secondary,
          )
        else
          ...items.map((d) => Padding(
                padding: const EdgeInsets.only(bottom: DSpace.x2),
                child: Pressable(
                  onTap: () => _open(d),
                  child: DCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_reasons[d['reason']] ?? tr('Problem')}${d['milestoneTitle'] != null ? ' · ${tr('${d['milestoneTitle']}')}' : ''}',
                                style: DText.bodyStrong,
                              ),
                              const SizedBox(height: 2),
                              Text('${d['description'] ?? ''}', style: DText.secondary, maxLines: 2, overflow: TextOverflow.ellipsis),
                              const SizedBox(height: DSpace.x1),
                              Text(
                                '${d['openedByRole'] == 'client' ? tr('By the client') : tr('By the contractor')} · ${_date(d['createdAt'])}',
                                style: DText.meta.copyWith(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: DSpace.x3),
                        Text(_statusLabel('${d['status']}'), style: DText.caption.copyWith(color: _statusColor('${d['status']}'))),
                      ],
                    ),
                  ),
                ),
              )),
      ],
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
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

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.projectId, required this.stages});
  final String projectId;
  final List<Map<String, dynamic>> stages;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _desc = TextEditingController();
  String? _reason;
  String? _stageId;
  bool _sending = false;

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      final d = await DisputeService().open(
        projectId: widget.projectId,
        reason: _reason!,
        description: _desc.text.trim(),
        milestoneId: _stageId,
      );
      if (mounted) Navigator.pop(context, d);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showDSnack(context, e.toString().replaceFirst('Exception: ', ''), tone: DTone.negative);
      }
    }
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: DColors.accentSoft,
        backgroundColor: DColors.raised,
        side: const BorderSide(color: DColors.hairline),
        labelStyle: DText.caption.copyWith(color: selected ? DColors.text : DColors.textSecondary),
        showCheckmark: false,
      );

  @override
  Widget build(BuildContext context) {
    final ok = _reason != null && _desc.text.trim().length >= 10 && !_sending;
    return _Frame(
      title: tr('Report a problem'),
      children: [
        Text(tr('The Damanah team reads it, can ask both sides for details, then writes a decision'), style: DText.secondary),
        const SizedBox(height: DSpace.x5),
        Text(tr('What is it about'), style: DText.label),
        const SizedBox(height: DSpace.x2),
        Wrap(
          spacing: DSpace.x2,
          runSpacing: DSpace.x2,
          children: _reasons.entries.map((e) => _chip(e.value, _reason == e.key, () => setState(() => _reason = e.key))).toList(),
        ),
        if (widget.stages.isNotEmpty) ...[
          const SizedBox(height: DSpace.x5),
          Text(tr('Stage, if it is about one'), style: DText.label),
          const SizedBox(height: DSpace.x2),
          Wrap(
            spacing: DSpace.x2,
            runSpacing: DSpace.x2,
            children: [
              _chip(tr('Whole project'), _stageId == null, () => setState(() => _stageId = null)),
              ...widget.stages.map((s) => _chip('${s['title']}', _stageId == '${s['_id']}', () => setState(() => _stageId = '${s['_id']}'))),
            ],
          ),
        ],
        const SizedBox(height: DSpace.x5),
        DField(
          label: tr('What happened'),
          controller: _desc,
          hint: tr('Dates, what was agreed and what you see now'),
          maxLines: 5,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: DSpace.x5),
        DPrimaryButton(label: _sending ? tr('Sending…') : tr('Send report'), onPressed: ok ? _send : null),
      ],
    );
  }
}

class _DisputeSheet extends StatefulWidget {
  const _DisputeSheet({required this.dispute});
  final Map<String, dynamic> dispute;

  @override
  State<_DisputeSheet> createState() => _DisputeSheetState();
}

class _DisputeSheetState extends State<_DisputeSheet> {
  late Map<String, dynamic> _d = widget.dispute;
  final _reply = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      final d = await DisputeService().reply('${_d['_id']}', _reply.text.trim());
      _reply.clear();
      if (mounted) setState(() => _d = d);
    } catch (e) {
      if (mounted) showDSnack(context, e.toString().replaceFirst('Exception: ', ''), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = '${_d['status']}';
    final open = status == 'open' || status == 'in_review';
    final comments = (_d['comments'] as List? ?? const []).whereType<Map>().toList();
    return _Frame(
      title: '${_reasons[_d['reason']] ?? tr('Problem')}${_d['milestoneTitle'] != null ? ' · ${tr('${_d['milestoneTitle']}')}' : ''}',
      children: [
        Text(_statusLabel(status), style: DText.caption.copyWith(color: _statusColor(status))),
        const SizedBox(height: DSpace.x3),
        Text('${_d['description'] ?? ''}', style: DText.body),
        Text('${_d['openedByRole'] == 'client' ? tr('By the client') : tr('By the contractor')} · ${_date(_d['createdAt'])}', style: DText.meta.copyWith(fontSize: 11)),
        if (!open && '${_d['resolution'] ?? ''}'.isNotEmpty) ...[
          const SizedBox(height: DSpace.x4),
          DCard(
            color: DColors.raised,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${tr('Decision by the Damanah team')} · ${_date(_d['resolvedAt'])}', style: DText.label),
                const SizedBox(height: DSpace.x1),
                Text('${_d['resolution']}', style: DText.body),
              ],
            ),
          ),
        ],
        const SizedBox(height: DSpace.x5),
        Text(tr('Replies'), style: DText.label),
        const SizedBox(height: DSpace.x2),
        if (comments.isEmpty) Text(tr('No replies yet'), style: DText.secondary),
        ...comments.map((c) => Padding(
              padding: const EdgeInsets.only(bottom: DSpace.x3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${_who[c['byRole']] ?? ''} · ${_date(c['createdAt'])}',
                      style: DText.meta.copyWith(fontSize: 11, color: c['byRole'] == 'admin' ? DColors.accent : null)),
                  Text('${c['text']}', style: DText.body),
                ],
              ),
            )),
        if (open) ...[
          const SizedBox(height: DSpace.x2),
          DField(label: tr('Your reply'), controller: _reply, maxLines: 3, onChanged: (_) => setState(() {})),
          const SizedBox(height: DSpace.x3),
          DSecondaryButton(
            label: _sending ? tr('Sending…') : tr('Send reply'),
            icon: Icons.send_rounded,
            onPressed: _reply.text.trim().isEmpty || _sending ? null : _send,
          ),
        ],
      ],
    );
  }
}
