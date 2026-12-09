import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../i18n/i18n.dart';

class JccaNewsService {
  dynamic _safeDecode(String body) {
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> fetchNews({int limit = 5}) async {
    final uri = Uri.parse(ApiConfig.join("/api/public/jcca-news?limit=$limit"));

    final res = await http
        .get(uri, headers: {'Accept': "application/json"})
        .timeout(const Duration(seconds: 20));

    // ✅ DEBUG (مهم جدًا لحل No news)
    print("NEWS status: ${res.statusCode}");
    print("NEWS body: ${res.body}");

    if (res.statusCode != 200) {
      throw Exception(tr('Failed to load news ({statusCode})', {'statusCode': res.statusCode}));
    }

    final decoded = _safeDecode(res.body);
    if (decoded is! Map) {
      throw Exception("Invalid news response");
    }

    final items = decoded["items"];
    if (items is! List) return [];

    return items
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
}