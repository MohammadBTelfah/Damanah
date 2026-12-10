import 'package:material_ui/material_ui.dart';

import '../services/project_service.dart';
import '../widgets/project_card.dart';
import '../widgets/ui.dart';
import 'contractor_project_details_page.dart';
import '../i18n/i18n.dart';

class MyOffersPage extends StatefulWidget {
  const MyOffersPage({super.key});

  @override
  State<MyOffersPage> createState() => _MyOffersPageState();
}

class _MyOffersPageState extends State<MyOffersPage> {
  final _service = ProjectService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _offers = [];
  String _filter = 'all';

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
      final list = await _service.getMyOffers();
      _offers = list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      final m = e.toString();
      _error = m.contains('(401)') ? tr('Your session ended. Log in again') : m;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _filter == 'all'
        ? _offers
        : _offers.where((o) => '${o['status'] ?? 'pending'}'.toLowerCase() == _filter).toList();

    return Scaffold(
      appBar: AppBar(title: Text(tr('My offers'))),
      body: Column(
        children: [
          const SizedBox(height: DSpace.x1),
          DFilterBar(
            options: [('all', tr('All')), ('pending', tr('Pending')), ('accepted', tr('Accepted')), ('rejected', tr('Rejected'))],
            selected: _filter,
            onSelect: (v) => setState(() => _filter = v),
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
                                icon: Icons.local_offer_outlined,
                                title: _filter == 'all' ? tr('No offers yet') : tr('Nothing here'),
                                message: _filter == 'all' ? tr('Open a project from the overview and send your price') : null,
                              ),
                            ])
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x1, DSpace.page, DSpace.x8),
                              itemCount: list.length,
                              separatorBuilder: (context, i) => const SizedBox(height: DSpace.x3),
                              itemBuilder: (context, i) => FadeRise(index: i, child: _offerCard(list[i])),
                            ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _offerCard(Map<String, dynamic> o) {
    final project = o['project'] is Map ? o['project'] as Map : const {};
    final title = '${o['projectTitle'] ?? o['title'] ?? project['title'] ?? tr('Project')}';
    final pid = '${o['projectId'] ?? project['_id'] ?? ''}';
    final raw = o['price'] ?? o['amount'];
    final price = raw is num ? raw : num.tryParse('$raw');
    final status = '${o['status'] ?? 'pending'}';
    final d = DateTime.tryParse('${o['createdAt'] ?? o['date'] ?? ''}')?.toLocal();
    final date = d == null ? '' : '${d.day}/${d.month}/${d.year}';

    return DCard(
      onTap: pid.isEmpty
          ? null
          : () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => ContractorProjectDetailsPage(projectId: pid)));
              _load();
            },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: DText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: DSpace.x3),
              DStatus(status),
            ],
          ),
          const SizedBox(height: DSpace.x3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatJod(price), style: DText.figure),
              const Spacer(),
              if (date.isNotEmpty) Text(tr('Sent {date}', {'date': date}), style: DText.meta),
            ],
          ),
        ],
      ),
    );
  }
}
