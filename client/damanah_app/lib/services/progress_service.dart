import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'session_service.dart';
import '../i18n/i18n.dart';

/// A photo picked on the device, ready to upload.
class PickedPhoto {
  const PickedPhoto(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

/// Payment stages, the activity log and contractor reviews.
class ProgressService {
  Future<Map<String, String>> _headers({bool json = true}) async {
    final token = await SessionService.getToken();
    if (token == null || token.isEmpty) throw Exception(tr('Please sign in again'));
    return {
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
    };
  }

  dynamic _decode(http.Response res) {
    final body = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return body;
    final msg = body is Map && body['message'] != null ? '${body['message']}' : 'Request failed (${res.statusCode})';
    throw Exception(msg);
  }

  Future<Map<String, dynamic>> getContract(String id) async {
    final res = await http.get(Uri.parse(ApiConfig.join('/api/contracts/$id')), headers: await _headers());
    return Map<String, dynamic>.from(_decode(res)['data'] as Map);
  }

  /// Finds the contract of a project among the signed-in user's contracts.
  Future<Map<String, dynamic>?> contractForProject(String projectId) async {
    final res = await http.get(Uri.parse(ApiConfig.join('/api/contracts')), headers: await _headers());
    final list = (_decode(res)['contracts'] as List? ?? const []).whereType<Map>();
    for (final c in list) {
      final p = c['project'];
      if ('${p is Map ? p['_id'] : p}' == projectId) return Map<String, dynamic>.from(c);
    }
    return null;
  }

  Future<Map<String, dynamic>> submitStage(String contractId, String stageId, List<PickedPhoto> photos, String note) async {
    final req = http.MultipartRequest('POST', Uri.parse(ApiConfig.join('/api/contracts/$contractId/milestones/$stageId/submit')));
    req.headers.addAll(await _headers(json: false));
    req.fields['note'] = note;
    for (final p in photos) {
      req.files.add(http.MultipartFile.fromBytes('photos', p.bytes, filename: p.name));
    }
    final res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 90)));
    return Map<String, dynamic>.from(_decode(res)['contract'] as Map);
  }

  Future<Map<String, dynamic>> _stageAction(String contractId, String stageId, String action, [String? note]) async {
    final res = await http.patch(
      Uri.parse(ApiConfig.join('/api/contracts/$contractId/milestones/$stageId/$action')),
      headers: await _headers(),
      body: jsonEncode({if (note != null) 'note': note}),
    );
    return Map<String, dynamic>.from(_decode(res)['contract'] as Map);
  }

  Future<Map<String, dynamic>> approveStage(String c, String s, {String note = ''}) => _stageAction(c, s, 'approve', note);
  Future<Map<String, dynamic>> rejectStage(String c, String s, String note) => _stageAction(c, s, 'reject', note);
  Future<Map<String, dynamic>> markStagePaid(String c, String s) => _stageAction(c, s, 'paid');

  Future<List<Map<String, dynamic>>> getActivity(String projectId) async {
    final res = await http.get(Uri.parse(ApiConfig.join('/api/projects/$projectId/activity')), headers: await _headers());
    return (_decode(res)['activity'] as List? ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>?> getProjectReview(String projectId) async {
    final res = await http.get(Uri.parse(ApiConfig.join('/api/reviews/project/$projectId')), headers: await _headers());
    final r = _decode(res)['review'];
    return r is Map ? Map<String, dynamic>.from(r) : null;
  }

  Future<Map<String, dynamic>> createReview(String projectId,
      {required int quality, required int timeliness, required int value, String comment = ''}) async {
    final res = await http.post(
      Uri.parse(ApiConfig.join('/api/reviews/project/$projectId')),
      headers: await _headers(),
      body: jsonEncode({'quality': quality, 'timeliness': timeliness, 'value': value, 'comment': comment}),
    );
    return Map<String, dynamic>.from(_decode(res)['review'] as Map);
  }

  /// { summary: {...}, reviews: [...] }
  Future<Map<String, dynamic>> getContractorReviews(String contractorId) async {
    final res = await http.get(Uri.parse(ApiConfig.join('/api/reviews/contractor/$contractorId')), headers: await _headers());
    return Map<String, dynamic>.from(_decode(res) as Map);
  }
}
