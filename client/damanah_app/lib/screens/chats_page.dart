import 'package:material_ui/material_ui.dart';

import '../services/chat_service.dart';
import '../widgets/ui.dart';
import 'chat_screen.dart';
import '../i18n/i18n.dart';

/// All my project conversations, newest first.
class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key, this.forContractor = false});
  final bool forContractor;

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  final _service = ChatService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _service.conversations();
      _items = list;
      _error = null;
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _open(Map<String, dynamic> c) async {
    setState(() => c['unread'] = 0);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatScreen(conversationId: '${c['_id']}', initial: c)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Messages'))),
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
                        const SizedBox(height: 80),
                        DEmptyState(
                          icon: Icons.chat_bubble_outline_rounded,
                          title: tr('No conversations yet'),
                          message: widget.forContractor
                              ? tr('Send an offer on a project, then message the client from the project page')
                              : tr('Open a project and tap Message on a contractor\'s offer'),
                        ),
                      ])
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(vertical: DSpace.x2),
                        itemCount: _items.length,
                        separatorBuilder: (_, _) => const Divider(height: 1, indent: DSpace.page + 44 + DSpace.x3),
                        itemBuilder: (_, i) => _Row(c: _items[i], onTap: () => _open(_items[i])),
                      ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.c, required this.onTap});
  final Map<String, dynamic> c;
  final VoidCallback onTap;

  static String _when(dynamic s) {
    final d = DateTime.tryParse('${s ?? ''}')?.toLocal();
    if (d == null) return '';
    final now = DateTime.now();
    if (d.year == now.year && d.month == now.month && d.day == now.day) {
      return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }
    final days = now.difference(d).inDays;
    return days < 7 ? tr('{n}d', {'n': days < 1 ? 1 : days}) : '${d.day}/${d.month}';
  }

  @override
  Widget build(BuildContext context) {
    final peer = c['peer'] is Map ? c['peer'] as Map : const {};
    final project = c['project'] is Map ? c['project'] as Map : const {};
    final last = c['lastMessage'] is Map ? c['lastMessage'] as Map : const {};
    final unread = c['unread'] is num ? (c['unread'] as num).toInt() : 0;
    final mineLast = last['senderRole'] != null && last['senderRole'] != peer['role'];
    final preview = '${last['text'] ?? ''}'.isEmpty ? tr('No messages yet') : '${mineLast ? tr('You: ') : ''}${last['text']}';

    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DSpace.page, vertical: DSpace.x3),
        child: Row(
          children: [
            DAvatar(name: '${peer['name'] ?? '?'}', size: 44),
            const SizedBox(width: DSpace.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text('${peer['name'] ?? tr('Conversation')}',
                          style: unread > 0 ? DText.bodyStrong : DText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    Text(_when(last['at'] ?? c['updatedAt']), style: DText.meta.copyWith(fontSize: 11, color: unread > 0 ? DColors.accent : null)),
                  ]),
                  Text('${project['title'] ?? ''}', style: DText.caption.copyWith(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Row(children: [
                    Expanded(
                      child: Text(preview,
                          style: DText.secondary.copyWith(fontSize: 13, color: unread > 0 ? DColors.text : null),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ),
                    if (unread > 0) ...[
                      const SizedBox(width: DSpace.x2),
                      CountBadge(unread),
                    ],
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small green count pill
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});
  final int count;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 16),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(color: DColors.accent, borderRadius: BorderRadius.circular(8)),
        child: Text(
          count > 99 ? '99+' : '$count',
          textAlign: TextAlign.center,
          style: DText.meta.copyWith(fontSize: 10, color: DColors.onAccent, fontWeight: FontWeight.w500),
        ),
      );
}
