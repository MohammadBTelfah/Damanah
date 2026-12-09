import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'session_service.dart';
import '../i18n/i18n.dart';

/// Problems raised on a project with a contract. The Damanah team reviews them.
class DisputeService {
  Future<Map<String, String>> _headers() async {
    final t = await SessionService.getToken();
    if (t == null || t.isEmpty) throw Exception(tr('Please log in again'));
    return {'Content-Type': 'application/json', 'Accept': 'application/json', 'Authorization': 'Bearer $t'};
  }

  Map<String, dynamic> _map(http.Response res) {
    try {
      final d = jsonDecode(res.body);
      if (d is Map) return Map<String, dynamic>.from(d);
    } catch (_) {}
    return const {};
  }

  Never _fail(http.Response res, String fallback) {
    final m = _map(res)['message'];
    throw Exception(m is String && m.isNotEmpty ? m : fallback);
  }

  Future<List<Map<String, dynamic>>> forProject(String projectId) async {
    final res = await http
        .get(Uri.parse(ApiConfig.join('/api/disputes/project/$projectId')), headers: await _headers())
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) _fail(res, tr('Could not load problems'));
    final list = _map(res)['disputes'];
    return list is List ? list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
  }

  Future<Map<String, dynamic>> open({
    required String projectId,
    required String reason,
    required String description,
    String? milestoneId,
  }) async {
    final res = await http
        .post(Uri.parse(ApiConfig.join('/api/disputes')),
            headers: await _headers(),
            body: jsonEncode({
              'projectId': projectId,
              'reason': reason,
              'description': description,
              if (milestoneId != null) 'milestoneId': milestoneId,
            }))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 201) _fail(res, tr('Could not send the report'));
    return Map<String, dynamic>.from(_map(res)['dispute'] as Map);
  }

  Future<Map<String, dynamic>> reply(String id, String text) async {
    final res = await http
        .post(Uri.parse(ApiConfig.join('/api/disputes/$id/comments')), headers: await _headers(), body: jsonEncode({'text': text}))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 201) _fail(res, tr('Could not send the reply'));
    return Map<String, dynamic>.from(_map(res)['dispute'] as Map);
  }
}
