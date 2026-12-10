import 'package:material_ui/material_ui.dart';

import '../services/project_service.dart';
import '../widgets/project_card.dart';
import '../widgets/ui.dart';
import 'project_details_page.dart';
import '../i18n/i18n.dart';

class MyProjectsPage extends StatefulWidget {
  const MyProjectsPage({super.key});

  @override
  State<MyProjectsPage> createState() => _MyProjectsPageState();
}

class _MyProjectsPageState extends State<MyProjectsPage> {
  final _service = ProjectService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _projects = [];
  String _filter = 'all';

  static List<(String, String)> get _filters => [
    ('all', tr('All')),
    ('draft', tr('Draft')),
    ('open', tr('Open')),
    ('in_progress', tr('In progress')),
    ('completed', tr('Completed')),
    ('cancelled', tr('Cancelled')),
  ];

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
      final list = await _service.getMyProjects();
      _projects = list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openDetails(Map<String, dynamic> p) async {
    final id = (p['_id'] ?? p['id'] ?? '').toString();
    if (id.isEmpty) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProjectDetailsPage(projectId: id)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filter == 'all'
        ? _projects
        : _projects.where((p) => (p['status'] ?? '').toString().toLowerCase() == _filter).toList();

    return Scaffold(
      appBar: AppBar(title: Text(tr('My projects'))),
      body: Column(
        children: [
          const SizedBox(height: DSpace.x1),
          DFilterBar(options: _filters, selected: _filter, onSelect: (v) => setState(() => _filter = v)),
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
                      : visible.isEmpty
                          ? ListView(children: [
                              const SizedBox(height: 80),
                              DEmptyState(
                                icon: Icons.folder_open_rounded,
                                title: _filter == 'all' ? tr('No projects yet') : tr('Nothing here'),
                                message: _filter == 'all'
                                    ? tr('Start a project from the home screen with your house plan')
                                    : tr('No projects with this status'),
                              ),
                            ])
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x1, DSpace.page, DSpace.x8),
                              itemCount: visible.length,
                              separatorBuilder: (context, i) => const SizedBox(height: DSpace.x3),
                              itemBuilder: (context, i) => FadeRise(
                                index: i,
                                child: ProjectCard(project: visible[i], onTap: () => _openDetails(visible[i])),
                              ),
                            ),
            ),
          ),
        ],
      ),
    );
  }
}
