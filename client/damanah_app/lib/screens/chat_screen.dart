import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/chat_service.dart';
import '../widgets/ui.dart';
import 'contractor_project_details_page.dart';
import 'project_details_page.dart';
import '../i18n/i18n.dart';

/// Opens (or creates) the project conversation and shows it.
/// Clients pass the contractor; contractors pass only the project.
Future<void> openProjectChat(BuildContext context, {required String projectId, String? contractorId}) async {
  try {
    final conv = await ChatService().open(projectId: projectId, contractorId: contractorId);
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatScreen(conversationId: '${conv['_id']}', initial: conv)));
  } catch (e) {
    if (context.mounted) showDSnack(context, '$e', tone: DTone.negative);
  }
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.conversationId, this.initial});
  final String conversationId;
  final Map<String, dynamic>? initial;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  static const _pollEvery = Duration(seconds: 4);

  final _service = ChatService();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  Map<String, dynamic> _conv = {};
  final List<Map<String, dynamic>> _msgs = []; // oldest first
  String _myRole = 'client';
  bool _loading = true;
  bool _hasMore = false;
  bool _loadingOlder = false;
  String? _error;
  Timer? _timer;
  bool _polling = false;

  @override
  void initState() {
    super.initState();
    _conv = Map.of(widget.initial ?? {});
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // Stop polling while the app is in the background
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _poll();
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(_pollEvery, (_) => _poll());
  }

  Future<void> _start() async {
    _syncRole();
    try {
      final b = await _service.messages(widget.conversationId);
      _conv = b.conversation;
      _syncRole();
      _msgs
        ..clear()
        ..addAll(b.messages);
      _hasMore = b.hasMore;
      _error = null;
    } catch (e) {
      _error = '$e';
    }
    if (!mounted) return;
    setState(() => _loading = false);
    _startTimer();
  }

  // The server sends the other side's role; mine is the opposite
  void _syncRole() {
    final peer = _conv['peer'];
    if (peer is Map && peer['role'] != null) _myRole = peer['role'] == 'client' ? 'contractor' : 'client';
  }

  String? get _lastServerTime {
    for (var i = _msgs.length - 1; i >= 0; i--) {
      if (_msgs[i]['pending'] != true && _msgs[i]['createdAt'] != null) return '${_msgs[i]['createdAt']}';
    }
    return null;
  }

  Future<void> _poll() async {
    if (_polling || _loading || !mounted) return;
    _polling = true;
    try {
      final b = await _service.messages(widget.conversationId, after: _lastServerTime);
      if (!mounted || b.messages.isEmpty) return;
      final known = _msgs.map((m) => '${m['_id']}').toSet();
      final fresh = b.messages.where((m) => !known.contains('${m['_id']}')).toList();
      if (fresh.isEmpty) return;
      setState(() {
        // Keep my unsent messages last
        final pending = _msgs.where((m) => m['pending'] == true).toList();
        _msgs
          ..removeWhere((m) => m['pending'] == true)
          ..addAll(fresh)
          ..addAll(pending);
      });
    } catch (_) {
      // Next tick tries again
    } finally {
      _polling = false;
    }
  }

  void _onScroll() {
    // reverse list: the top is maxScrollExtent
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) _loadOlder();
  }

  Future<void> _loadOlder() async {
    if (!_hasMore || _loadingOlder || _msgs.isEmpty) return;
    setState(() => _loadingOlder = true);
    try {
      final b = await _service.messages(widget.conversationId, before: '${_msgs.first['createdAt']}');
      if (!mounted) return;
      setState(() {
        _msgs.insertAll(0, b.messages);
        _hasMore = b.hasMore;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  Future<void> _send([Map<String, dynamic>? retry]) async {
    final text = retry != null ? '${retry['text']}' : _input.text.trim();
    if (text.isEmpty) return;
    final local = retry ??
        {
          '_id': 'local-${DateTime.now().microsecondsSinceEpoch}',
          'senderRole': _myRole,
          'text': text,
          'createdAt': DateTime.now().toUtc().toIso8601String(),
        };
    setState(() {
      local['pending'] = true;
      local.remove('failed');
      if (retry == null) {
        _msgs.add(local);
        _input.clear();
      }
    });
    try {
      final saved = await _service.send(widget.conversationId, text);
      if (!mounted) return;
      setState(() {
        final i = _msgs.indexOf(local);
        final already = _msgs.any((m) => '${m['_id']}' == '${saved['_id']}');
        if (i >= 0) {
          if (already) {
            _msgs.removeAt(i);
          } else {
            _msgs[i] = saved;
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        local['pending'] = false;
        local['failed'] = true;
      });
      showDSnack(context, '$e', tone: DTone.negative);
    }
  }

  void _openProject() {
    final p = _conv['project'];
    final id = p is Map ? '${p['_id']}' : '';
    if (id.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _myRole == 'contractor' ? ContractorProjectDetailsPage(projectId: id) : ProjectDetailsPage(projectId: id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final peer = _conv['peer'] is Map ? _conv['peer'] as Map : const {};
    final project = _conv['project'] is Map ? _conv['project'] as Map : const {};
    final cancelled = project['status'] == 'cancelled';
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Pressable(
          onTap: _openProject,
          child: Row(children: [
            DAvatar(name: '${peer['name'] ?? '?'}', size: 32),
            const SizedBox(width: DSpace.x3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${peer['name'] ?? tr('Conversation')}', style: DText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${project['title'] ?? ''}', style: DText.caption.copyWith(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const DLoading()
                : _error != null && _msgs.isEmpty
                    ? DErrorState(message: _error!, onRetry: () {
                        setState(() => _loading = true);
                        _start();
                      })
                    : _msgs.isEmpty
                        ? DEmptyState(
                            icon: Icons.chat_bubble_outline_rounded,
                            title: tr('No messages yet'),
                            message: _myRole == 'client'
                                ? tr('Ask about the offer, the timeline or what is included')
                                : tr('Ask the client about the plot, access or anything in the plan'),
                          )
                        : ListView.builder(
                            controller: _scroll,
                            reverse: true,
                            padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x3, DSpace.page, DSpace.x3),
                            itemCount: _msgs.length + (_hasMore ? 1 : 0),
                            itemBuilder: (_, i) {
                              if (i == _msgs.length) {
                                return const Padding(padding: EdgeInsets.all(DSpace.x3), child: Center(child: DLoading()));
                              }
                              final idx = _msgs.length - 1 - i;
                              final m = _msgs[idx];
                              final prev = idx > 0 ? _msgs[idx - 1] : null;
                              return _Bubble(
                                m: m,
                                mine: m['senderRole'] == _myRole,
                                showDay: prev == null || !_sameDay(prev['createdAt'], m['createdAt']),
                                grouped: prev != null && prev['senderRole'] == m['senderRole'],
                                onRetry: m['failed'] == true ? () => _send(m) : null,
                              );
                            },
                          ),
          ),
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: cancelled
                ? Padding(
                    padding: const EdgeInsets.all(DSpace.x4),
                    child: Text(tr('This project was cancelled. You can still read the conversation'), style: DText.caption, textAlign: TextAlign.center),
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.x2, DSpace.x2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _input,
                            minLines: 1,
                            maxLines: 5,
                            maxLength: 2000,
                            textInputAction: TextInputAction.newline,
                            decoration: InputDecoration(hintText: tr('Message'), counterText: '', isDense: true),
                          ),
                        ),
                        const SizedBox(width: DSpace.x1),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _input,
                          builder: (_, v, _) => IconButton(
                            tooltip: tr('Send'),
                            onPressed: v.text.trim().isEmpty ? null : () => _send(),
                            icon: Icon(Icons.send_rounded, color: v.text.trim().isEmpty ? DColors.textMuted : DColors.accent),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  static bool _sameDay(dynamic a, dynamic b) {
    final x = DateTime.tryParse('$a')?.toLocal();
    final y = DateTime.tryParse('$b')?.toLocal();
    return x != null && y != null && x.year == y.year && x.month == y.month && x.day == y.day;
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.m, required this.mine, required this.showDay, required this.grouped, this.onRetry});
  final Map<String, dynamic> m;
  final bool mine;
  final bool showDay;
  final bool grouped;
  final VoidCallback? onRetry;

  static List<String> get _months => monthsShort();

  @override
  Widget build(BuildContext context) {
    final t = DateTime.tryParse('${m['createdAt']}')?.toLocal();
    final time = t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final pending = m['pending'] == true;
    final failed = m['failed'] == true;
    final now = DateTime.now();
    String day = '';
    if (t != null) {
      final isToday = t.year == now.year && t.month == now.month && t.day == now.day;
      final y = now.subtract(const Duration(days: 1));
      final isYesterday = t.year == y.year && t.month == y.month && t.day == y.day;
      day = isToday ? tr('Today') : isYesterday ? tr('Yesterday') : '${t.day} ${_months[t.month - 1]}${t.year == now.year ? '' : ' ${t.year}'}';
    }

    return Column(
      crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        if (showDay)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: DSpace.x3),
            child: Center(child: Text(day, style: DText.meta.copyWith(fontSize: 11))),
          ),
        Padding(
          padding: EdgeInsetsDirectional.only(top: grouped && !showDay ? 2 : DSpace.x2, start: mine ? 48 : 0, end: mine ? 0 : 48),
          child: Pressable(
            onTap: onRetry,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: mine ? DColors.accentSoft : DColors.raised,
                borderRadius: BorderRadius.circular(DRadius.card),
                border: Border.all(color: failed ? DColors.negative : DColors.hairline),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(DSpace.x3, DSpace.x2, DSpace.x3, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SelectableText('${m['text'] ?? ''}', style: DText.body.copyWith(fontSize: 15, height: 1.4)),
                    const SizedBox(height: 2),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(failed ? tr('Not sent. Tap to retry') : time,
                          style: DText.meta.copyWith(fontSize: 10, color: failed ? DColors.negative : null)),
                      if (mine && !failed) ...[
                        const SizedBox(width: 4),
                        Icon(pending ? Icons.schedule_rounded : Icons.check_rounded, size: 12, color: DColors.textMuted),
                      ],
                    ]),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
