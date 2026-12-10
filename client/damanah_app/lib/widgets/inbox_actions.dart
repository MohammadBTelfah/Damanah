import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../screens/chats_page.dart';
import '../screens/notifications_page.dart';
import '../services/chat_service.dart';
import '../services/notification_service.dart';
import '../i18n/i18n.dart';

/// Messages and notifications buttons for the home header. Both counts
/// refresh every 30 seconds while the app is open, and after each visit.
class InboxActions extends StatefulWidget {
  const InboxActions({super.key, this.forContractor = false});
  final bool forContractor;

  @override
  State<InboxActions> createState() => InboxActionsState();
}

class InboxActionsState extends State<InboxActions> with WidgetsBindingObserver {
  static const _every = Duration(seconds: 30);
  final _chat = ChatService();
  final _notes = NotificationService();
  int _messages = 0;
  int _notifications = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _timer = Timer.periodic(_every, (_) => _refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer?.cancel();
    if (state == AppLifecycleState.resumed) {
      _refresh();
      _timer = Timer.periodic(_every, (_) => _refresh());
    }
  }

  /// Re-reads both counts now (for pull to refresh)
  Future<void> refresh() => _refresh();

  Future<void> _refresh() async {
    final results = await Future.wait<int>([
      _chat.unreadCount().catchError((_) => _messages),
      _notes.getUnreadCount().catchError((_) => _notifications),
    ]);
    if (!mounted) return;
    if (results[0] != _messages || results[1] != _notifications) {
      setState(() {
        _messages = results[0];
        _notifications = results[1];
      });
    }
  }

  Future<void> _go(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _BadgeButton(
          tooltip: tr('Messages'),
          icon: Icons.chat_bubble_outline_rounded,
          count: _messages,
          onPressed: () => _go(ChatsPage(forContractor: widget.forContractor)),
        ),
        _BadgeButton(
          tooltip: tr('Notifications'),
          icon: Icons.notifications_none_rounded,
          count: _notifications,
          onPressed: () => _go(NotificationsPage(forContractor: widget.forContractor)),
        ),
      ],
    );
  }
}

class _BadgeButton extends StatelessWidget {
  const _BadgeButton({required this.tooltip, required this.icon, required this.count, required this.onPressed});
  final String tooltip;
  final IconData icon;
  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Stack(
        clipBehavior: Clip.none,
        children: [
          IconButton(tooltip: tooltip, onPressed: onPressed, icon: Icon(icon)),
          if (count > 0) PositionedDirectional(end: 6, top: 6, child: IgnorePointer(child: CountBadge(count))),
        ],
      );
}
