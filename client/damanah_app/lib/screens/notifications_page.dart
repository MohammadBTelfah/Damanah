import 'package:material_ui/material_ui.dart';

import '../services/notification_service.dart';
import '../widgets/ui.dart';
import 'chat_screen.dart';
import 'contractor_project_details_page.dart';
import 'project_details_page.dart';
import '../i18n/i18n.dart';

/// Notifications for both roles; the role only decides which project page opens.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, this.forContractor = false});
  final bool forContractor;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final _service = NotificationService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];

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
      final list = await _service.getMyNotifications();
      _items = list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _clearAll() async {
    final ok = await confirmDialog(context,
        title: tr('Clear all notifications?'), message: tr('They are deleted for good.'), confirm: tr('Clear'), danger: true);
    if (!ok) return;
    final backup = List<Map<String, dynamic>>.from(_items);
    setState(() => _items.clear());
    try {
      await _service.clearAll();
    } catch (e) {
      if (!mounted) return;
      setState(() => _items = backup);
      showDSnack(context, tr('Could not clear: {e}', {'e': e}), tone: DTone.negative);
    }
  }

  Future<void> _delete(int index) async {
    final item = _items.removeAt(index);
    setState(() {});
    final id = item['_id']?.toString();
    if (id == null) return;
    final ok = await _service.deleteNotification(id);
    if (!ok && mounted) {
      setState(() => _items.insert(index, item));
      showDSnack(context, tr('Could not delete'), tone: DTone.negative);
    }
  }

  Future<void> _open(Map<String, dynamic> n) async {
    final id = n['_id']?.toString() ?? '';
    if (n['read'] != true) {
      setState(() => n['read'] = true);
      try {
        if (id.isNotEmpty) await _service.markAsRead(id);
      } catch (_) {}
    }
    final chatId = n['conversationId']?.toString() ?? '';
    if (n['type'] == 'chat_message' && chatId.isNotEmpty && mounted) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatScreen(conversationId: chatId)));
      return;
    }
    final pid = n['projectId']?.toString() ?? '';
    if (pid.isEmpty || !mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          widget.forContractor ? ContractorProjectDetailsPage(projectId: pid) : ProjectDetailsPage(projectId: pid),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Notifications')),
        actions: [
          if (_items.isNotEmpty) TextButton(onPressed: _clearAll, child: Text(tr('Clear all'))),
          const SizedBox(width: DSpace.x2),
        ],
      ),
      body: RefreshIndicator(
        color: DColors.accent,
        backgroundColor: DColors.raised,
        onRefresh: _load,
        child: _loading
            ? const DLoading()
            : _error != null
                ? ListView(children: [const SizedBox(height: 80), DErrorState(message: _error!, onRetry: _load)])
                : _items.isEmpty
                    ? ListView(children: [
                        SizedBox(height: 80),
                        DEmptyState(
                          icon: Icons.notifications_none_rounded,
                          title: tr('Nothing new'),
                          message: tr('Offers, contracts and status changes show up here'),
                        ),
                      ])
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x8),
                        itemCount: _items.length,
                        itemBuilder: (context, i) {
                          final n = _items[i];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: DSpace.x2),
                            child: Dismissible(
                              key: ValueKey(n['_id'] ?? i),
                              direction: DismissDirection.endToStart,
                              onDismissed: (_) => _delete(i),
                              background: Container(
                                alignment: AlignmentDirectional.centerEnd,
                                padding: const EdgeInsetsDirectional.only(end: DSpace.x5),
                                decoration: BoxDecoration(
                                  color: DColors.negative.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(DRadius.card),
                                ),
                                child: const Icon(Icons.delete_outline_rounded, color: DColors.negative, size: 20),
                              ),
                              child: FadeRise(index: i < 8 ? i : 0, child: _NotificationTile(n: n, onTap: () => _open(n))),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.n, required this.onTap});
  final Map<String, dynamic> n;
  final VoidCallback onTap;

  static String timeAgo(String? s) {
    final d = DateTime.tryParse(s ?? '')?.toLocal();
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inDays > 6) return '${d.day}/${d.month}';
    if (diff.inDays > 0) return tr('{n}d', {'n': diff.inDays});
    if (diff.inHours > 0) return tr('{n}h', {'n': diff.inHours});
    if (diff.inMinutes > 0) return tr('{n}m', {'n': diff.inMinutes});
    return tr('now');
  }

  @override
  Widget build(BuildContext context) {
    final read = n['read'] == true;
    final body = (n['body'] ?? '').toString();
    return DCard(
      onTap: onTap,
      color: read ? DColors.card : DColors.raised,
      padding: const EdgeInsets.all(DSpace.x4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 7, end: DSpace.x3),
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: read ? Colors.transparent : DColors.accent,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        (n['title'] ?? tr('Notification')).toString(),
                        style: DText.body.copyWith(color: read ? DColors.textSecondary : DColors.text),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: DSpace.x2),
                    Text(timeAgo(n['createdAt']?.toString()), style: DText.meta.copyWith(fontSize: 11)),
                  ],
                ),
                if (body.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(body, style: DText.caption, maxLines: 3, overflow: TextOverflow.ellipsis),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
