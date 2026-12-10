import 'package:material_ui/material_ui.dart';
import '../widgets/ui.dart';
import '../widgets/rating.dart';
import '../services/project_service.dart';
import '../config/api_config.dart';
import 'contractor_details_page.dart';
import '../i18n/i18n.dart';

class ContractorsPage extends StatefulWidget {
  const ContractorsPage({super.key});

  @override
  State<ContractorsPage> createState() => _ContractorsPageState();
}

class _ContractorsPageState extends State<ContractorsPage> {
  final _service = ProjectService();

  bool _loading = true;
  String? _error;
  List<dynamic> _contractors = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final list = await _service.getMyContractors();

      if (mounted) {
        setState(() {
          _contractors = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (e.toString().contains('404')) {
            _contractors = [];
          } else {
            _error = e.toString();
          }
          _loading = false;
        });
      }
    }
  }

  String _toAbsoluteUrl(String? maybeUrlOrPath) {
    if (maybeUrlOrPath == null || maybeUrlOrPath.trim().isEmpty) return "";
    final v = maybeUrlOrPath.trim();
    if (v.startsWith("http")) return v;
    return ApiConfig.join(v);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Contractors'))),
      body: RefreshIndicator(
        color: DColors.accent,
        backgroundColor: DColors.raised,
        onRefresh: _load,
        child: _loading
            ? const DLoading()
            : _error != null
                ? ListView(children: [const SizedBox(height: 80), DErrorState(message: _error!, onRetry: _load)])
                : _contractors.isEmpty
                    ? ListView(children: [
                        SizedBox(height: 80),
                        DEmptyState(
                          icon: Icons.engineering_outlined,
                          title: tr('No contractors yet'),
                          message: tr('Contractors you work with appear here once they send you an offer'),
                        ),
                      ])
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x8),
                        children: [
                          FadeRise(
                            child: DCard(
                              padding: const EdgeInsets.symmetric(vertical: DSpace.x1),
                              child: Column(
                                children: [
                                  for (var i = 0; i < _contractors.length; i++) ...[
                                    if (i > 0) const Divider(height: 1, indent: 68),
                                    _row(_contractors[i] is Map ? Map<String, dynamic>.from(_contractors[i]) : <String, dynamic>{}),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
      ),
    );
  }

  Widget _row(Map<String, dynamic> c) {
    final name = (c['name'] ?? tr('Contractor')).toString();
    final img = _toAbsoluteUrl(c['profileImageUrl'] ?? c['profileImage']);
    return Pressable(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ContractorDetailsPage(contractor: c))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DSpace.x4, vertical: DSpace.x3),
        child: Row(
          children: [
            DAvatar(name: name, imageUrl: img.isEmpty ? null : img, size: 36),
            const SizedBox(width: DSpace.x4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: DText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  DRating(avg: c['ratingAvg'], count: c['ratingCount'], completed: c['completedProjects']),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: DColors.textMuted),
          ],
        ),
      ),
    );
  }
}
