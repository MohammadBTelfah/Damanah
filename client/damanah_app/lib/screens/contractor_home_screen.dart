import 'package:flutter/material.dart';
import '../widgets/project_card.dart';
import '../widgets/ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/session_service.dart';
import '../services/project_service.dart';
import '../services/contract_service.dart';
import '../services/jcca_news_service.dart';
import '../services/notification_service.dart';
import 'app_drawer.dart';
import 'contractor_project_details_page.dart';
import 'contractor_stats_pages.dart';
import 'my_contracts_page.dart';
import 'my_offers_page.dart';
import 'contractor_notifications_page.dart';

String _joinUrl(String base, String path) {
  final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  final p = path.startsWith('/') ? path.substring(1) : path;
  return '$b/$p';
}

class ContractorHomeScreen extends StatefulWidget {
  final Map<String, dynamic>? user;
  final String baseUrl;
  final Future<void> Function() onRefreshUser;

  const ContractorHomeScreen({
    super.key,
    required this.user,
    required this.baseUrl,
    required this.onRefreshUser,
  });

  @override
  State<ContractorHomeScreen> createState() => _ContractorHomeScreenState();
}

class _ContractorHomeScreenState extends State<ContractorHomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  final ProjectService _projectService = ProjectService();
  final ContractService _contractService = ContractService();
  final JccaNewsService _newsService = JccaNewsService();

  // State
  Map<String, dynamic>? _userLocal;
  Future<List<dynamic>>? _availableProjectsFuture;
  Future<List<Map<String, dynamic>>>? _newsFuture;

  // Stats
  int _worksCount = 0;
  int _offersCount = 0;
  int _contractsCount = 0;
  bool _loadingStats = true;

  // Notifications
  int _unreadNotifications = 0;
  bool _loadingNotiCount = true;

  @override
  void initState() {
    super.initState();
    _syncUserAndLoad();
    _loadNews();
    _loadDashboardStats();
    _loadNotificationCount();
  }

  @override
  void didUpdateWidget(covariant ContractorHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user != widget.user) {
      _syncUserAndLoad();
    }
  }

  Future<void> _syncUserAndLoad() async {
    final u = widget.user ?? await SessionService.getUser();
    if (!mounted) return;
    setState(() => _userLocal = u);
    
    // ✅✅✅ FILTER LOGIC ADDED HERE ✅✅✅
    setState(() {
      _availableProjectsFuture = _projectService.getAvailableProjectsForContractor().then((list) {
        // Filter out projects that are already active/completed (i.e., have contracts)
        return list.where((p) {
          final status = (p['status'] ?? "").toString().toLowerCase();
          // Keep only 'open' or 'pending' (pending usually means direct request not yet accepted)
          // Hide 'in_progress', 'active', 'completed', 'cancelled'
          return status == 'open' || status == 'pending';
        }).toList();
      });
    });
  }

  Future<void> _loadDashboardStats() async {
    if (!mounted) return;
    setState(() => _loadingStats = true);

    int works = 0;
    int offers = 0;
    int contracts = 0;

    try {
      final res = await _projectService.getMyProjectsForContractor();
      works = res.length;
    } catch (_) {}

    try {
      final res = await _contractService.getMyContracts();
      contracts = res.length;
    } catch (_) {}

    try {
      final res = await _projectService.getMyOffers();
      offers = res.length;
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _worksCount = works;
      _contractsCount = contracts;
      _offersCount = offers;
      _loadingStats = false;
    });
  }

  Future<void> _loadNotificationCount() async {
    if (!mounted) return;
    setState(() => _loadingNotiCount = true);

    try {
      final list = await NotificationService().getMyNotifications();
      final unread = list.where((n) => (n is Map && n['read'] == false)).length;

      if (!mounted) return;
      setState(() {
        _unreadNotifications = unread;
        _loadingNotiCount = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _unreadNotifications = 0;
        _loadingNotiCount = false;
      });
    }
  }

  void _loadNews() {
    setState(() {
      _newsFuture = _newsService.fetchNews(limit: 5);
    });
  }

  Future<void> _refreshAll() async {
    await widget.onRefreshUser();
    await _syncUserAndLoad();
    _loadNews();
    await _loadDashboardStats();
    await _loadNotificationCount();
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _openProjectDetails(String projectId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ContractorProjectDetailsPage(projectId: projectId),
      ),
    ).then((_) => _refreshAll()); // Refresh list when coming back
  }

  @override
  Widget build(BuildContext context) {
    final user = _userLocal;
    final name = (user?['name'] ?? '').toString();
    final raw = (user?['profileImage'] ?? '').toString().trim();
    final img = raw.isEmpty ? null : (raw.startsWith('http') ? raw : _joinUrl(widget.baseUrl, raw));
    final status = (user?['contractorStatus'] ?? '').toString().toLowerCase();

    return Scaffold(
      key: _scaffoldKey,
      drawer: user == null
          ? null
          : AppDrawer(
              user: user,
              baseUrl: widget.baseUrl,
              onRefreshUser: () async {
                await widget.onRefreshUser();
                await _syncUserAndLoad();
              },
            ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshAll,
          color: DColors.accent,
          backgroundColor: DColors.raised,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x3, DSpace.page, DSpace.x8),
            children: [
              Row(
                children: [
                  Pressable(
                    onTap: user == null ? null : () => _scaffoldKey.currentState?.openDrawer(),
                    child: DAvatar(name: name, imageUrl: img, size: 36),
                  ),
                  const SizedBox(width: DSpace.x3),
                  Expanded(child: Image.asset('assets/images/logo.png', height: 22, alignment: Alignment.centerLeft)),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconButton(
                        tooltip: 'Notifications',
                        icon: const Icon(Icons.notifications_none_rounded),
                        onPressed: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => const ContractorNotificationsPage()));
                          _loadNotificationCount();
                        },
                      ),
                      if (!_loadingNotiCount && _unreadNotifications > 0)
                        Positioned(
                          right: 6,
                          top: 6,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 16),
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(color: DColors.accent, borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              _unreadNotifications > 99 ? '99+' : '$_unreadNotifications',
                              textAlign: TextAlign.center,
                              style: DText.meta.copyWith(fontSize: 10, color: DColors.onAccent),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: DSpace.x6),
              const FadeRise(child: DPageTitle('Overview', subtitle: 'Open projects, your offers and active work')),
              if (status == 'pending' || status == 'rejected') ...[
                const SizedBox(height: DSpace.x4),
                DCard(
                  color: DColors.raised,
                  child: Row(
                    children: [
                      Icon(status == 'pending' ? Icons.hourglass_empty_rounded : Icons.error_outline_rounded,
                          size: 20, color: DColors.warning),
                      const SizedBox(width: DSpace.x3),
                      Expanded(
                        child: Text(
                          status == 'pending'
                              ? 'Your licence is being reviewed. You can send offers once it is approved'
                              : 'Your licence was not approved. Contact support to update it',
                          style: DText.secondary.copyWith(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: DSpace.x6),
              FadeRise(
                index: 1,
                child: DCard(
                  padding: EdgeInsets.zero,
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        _statCell('Projects', _worksCount,
                            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyWorksPage()))),
                        const VerticalDivider(width: 1),
                        _statCell('Offers', _offersCount,
                            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyOffersPage()))),
                        const VerticalDivider(width: 1),
                        _statCell('Contracts', _contractsCount,
                            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyContractsPage()))),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: DSpace.x8),
              const DSectionHeader('Open projects'),
              FutureBuilder<List<dynamic>>(
                future: _availableProjectsFuture,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) return const SizedBox(height: 120, child: DLoading());
                  if (snap.hasError) return DErrorState(message: '${snap.error}', onRetry: _syncUserAndLoad);
                  final list = (snap.data ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
                  if (list.isEmpty) {
                    return const DEmptyState(
                      icon: Icons.inbox_outlined,
                      title: 'No open projects right now',
                      message: 'New projects appear here as soon as clients publish them',
                    );
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0) const SizedBox(height: DSpace.x3),
                        FadeRise(
                          index: i + 2,
                          child: ProjectCard(
                            project: list[i],
                            onTap: () => _openProjectDetails('${list[i]['_id'] ?? list[i]['id']}'),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: DSpace.x8),
              const DSectionHeader('Industry news'),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _newsFuture,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) return const SizedBox(height: 72, child: DLoading());
                  final news = (snap.data ?? []).take(4).toList();
                  if (news.isEmpty) return Text('No news right now', style: DText.caption);
                  return DCard(
                    padding: const EdgeInsets.symmetric(vertical: DSpace.x1),
                    child: Column(
                      children: [
                        for (var i = 0; i < news.length; i++) ...[
                          if (i > 0) const Divider(height: 1, indent: DSpace.x4),
                          Pressable(
                            onTap: () => _openUrl('${news[i]['link'] ?? ''}'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: DSpace.x4, vertical: DSpace.x3),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text('${news[i]['title'] ?? ''}',
                                        style: DText.body.copyWith(fontSize: 14), maxLines: 2, overflow: TextOverflow.ellipsis),
                                  ),
                                  const SizedBox(width: DSpace.x3),
                                  const Icon(Icons.north_east_rounded, size: 16, color: DColors.textMuted),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statCell(String label, int value, VoidCallback onTap) => Expanded(
        child: Pressable(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(DSpace.x4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: DText.caption.copyWith(fontSize: 12)),
                const SizedBox(height: DSpace.x1),
                Text(_loadingStats ? '—' : '$value', style: DText.figure),
              ],
            ),
          ),
        ),
      );
}
