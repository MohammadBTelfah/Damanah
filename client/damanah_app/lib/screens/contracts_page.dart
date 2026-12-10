import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/contract_service.dart';
import '../services/session_service.dart';
import '../widgets/project_card.dart';
import '../widgets/ui.dart';
import 'contract_progress_page.dart';
import '../i18n/i18n.dart';

/// Contracts for either side; the other party is worked out from the signed-in user.
class ContractsPage extends StatefulWidget {
  const ContractsPage({super.key});

  @override
  State<ContractsPage> createState() => _ContractsPageState();
}

class _ContractsPageState extends State<ContractsPage> {
  final _service = ContractService();
  bool _loading = true;
  String? _error;
  String? _myId;
  List<Map<String, dynamic>> _all = [];
  String _tab = 'current';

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
      final user = await SessionService.getUser();
      _myId = (user?['_id'] ?? user?['id'])?.toString();
      final list = await _service.getMyContracts();
      _all = list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    bool current(Map c) => const ['active', 'pending'].contains('${c['status']}'.toLowerCase());
    final list = _all.where((c) => _tab == 'current' ? current(c) : !current(c)).toList();

    return Scaffold(
      appBar: AppBar(title: Text(tr('Contracts'))),
      body: Column(
        children: [
          const SizedBox(height: DSpace.x1),
          DFilterBar(
            options: [('current', tr('Current')), ('history', tr('History'))],
            selected: _tab,
            onSelect: (v) => setState(() => _tab = v),
          ),
          const SizedBox(height: DSpace.x3),
          Expanded(
            child: RefreshIndicator(
              color: DColors.accent,
              backgroundColor: DColors.raised,
              onRefresh: _load,
              child: _loading
                  ? const DLoading()
                  : _error != null
                      ? ListView(children: [const SizedBox(height: 80), DErrorState(message: _error!, onRetry: _load)])
                      : list.isEmpty
                          ? ListView(children: [
                              const SizedBox(height: 80),
                              DEmptyState(
                                icon: Icons.description_outlined,
                                title: _tab == 'current' ? tr('No current contracts') : tr('No past contracts'),
                                message: _tab == 'current' ? tr('A contract is created once an offer is accepted') : null,
                              ),
                            ])
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x1, DSpace.page, DSpace.x8),
                              itemCount: list.length,
                              separatorBuilder: (context, i) => const SizedBox(height: DSpace.x3),
                              itemBuilder: (context, i) =>
                                  FadeRise(index: i, child: ContractCard(contract: list[i], myId: _myId)),
                            ),
            ),
          ),
        ],
      ),
    );
  }
}

class ContractCard extends StatelessWidget {
  const ContractCard({super.key, required this.contract, required this.myId});
  final Map<String, dynamic> contract;
  final String? myId;

  Future<void> _openPdf(BuildContext context) async {
    final url = (contract['contractFile'] ?? '').toString();
    if (url.isEmpty) {
      showDSnack(context, tr('The contract file is not ready yet'));
      return;
    }
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showDSnack(context, tr('Could not open the contract'), tone: DTone.negative);
  }

  String _date(dynamic v) {
    final d = DateTime.tryParse('${v ?? ''}');
    if (d == null) return '—';
    final m = monthsShort();
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final project = contract['project'] is Map ? contract['project'] as Map : const {};
    final client = contract['client'] is Map ? contract['client'] as Map : const {};
    final contractor = contract['contractor'] is Map ? contract['contractor'] as Map : const {};
    final meClient = '${client['_id'] ?? client['id']}' == '$myId';
    final other = meClient ? contractor : client;
    final price = contract['agreedPrice'] is num ? contract['agreedPrice'] as num : num.tryParse('${contract['agreedPrice']}');

    return DCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text('${project['title'] ?? tr('Project')}',
                    style: DText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: DSpace.x3),
              DStatus('${contract['status'] ?? 'active'}'),
            ],
          ),
          const SizedBox(height: DSpace.x4),
          Row(
            children: [
              DAvatar(name: '${other['name'] ?? '?'}', size: 36),
              const SizedBox(width: DSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${other['name'] ?? tr('Unknown')}', style: DText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(meClient ? tr('Contractor') : tr('Client'), style: DText.caption.copyWith(fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const DDivider(),
          Row(
            children: [
              Expanded(child: DFigure(label: tr('Agreed price'), value: formatJod(price, withUnit: false), unit: tr('JOD'))),
              DFigure(label: tr('Start'), value: _date(contract['startDate'])),
            ],
          ),
          const SizedBox(height: DSpace.x4),
          if ('${contract['status']}' != 'cancelled') ...[
            DPrimaryButton(
              label: tr('Progress and payments'),
              icon: Icons.timeline_rounded,
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => ContractProgressPage(contractId: '${contract['_id']}'))),
            ),
            const SizedBox(height: DSpace.x2),
          ],
          DSecondaryButton(label: tr('Open contract'), icon: Icons.picture_as_pdf_outlined, onPressed: () => _openPdf(context)),
        ],
      ),
    );
  }
}
