import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'session_service.dart';
import '../i18n/i18n.dart';

/// Project chat between a client and a contractor. Messages arrive by polling.
class ChatService {
  Future<String> _token() async {
    final t = await SessionService.getToken();
    if (t == null || t.isEmpty) throw Exception(tr('Please log in again'));
    return t;
  }

  Map<String, String> _headers(String token, {bool json = false}) => {
        if (json) 'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

  Map<String, dynamic> _map(http.Response res) {
    try {
      final d = jsonDecode(res.body);
      if (d is Map) return Map<String, dynamic>.from(d);
    } catch (_) {}
    return {'message': tr('Invalid server response')};
  }

  Never _fail(http.Response res, String fallback) {
    final m = _map(res)['message'];
    throw ChatException(res.statusCode, m is String && m.isNotEmpty ? m : fallback);
  }

  Future<List<Map<String, dynamic>>> conversations() async {
    final res = await http
        .get(Uri.parse(ApiConfig.join('/api/chats')), headers: _headers(await _token()))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) _fail(res, tr('Could not load messages'));
    final list = _map(res)['conversations'];
    return list is List ? list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
  }

  Future<int> unreadCount() async {
    final res = await http
        .get(Uri.parse(ApiConfig.join('/api/chats/unread-count')), headers: _headers(await _token()))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) return 0;
    final c = _map(res)['count'];
    return c is num ? c.toInt() : 0;
  }

  /// Client passes the contractor; a contractor passes only the project.
  Future<Map<String, dynamic>> open({required String projectId, String? contractorId}) async {
    final res = await http
        .post(
          Uri.parse(ApiConfig.join('/api/chats/open')),
          headers: _headers(await _token(), json: true),
          body: jsonEncode({'projectId': projectId, if (contractorId != null) 'contractorId': contractorId}),
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) _fail(res, tr('Could not open the conversation'));
    return Map<String, dynamic>.from(_map(res)['conversation'] as Map);
  }

  /// [after]: only newer messages (polling). [before]: an older page.
  Future<MessageBatch> messages(String conversationId, {String? after, String? before}) async {
    final q = {if (after != null) 'after': after, if (before != null) 'before': before};
    final uri = Uri.parse(ApiConfig.join('/api/chats/$conversationId/messages')).replace(queryParameters: q.isEmpty ? null : q);
    final res = await http.get(uri, headers: _headers(await _token())).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) _fail(res, tr('Could not load messages'));
    final m = _map(res);
    return MessageBatch(
      conversation: m['conversation'] is Map ? Map<String, dynamic>.from(m['conversation']) : const {},
      messages: (m['messages'] is List ? m['messages'] as List : const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      hasMore: m['hasMore'] == true,
    );
  }

  Future<Map<String, dynamic>> send(String conversationId, String text) async {
    final res = await http
        .post(
          Uri.parse(ApiConfig.join('/api/chats/$conversationId/messages')),
          headers: _headers(await _token(), json: true),
          body: jsonEncode({'text': text}),
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 201) _fail(res, tr('Could not send'));
    return Map<String, dynamic>.from(_map(res)['message'] as Map);
  }
}

class MessageBatch {
  const MessageBatch({required this.conversation, required this.messages, required this.hasMore});
  final Map<String, dynamic> conversation;
  final List<Map<String, dynamic>> messages;
  final bool hasMore;
}

class ChatException implements Exception {
  ChatException(this.status, this.message);
  final int status;
  final String message;
  @override
  String toString() => message;
}
