import 'package:flutter/material.dart';
import '../services/session_service.dart';
import '../services/notification_service.dart';
import '../services/project_service.dart'; 
import 'app_drawer.dart';
import 'create_project_flow.dart';
import 'my_projects_page.dart';
import 'contractors_page.dart';
import 'notifications_page.dart';
import 'contracts_page.dart';
import 'project_details_page.dart';
import '../widgets/plan_sketch.dart';
import '../widgets/ui.dart';

String _joinUrl(String base, String path) {
  final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  final p = path.startsWith('/') ? path.substring(1) : path;
  return '$b/$p';
}

String? _getSmartUrl(String? path, String baseUrl) {
  if (path == null || path.trim().isEmpty) return null;
  final s = path.trim();
  if (s.startsWith('http')) return s; // رابط Cloudinary كامل
  return _joinUrl(baseUrl, s); // رابط محلي قديم
}

class ClientHomeScreen extends StatefulWidget {
  final Map<String, dynamic>? user;
  final String baseUrl;
  final Future<void> Function() onRefreshUser;
  final VoidCallback onOpenProfile;

  const ClientHomeScreen({
    super.key,
    required this.user,
    required this.baseUrl,
    required this.onRefreshUser,
    required this.onOpenProfile,
  });

  @override
  State<ClientHomeScreen> createState() => _ClientHomeScreenState();
}

class _ClientHomeScreenState extends State<ClientHomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  Map<String, dynamic>? _userLocal;
  final _notifService = NotificationService();
  final _projectService = ProjectService(); 
  int _unreadCount = 0;
  Future<List<dynamic>>? _tipsFuture;
  Future<List<dynamic>>? _offersFuture; 

  @override
  void initState() {
    super.initState();
    _syncUser();
    _loadUnread();
    _loadData(); 
  }

  @override
  void didUpdateWidget(covariant ClientHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user != widget.user) {
      _syncUser();
    }
  }

  Future<void> _syncUser() async {
    if (widget.user != null) {
      if (mounted) setState(() => _userLocal = widget.user);
      return;
    }
    final u = await SessionService.getUser();
    if (mounted) setState(() => _userLocal = u);
  }

  Future<void> _loadUnread() async {
    try {
      final c = await _notifService.getUnreadCount();
      if (mounted) setState(() => _unreadCount = c);
    } catch (_) {}
  }

  void _loadData() {
    setState(() {
      _tipsFuture = _projectService.getTips();
      _offersFuture = _projectService.getRecentOffers(); 
    });
  }

  Future<void> _openCreate() async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.94,
        minChildSize: 0.7,
        maxChildSize: 0.98,
        builder: (_, sc) => CreateProjectFlow(scrollController: sc),
      ),
    );
    if (done == true && mounted) {
      showDSnack(context, 'Project saved', tone: DTone.positive);
      _loadUnread();
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _userLocal;
    final name = (user?['name'] ?? '').toString();
    final profileUrl = _getSmartUrl(user?['profileImage'], widget.baseUrl);

    return Scaffold(
      key: _scaffoldKey,
      drawer: user == null
          ? null
          : AppDrawer(
              user: user,
              baseUrl: widget.baseUrl,
              onRefreshUser: () async {
                await widget.onRefreshUser();
                await _syncUser();
                await _loadUnread();
              },
            ),
      body: SafeArea(
        child: RefreshIndicator(
          color: DColors.accent,
          backgroundColor: DColors.raised,
          onRefresh: () async {
            await widget.onRefreshUser();
            await _syncUser();
            await _loadUnread();
            _loadData();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x3, DSpace.page, DSpace.x8),
            children: [
              _HomeHeader(
                name: name,
                profileUrl: profileUrl,
                unread: _unreadCount,
                onAvatar: user == null ? null : () => _scaffoldKey.currentState?.openDrawer(),
                onBell: () async {
                  setState(() => _unreadCount = 0);
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsPage()));
                  _loadUnread();
                },
              ),
              const SizedBox(height: DSpace.x6),
              FadeRise(child: DPageTitle('Your building projects', subtitle: 'Plan, estimate, offers and contract in one place')),
              const SizedBox(height: DSpace.x6),

              // The moment: start from a plan
              FadeRise(index: 1, child: _NewProjectCard(onTap: _openCreate)),
              const SizedBox(height: DSpace.x3),

              FadeRise(
                index: 2,
                child: DCard(
                  padding: const EdgeInsets.symmetric(vertical: DSpace.x1),
                  child: Column(
                    children: [
                      _NavRow(
                        icon: Icons.folder_open_rounded,
                        title: 'My projects',
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyProjectsPage())),
                      ),
                      const Divider(height: 1, indent: 68),
                      _NavRow(
                        icon: Icons.description_outlined,
                        title: 'Contracts',
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContractsPage())),
                      ),
                      const Divider(height: 1, indent: 68),
                      _NavRow(
                        icon: Icons.engineering_outlined,
                        title: 'Contractors',
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContractorsPage())),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: DSpace.x8),

              const DSectionHeader('Latest offers'),
              FutureBuilder<List<dynamic>>(
                future: _offersFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const SizedBox(height: 72, child: DLoading());
                  }
                  final offers = (snapshot.data ?? []).take(3).toList();
                  if (offers.isEmpty) {
                    return DCard(
                      child: Row(
                        children: [
                          const DIconBox(Icons.local_offer_outlined),
                          const SizedBox(width: DSpace.x3),
                          Expanded(
                            child: Text('Offers from contractors appear here once a project is open',
                                style: DText.secondary),
                          ),
                        ],
                      ),
                    );
                  }
                  return DCard(
                    padding: const EdgeInsets.symmetric(vertical: DSpace.x1),
                    child: Column(
                      children: [
                        for (var i = 0; i < offers.length; i++) ...[
                          if (i > 0) const Divider(height: 1, indent: 68),
                          _OfferRow(
                            contractor: (offers[i]['contractorName'] ?? 'Contractor').toString(),
                            project: (offers[i]['projectTitle'] ?? 'Project').toString(),
                            price: num.tryParse('${offers[i]['price']}'),
                            imageUrl: _getSmartUrl(offers[i]['contractorImage'], widget.baseUrl),
                            onTap: () {
                              final pid = offers[i]['projectId'];
                              if (pid != null) {
                                Navigator.push(context, MaterialPageRoute(builder: (_) => ProjectDetailsPage(projectId: pid)));
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: DSpace.x8),

              const DSectionHeader('Building tips'),
              SizedBox(
                height: 212,
                child: FutureBuilder<List<dynamic>>(
                  future: _tipsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) return const DLoading();
                    final tips = snapshot.data ?? [];
                    if (tips.isEmpty) return Center(child: Text('No tips yet', style: DText.caption));
                    return ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: tips.length,
                      separatorBuilder: (_, __) => const SizedBox(width: DSpace.x3),
                      itemBuilder: (context, i) {
                        final item = tips[i];
                        return _TipCard(
                          imageUrl: _getSmartUrl(item['imageUrl'], widget.baseUrl) ?? '',
                          title: (item['title'] ?? '').toString(),
                          subtitle: (item['subtitle'] ?? '').toString(),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => TipDetailsPage(tip: item, baseUrl: widget.baseUrl)),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===================== WIDGETS =====================

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.name, this.profileUrl, required this.unread, this.onAvatar, required this.onBell});
  final String name;
  final String? profileUrl;
  final int unread;
  final VoidCallback? onAvatar;
  final VoidCallback onBell;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Pressable(onTap: onAvatar, child: DAvatar(name: name, imageUrl: profileUrl, size: 36)),
        const SizedBox(width: DSpace.x3),
        Expanded(child: Image.asset('assets/images/logo.png', height: 22, alignment: Alignment.centerLeft)),
        Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              tooltip: 'Notifications',
              onPressed: onBell,
              icon: const Icon(Icons.notifications_none_rounded),
            ),
            if (unread > 0)
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(color: DColors.accent, borderRadius: BorderRadius.circular(8)),
                  child: Text(
                    unread > 99 ? '99+' : '$unread',
                    textAlign: TextAlign.center,
                    style: DText.meta.copyWith(fontSize: 10, color: DColors.onAccent, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _NewProjectCard extends StatelessWidget {
  const _NewProjectCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          const SizedBox(height: 150, child: PlanSketch()),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(DSpace.x4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('New project', style: DText.bodyStrong),
                      const SizedBox(height: 2),
                      Text('Upload a plan and get quantities and costs', style: DText.caption),
                    ],
                  ),
                ),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: DColors.accent, borderRadius: BorderRadius.circular(DRadius.control)),
                  child: const Icon(Icons.add_rounded, color: DColors.onAccent, size: 22),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({required this.icon, required this.title, required this.onTap});
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DSpace.x4, vertical: DSpace.x3),
        child: Row(
          children: [
            DIconBox(icon, size: 36),
            const SizedBox(width: DSpace.x4),
            Expanded(child: Text(title, style: DText.body)),
            const Icon(Icons.chevron_right_rounded, size: 20, color: DColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _OfferRow extends StatelessWidget {
  const _OfferRow({required this.contractor, required this.project, this.price, this.imageUrl, this.onTap});
  final String contractor;
  final String project;
  final num? price;
  final String? imageUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DSpace.x4, vertical: DSpace.x3),
        child: Row(
          children: [
            DAvatar(name: contractor, imageUrl: imageUrl, size: 36),
            const SizedBox(width: DSpace.x4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(contractor, style: DText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(project, style: DText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Text(formatJod(price), style: DText.figureSmall),
          ],
        ),
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({required this.imageUrl, required this.title, required this.subtitle, this.onTap});
  final String imageUrl;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: DCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(DRadius.card - 1)),
              child: SizedBox(
                height: 116,
                width: double.infinity,
                child: imageUrl.isEmpty
                    ? const ColoredBox(color: DColors.raised)
                    : Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        cacheWidth: 660,
                        errorBuilder: (context, e, s) => const ColoredBox(color: DColors.raised),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(DSpace.x3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: DText.bodyStrong.copyWith(fontSize: 14)),
                  const SizedBox(height: 2),
                  Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: DText.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TipDetailsPage extends StatelessWidget {
  final Map<String, dynamic> tip;
  final String baseUrl;
  const TipDetailsPage({super.key, required this.tip, required this.baseUrl});

  @override
  Widget build(BuildContext context) {
    final img = _getSmartUrl(tip['imageUrl'], baseUrl) ?? '';
    final title = (tip['title'] ?? 'Tip').toString();
    final content = (tip['content'] ?? '').toString();

    return Scaffold(
      appBar: AppBar(title: const Text('Building tip')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x10),
        children: [
          if (img.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(DRadius.card),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: Image.network(
                  img,
                  fit: BoxFit.cover,
                  cacheWidth: 1200,
                  errorBuilder: (context, e, s) => const ColoredBox(color: DColors.raised),
                ),
              ),
            ),
          const SizedBox(height: DSpace.x6),
          Text(title, style: DText.title),
          const SizedBox(height: DSpace.x4),
          const DimensionLine(),
          const SizedBox(height: DSpace.x4),
          Text(content, style: DText.body.copyWith(height: 1.7, color: DColors.textSecondary)),
        ],
      ),
    );
  }
}
