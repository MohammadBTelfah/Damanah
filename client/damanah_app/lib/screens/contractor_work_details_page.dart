import 'package:material_ui/material_ui.dart';
import '../widgets/estimate_view.dart';
import 'contract_progress_page.dart';
import '../widgets/ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';
import '../services/project_service.dart';
import '../i18n/i18n.dart';

class ContractorWorkDetailsPage extends StatefulWidget {
  final Map<String, dynamic> project;

  const ContractorWorkDetailsPage({super.key, required this.project});

  @override
  State<ContractorWorkDetailsPage> createState() =>
      _ContractorWorkDetailsPageState();
}

class _ContractorWorkDetailsPageState extends State<ContractorWorkDetailsPage> {
  final ProjectService _projectService = ProjectService();

  late String _currentStatus;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.project['status'] ?? "in_progress";
  }

  // ✅ كود استخراج الصورة
String? get _profileUrl {
    final owner = widget.project['owner'];
    if (owner == null || owner is! Map) return null;

    String rawPath = (owner["profileImage"] ?? "").toString().trim();
    if (rawPath.isEmpty) return null;

    // ✅ إذا كان الرابط كاملاً من Cloudinary نرجعه كما هو فوراً
    if (rawPath.startsWith('http')) {
      return rawPath;
    }

    // ✅ للصور القديمة (التوافق مع السيرفر المحلي)
    String cleanPath = rawPath.replaceAll('\\', '/');
    if (cleanPath.startsWith('/')) {
      cleanPath = cleanPath.substring(1);
    }

    final String finalPath = cleanPath.contains('uploads/')
        ? cleanPath
        : "uploads/$cleanPath";

    return ApiConfig.join(finalPath);
  }
  
  Future<void> _changeStatus(String? newStatus) async {
    if (newStatus == null || newStatus == _currentStatus) return;

    setState(() => _isUpdating = true);
    final projectId = (widget.project['_id'] ?? widget.project['id']).toString();

    try {
      await _projectService.updateProjectStatus(
        projectId: projectId,
        newStatus: newStatus,
      );
      setState(() {
        _currentStatus = newStatus;
        _isUpdating = false;
      });
      if (mounted) {
        showDSnack(context, tr('Status updated'), tone: DTone.positive);
      }
    } catch (e) {
      setState(() => _isUpdating = false);
      if (mounted) {
        showDSnack(context, e.toString().replaceFirst('Exception: ', ''), tone: DTone.negative);
      }
    }
  }

  Future<void> _launchUri(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      debugPrint("Could not launch $uri");
    }
  }

  Future<void> _confirmStatus(String status) async {
    final completing = status == 'completed';
    final ok = await confirmDialog(
      context,
      title: completing ? tr('Mark as completed?') : tr('Cancel this project?'),
      message: completing ? tr('The client is told the work is finished.') : tr('The client is told and the contract is cancelled.'),
      confirm: completing ? tr('Mark completed') : tr('Cancel project'),
      danger: !completing,
    );
    if (ok) await _changeStatus(status);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    String cap(dynamic x) {
      final s = (x ?? '').toString().replaceAll('_', ' ');
      return s.isEmpty ? '—' : s[0].toUpperCase() + s.substring(1);
    }

    final title = (p['title'] ?? tr('Project')).toString();
    final location = (p['location'] ?? '').toString();
    final desc = (p['description'] ?? '').toString().trim();
    final pa = p['planAnalysis'] is Map ? p['planAnalysis'] as Map : const {};
    final est = p['estimation'] is Map ? Map<String, dynamic>.from(p['estimation']) : null;
    final hasEst = est != null && est['items'] is List && (est['items'] as List).isNotEmpty;
    final agreed = p['agreedPrice'] is num ? p['agreedPrice'] as num : num.tryParse('${p['agreedPrice']}');
    final owner = p['owner'] is Map ? p['owner'] as Map : const {};
    final clientName = (owner['name'] ?? tr('Client')).toString();
    final clientPhone = (owner['phone'] ?? '').toString().trim();
    final inProgress = _currentStatus == 'in_progress';

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Project')),
        actions: [
          if (inProgress)
            PopupMenuButton<String>(
              tooltip: tr('More'),
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: _confirmStatus,
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'cancelled',
                  child: Text(tr('Cancel project'), style: DText.body.copyWith(color: DColors.negative)),
                ),
              ],
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x10),
        children: [
          FadeRise(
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
                Padding(padding: const EdgeInsets.only(top: 6), child: DStatus(_currentStatus)),
              ],
            ),
          ),
          const SizedBox(height: DSpace.x6),
          if (agreed != null && agreed > 0) ...[
            DCard(child: DFigure(label: tr('Agreed price'), value: formatJod(agreed, withUnit: false), unit: tr('JOD'), large: true)),
            const SizedBox(height: DSpace.x3),
          ],
          if (_currentStatus == 'in_progress' || _currentStatus == 'completed') ...[
            ProgressEntry(projectId: '${p['_id']}'),
            const SizedBox(height: DSpace.x3),
          ],
          if (inProgress) ...[
            DPrimaryButton(
              label: tr('Mark as completed'),
              loading: _isUpdating,
              onPressed: _isUpdating ? null : () => _confirmStatus('completed'),
            ),
            const SizedBox(height: DSpace.x3),
          ],
          const SizedBox(height: DSpace.x5),
          DSectionHeader(tr('Client')),
          DCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    DAvatar(name: clientName, imageUrl: _profileUrl, size: 40),
                    const SizedBox(width: DSpace.x3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(clientName, style: DText.bodyStrong),
                          if (clientPhone.isNotEmpty) Text(clientPhone, style: DText.meta),
                        ],
                      ),
                    ),
                  ],
                ),
                if (clientPhone.isNotEmpty) ...[
                  const SizedBox(height: DSpace.x4),
                  Row(
                    children: [
                      Expanded(
                        child: DSecondaryButton(
                          label: tr('Call'),
                          icon: Icons.call_outlined,
                          onPressed: () => _launchUri(Uri(scheme: 'tel', path: clientPhone)),
                        ),
                      ),
                      const SizedBox(width: DSpace.x3),
                      Expanded(
                        child: DSecondaryButton(
                          label: tr('WhatsApp'),
                          icon: Icons.chat_outlined,
                          onPressed: () {
                            var n = clientPhone.replaceAll(RegExp(r'[\s-]+'), '');
                            if (n.startsWith('0')) n = '962${n.substring(1)}';
                            _launchUri(Uri.parse('https://wa.me/$n'));
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: DSpace.x8),
          DSectionHeader(tr('Details')),
          DCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DInfoRow(tr('Floor area'), p['area'] == null ? '—' : '${p['area']} m²', mono: true),
                DInfoRow(tr('Floors'), '${p['floors'] ?? '—'}', mono: true),
                DInfoRow(tr('Rooms per floor'), '${pa['rooms'] ?? '—'}', mono: true),
                DInfoRow(tr('Bathrooms per floor'), '${pa['bathrooms'] ?? '—'}', mono: true),
                DInfoRow(tr('Building type'), cap(p['buildingType'])),
                DInfoRow(tr('Finishing'), cap(p['finishingLevel'])),
                if (desc.isNotEmpty) ...[
                  const DDivider(),
                  Text(desc, style: DText.secondary.copyWith(height: 1.5)),
                ],
              ],
            ),
          ),
          if (hasEst) ...[
            const SizedBox(height: DSpace.x8),
            DSectionHeader(tr('Estimate')),
            EstimateView(estimation: est),
          ],
        ],
      ),
    );
  }
}
