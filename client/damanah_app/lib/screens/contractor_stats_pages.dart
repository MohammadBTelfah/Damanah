import 'package:material_ui/material_ui.dart';

import '../services/project_service.dart';
import '../widgets/project_card.dart';
import '../widgets/ui.dart';
import 'contractor_work_details_page.dart';
import '../i18n/i18n.dart';

/// Projects assigned to this contractor (in progress, completed, cancelled).
class MyWorksPage extends StatefulWidget {
  const MyWorksPage({super.key});

  @override
  State<MyWorksPage> createState() => _MyWorksPageState();
}

class _MyWorksPageState extends State<MyWorksPage> {
  final _service = ProjectService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _works = [];
  String _filter = 'in_progress';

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
      final list = await _service.getMyProjectsForContractor();
      _works = list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _filter == 'all'
        ? _works
        : _works.where((w) => '${w['status'] ?? ''}'.toLowerCase() == _filter).toList();

    return Scaffold(
      appBar: AppBar(title: Text(tr('My projects'))),
      body: Column(
        children: [
          const SizedBox(height: DSpace.x1),
          DFilterBar(
            options: [
              ('in_progress', tr('In progress')),
              ('completed', tr('Completed')),
              ('cancelled', tr('Cancelled')),
              ('all', tr('All')),
            ],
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
                              SizedBox(height: 80),
                              DEmptyState(
                                icon: Icons.construction_outlined,
                                title: tr('Nothing here yet'),
                                message: tr('Projects show up here once a client accepts your offer'),
                              ),
                            ])
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x1, DSpace.page, DSpace.x8),
                              itemCount: list.length,
                              separatorBuilder: (context, i) => const SizedBox(height: DSpace.x3),
                              itemBuilder: (context, i) {
                                final w = list[i];
                                final owner = w['owner'] is Map ? '${(w['owner'] as Map)['name'] ?? ''}' : '';
                                return FadeRise(
                                  index: i,
                                  child: ProjectCard(
                                    project: {...w, if (owner.isNotEmpty) 'location': owner},
                                    onTap: () async {
                                      await Navigator.push(
                                          context, MaterialPageRoute(builder: (_) => ContractorWorkDetailsPage(project: w)));
                                      _load();
                                    },
                                  ),
                                );
                              },
                            ),
            ),
          ),
        ],
      ),
    );
  }
}
