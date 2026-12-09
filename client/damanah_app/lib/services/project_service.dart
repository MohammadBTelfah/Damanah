import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import '../services/session_service.dart';
import '../config/api_config.dart';
import 'package:url_launcher/url_launcher.dart';
import '../i18n/i18n.dart';

class ProjectService {
  // =========================
  // Helpers
  // =========================

  dynamic _safeDecode(String body) {
    try {
      return jsonDecode(body);
    } catch (_) {
      return {"message": tr('Invalid server response'), "raw": body};
    }
  }

  Map<String, dynamic> _safeJsonMap(String body) {
    final decoded = _safeDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    return {"message": tr('Invalid server response')};
  }

  String _errMsg(http.Response res) {
    final decoded = _safeDecode(res.body);

    if (decoded is Map && decoded["message"] != null) {
      return decoded["message"].toString();
    }

    return tr('Request failed ({statusCode})', {'statusCode': res.statusCode});
  }

  Future<String> _mustToken() async {
    final token = await SessionService.getToken();
    if (token == null || token.isEmpty) {
      throw Exception(tr('No token. Please login again.'));
    }
    return token;
  }

  Map<String, String> _authHeaders(String token, {bool json = false}) {
    return {
      if (json) "Content-Type": "application/json",
      "Authorization": "Bearer $token",
      'Accept': "application/json",
    };
  }

  // =========================
  // Project Actions (Client)
  // =========================

  /// GET /api/projects/my
  Future<List<dynamic>> getMyProjects() async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/my"));

    final res = await http
        .get(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    final decoded = _safeDecode(res.body);

    if (res.statusCode == 200) {
      if (decoded is List) return decoded;
      if (decoded is Map && decoded["projects"] is List) {
        return List.from(decoded["projects"]);
      }
      throw Exception("Invalid my-projects response shape: ${res.body}");
    }
    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  // ✅ FIXED: Get Project By ID (supports different response shapes)
  /// GET /api/projects/:id
  Future<Map<String, dynamic>> getProjectById(String projectId) async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/$projectId"));

    final res = await http
        .get(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    final decoded = _safeDecode(res.body);

    if (res.statusCode == 200) {
      if (decoded is Map<String, dynamic>) {
        // 👇 ملاحظة: الصورة هنا ستأتي كرابط Cloudinary كامل يبدأ بـ https
        if (decoded['owner'] != null && decoded['owner'] is Map) {
          final img = decoded['owner']['profileImage'];
          debugPrint("✅ Service Received Image: $img");
        } else {
          debugPrint("⚠️ Service Warning: Owner data is missing or incomplete");
        }
        return decoded;
      }

      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      throw Exception("Invalid project response shape: ${res.body}");
    }

    if (decoded is Map && decoded["message"] != null) {
      throw Exception("(${res.statusCode}) ${decoded["message"]}");
    }

    throw Exception("(${res.statusCode}) Failed to load project");
  }

  /// POST /api/projects
  Future<String> createProjectAndReturnId({
    required String title,
    String? description,
    String? location,
    required double area,
    required int floors,
    required String finishingLevel,
    required String buildingType,
    Map<String, dynamic>? planAnalysis,
    double? plotArea,
  }) async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects"));

    // نبعت كل بيانات الـ AI (المحيط الخارجي، مساحة الشبابيك، المناور، الغرف...)
    // مع القيم اللي راجعها المستخدم فوقها. السيرفر بيوحّد الأسماء (utils/planAnalysis.js).
    Map<String, dynamic>? formattedAnalysis;
    if (planAnalysis != null) {
      formattedAnalysis = Map<String, dynamic>.from(planAnalysis);
      formattedAnalysis["totalArea"] = area;
      formattedAnalysis["floors"] = floors;

      // طول الجدران اللي عدّله المستخدم يغلب على قيمة الـ AI
      final userWalls = planAnalysis["wallPerimeter"];
      if (userWalls != null) formattedAnalysis["wallPerimeterLinear"] = userWalls;

      // إذا المستخدم غيّر عدد الشبابيك، مساحة الـ AI ما عادت صحيحة
      final openings = planAnalysis["openings"];
      if (openings is Map) {
        final o = Map<String, dynamic>.from(openings);
        final w = o["windows"];
        final userCount = planAnalysis["windowsCount"];
        if (w is Map && userCount != null && w["count"] != userCount) {
          o["windows"] = {"count": userCount};
        }
        formattedAnalysis["openings"] = o;
      }
    }

    final body = {
      "title": title,
      "description": description ?? "",
      "location": location ?? "",
      "area": area,
      "floors": floors,
      "finishingLevel": finishingLevel,
      "buildingType": buildingType,
      if (plotArea != null && plotArea > 0) "plotArea": plotArea,
      if (formattedAnalysis != null) "planAnalysis": formattedAnalysis,
    };

    final res = await http
        .post(
          uri,
          headers: _authHeaders(token, json: true),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 45));

    final data = _safeJsonMap(res.body);

    if (res.statusCode == 200 || res.statusCode == 201) {
      final project = data["project"];
      final id = (project is Map) ? project["_id"]?.toString() : null;
      if (id == null || id.isEmpty) {
        throw Exception(tr('Project created but no _id returned'));
      }
      return id;
    }

    throw Exception(
      "(${res.statusCode}) ${data["message"] ?? tr('Create project failed')}",
    );
  }

  /// POST /api/projects/:id/estimate
  Future<Map<String, dynamic>> estimateProject({
    required String projectId,
    required List<Map<String, String>> selections,
  }) async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/$projectId/estimate"));

    final res = await http
        .post(
          uri,
          headers: _authHeaders(token, json: true),
          body: jsonEncode({"selections": selections}),
        )
        .timeout(const Duration(seconds: 60));

    final data = _safeJsonMap(res.body);

    if (res.statusCode == 200) return data;

    throw Exception(
      "(${res.statusCode}) ${data["message"] ?? tr('Estimate failed')}",
    );
  }

  /// POST /api/projects/plan/analyze
  Future<Map<String, dynamic>> analyzePlan({required String filePath}) async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/plan/analyze"));

    final req = http.MultipartRequest("POST", uri);
    req.headers.addAll(_authHeaders(token));
    req.files.add(await http.MultipartFile.fromPath("planFile", filePath));

    final streamed = await req.send().timeout(const Duration(seconds: 60));
    final res = await http.Response.fromStream(streamed);

    final map = _safeJsonMap(res.body);

    if (res.statusCode >= 200 && res.statusCode < 300) {
      // ✅ تعديل جوهري: التأكد من هيكلة البيانات الجديدة قبل إعادتها
      // لضمان أن الواجهة (Step 2) تستلم القيم الصحيحة
      if (map.containsKey("analysis")) {
        final analysis = map["analysis"] as Map<String, dynamic>;

        // نضمن وجود كائن openings حتى لو لم يرسله السيرفر لتجنب الـ Null errors
        analysis["openings"] ??= {
          "windows": {"count": 0},
          "internalDoors": {"count": 0},
          "voids": {"totalVoidArea": 0}
        };
      }
      return map;
    }

    final code = map["code"]?.toString();

    // منطق تحويل المستخدم لليدوي في حال تعطل الـ AI (كما هو في كودك)
    final isAiUnavailable = code == "AI_UNAVAILABLE" ||
        res.statusCode == 503 ||
        res.statusCode == 429 ||
        (map["error"]?.toString().contains("rate_limit_exceeded") ?? false) ||
        (map["message"]?.toString().toLowerCase().contains("rate limit") ??
            false);

    if (isAiUnavailable) {
      throw Exception("AI_UNAVAILABLE (${res.statusCode})");
    }

    throw Exception(
      "(${res.statusCode}) ${map["message"] ?? tr('Analyze plan failed')}",
    );
  }

  /// GET /api/materials
  Future<List<dynamic>> getMaterials() async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/materials"));

    final res = await http
        .get(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    final decoded = _safeDecode(res.body);

    if (res.statusCode == 200 && decoded is List) return decoded;
    if (decoded is Map && decoded["message"] != null) {
      throw Exception("(${res.statusCode}) ${decoded["message"]}");
    }
    throw Exception("(${res.statusCode}) Failed to load materials");
  }

  // =========================
  // Save / Download / Publish
  // =========================

  /// PATCH /api/projects/:id/save
  Future<void> saveProject({required String projectId}) async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/$projectId/save"));

    final res = await http
        .patch(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 200) return;
    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  /// POST /api/projects/:id/estimate/preview — prices other materials without saving
  Future<Map<String, dynamic>> previewEstimate({
    required String projectId,
    required List<Map<String, String>> selections,
  }) async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/$projectId/estimate/preview"));
    final res = await http
        .post(uri, headers: _authHeaders(token, json: true), body: jsonEncode({"selections": selections}))
        .timeout(const Duration(seconds: 60));
    final data = _safeJsonMap(res.body);
    if (res.statusCode == 200 && data["estimation"] is Map) {
      return Map<String, dynamic>.from(data["estimation"] as Map);
    }
    throw Exception("(${res.statusCode}) ${data["message"] ?? tr('Could not price these materials')}");
  }

  /// Opens the BOQ as an Excel file. The server gives a two-minute link,
  /// so the file opens in the browser or the phone's file handler without the auth header.
  Future<void> openEstimateExcel({required String projectId}) async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/$projectId/estimate/export-link"));
    final res = await http.post(uri, headers: _authHeaders(token)).timeout(const Duration(seconds: 30));
    final data = _safeJsonMap(res.body);
    if (res.statusCode != 200 || data["url"] is! String) {
      throw Exception("(${res.statusCode}) ${data["message"] ?? tr('Could not prepare the file')}");
    }
    final ok = await launchUrl(Uri.parse(ApiConfig.join(data["url"] as String)), mode: LaunchMode.externalApplication);
    if (!ok) throw Exception(tr('Could not open the file'));
  }

  // 🔥 NEW: Publish Project
  Future<void> publishProject({required String projectId}) async {
    final token = await _mustToken();
    final uri =
        Uri.parse(ApiConfig.join("/api/projects/$projectId/publish"));

    final res = await http
        .patch(uri, headers: _authHeaders(token, json: true))
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 200) return;

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  // =========================
  // Contractor Utils (For Client)
  // =========================
  Future<List<dynamic>> getContractors() async {
    final token = await _mustToken();
    final uri = Uri.parse(
      ApiConfig.join("/api/projects/contractors/available"),
    );

    final res = await http
        .get(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    final decoded = _safeDecode(res.body);
    if (res.statusCode == 200) {
      if (decoded is List) return decoded;
      if (decoded is Map && decoded["contractors"] is List) {
        return List.from(decoded["contractors"]);
      }
      throw Exception("Invalid contractors response shape: ${res.body}");
    }
    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  Future<void> assignContractor({
    required String projectId,
    required String contractorId,
  }) async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/$projectId/assign"));

    final res = await http
        .patch(
          uri,
          headers: _authHeaders(token, json: true),
          body: jsonEncode({"contractorId": contractorId}),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 200) return;

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  Future<void> shareProject({
    required String projectId,
    required String contractorId,
  }) async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/$projectId/share"));

    final res = await http
        .post(
          uri,
          headers: _authHeaders(token, json: true),
          body: jsonEncode({"contractorId": contractorId}),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 200) return;

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  // =========================
  // 🔥 Contractor Specific Methods
  // =========================

  /// GET /api/projects/contractor/available
  Future<List<dynamic>> getAvailableProjectsForContractor() async {
    final token = await _mustToken();
    final uri =
        Uri.parse(ApiConfig.join("/api/projects/contractor/available"));

    final res = await http
        .get(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    final decoded = _safeDecode(res.body);

    if (res.statusCode == 200) {
      if (decoded is Map && decoded["projects"] is List) {
        return List.from(decoded["projects"]);
      }
      if (decoded is List) {
        return decoded;
      }
      return [];
    }

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  /// POST /api/projects/:projectId/offers
  Future<void> createOffer({
    required String projectId,
    required double price,
    String? message,
    int? durationMonths,
  }) async {
    final token = await _mustToken();
    final uri =
        Uri.parse(ApiConfig.join("/api/projects/$projectId/offers"));

    final res = await http
        .post(
          uri,
          headers: _authHeaders(token, json: true),
          body: jsonEncode({
            "price": price,
            "message": (message ?? "").trim(),
            if (durationMonths != null) "durationMonths": durationMonths,
          }),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 200 || res.statusCode == 201) return;

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  /// GET /api/projects/:projectId/offers  (Client only)
  Future<List<dynamic>> getProjectOffers({required String projectId}) async {
    final token = await _mustToken();
    final uri =
        Uri.parse(ApiConfig.join("/api/projects/$projectId/offers"));

    final res = await http
        .get(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    final decoded = _safeDecode(res.body);

    if (res.statusCode == 200) {
      if (decoded is List) return decoded;
      return [];
    }

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  /// PATCH /api/projects/:projectId/offers/:offerId/accept  (Client only)
  Future<void> acceptOffer({
    required String projectId,
    required String offerId,
  }) async {
    final token = await _mustToken();
    final uri = Uri.parse(
      ApiConfig.join("/api/projects/$projectId/offers/$offerId/accept"),
    );

    final res = await http
        .patch(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 200) return;

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  /// PATCH /api/projects/:projectId/offers/:offerId/reject (Client only)
  /// Rejects one offer; the project stays open (a direct request returns to draft).
  /// Returns the server message to show the user.
  Future<String> rejectOffer({
    required String projectId,
    required String offerId,
  }) async {
    final token = await _mustToken();
    final uri = Uri.parse(
      ApiConfig.join("/api/projects/$projectId/offers/$offerId/reject"),
    );

    final res = await http
        .patch(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 200) {
      return (_safeJsonMap(res.body)["message"] ?? tr('Offer rejected')).toString();
    }

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  /// PATCH /api/projects/:id/cancel (Client only)
  Future<void> cancelProject({required String projectId}) async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/$projectId/cancel"));

    final res = await http
        .patch(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 200) return;

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  // =========================
  // Tips & Community
  // =========================

  /// GET /api/tips
  Future<List<dynamic>> getTips() async {
    try {
      final token = await _mustToken();
      final uri = Uri.parse(ApiConfig.join("/api/tips"));

      final res = await http
          .get(uri, headers: _authHeaders(token))
          .timeout(const Duration(seconds: 20));

      final decoded = _safeDecode(res.body);

      if (res.statusCode == 200) {
        if (decoded is List) return decoded;
        return [];
      }
    } catch (e) {
      return [];
    }
    return [];
  }

  /// PATCH /api/projects/:id/status (Client/Contractor/Admin)
  Future<void> updateProjectStatus({
    required String projectId,
    required String newStatus,
  }) async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/$projectId/status"));

    final res = await http
        .patch(
          uri,
          headers: _authHeaders(token, json: true),
          body: jsonEncode({"status": newStatus}),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode == 200) return;

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  // =========================

  /// GET /api/projects/contractor/my-offers
  Future<List<dynamic>> getMyOffers() async {
    final token = await _mustToken();

    final uri =
        Uri.parse(ApiConfig.join("/api/projects/contractor/my-offers"));

    final res = await http
        .get(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    final decoded = _safeDecode(res.body);

    if (res.statusCode == 200) {
      if (decoded is List) return decoded;
      return [];
    }

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  /// GET /api/projects/client/recent-offers
  Future<List<dynamic>> getRecentOffers() async {
    try {
      final token = await _mustToken();
      final uri = Uri.parse(
        ApiConfig.join("/api/projects/client/recent-offers"),
      );

      final res = await http
          .get(uri, headers: _authHeaders(token))
          .timeout(const Duration(seconds: 20));

      final decoded = _safeDecode(res.body);

      if (res.statusCode == 200) {
        if (decoded is List) return decoded;
        return [];
      }
    } catch (e) {
      return [];
    }
    return [];
  }

  /// GET /api/projects/contractor/my
  Future<List<dynamic>> getMyProjectsForContractor() async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/contractor/my"));

    final res = await http
        .get(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    final decoded = _safeDecode(res.body);

    if (res.statusCode == 200) {
      if (decoded is Map && decoded["projects"] is List) {
        final list = List.from(decoded["projects"]);

        if (list.isNotEmpty) {
          final firstProject = list.first;
          final owner = firstProject['owner'];
          if (owner != null && owner is Map) {
            debugPrint(
                "🔍 [MyProjects] Owner Image: ${owner['profileImage']}");
          } else {
            debugPrint(
                "⚠️ [MyProjects] Owner data is missing or not populated!");
          }
        }

        return list;
      }

      if (decoded is List) return decoded;
      return [];
    }

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  // =========================
  // 🔥 NEW: Get client-related contractors only
  // GET /api/projects/my-contractors
  Future<List<dynamic>> getMyContractors() async {
    final token = await _mustToken();
    final uri = Uri.parse(ApiConfig.join("/api/projects/my-contractors"));
    final res = await http
        .get(uri, headers: _authHeaders(token))
        .timeout(const Duration(seconds: 30));

    final decoded = _safeDecode(res.body);

    if (res.statusCode == 200) {
      // الحالة الأولى: الرد عبارة عن مصفوفة مباشرة (وهذا ما يرسله الـ Backend حالياً)
      if (decoded is List) {
        return decoded.map((e) {
          if (e is Map) {
            final m = Map<String, dynamic>.from(e);
            _processProfileImage(m); // دالة فرعية لمعالجة الصورة
            return m;
          }
          return e;
        }).toList();
      }

      // الحالة الثانية: الرد مغلف داخل كائن (Object) مثل { "contractors": [...] }
      if (decoded is Map &&
          (decoded['data'] is List || decoded['contractors'] is List)) {
        final list = decoded['data'] ?? decoded['contractors'];
        return (list as List).map((e) {
          if (e is Map) {
            final m = Map<String, dynamic>.from(e);
            _processProfileImage(m);
            return m;
          }
          return e;
        }).toList();
      }

      // الحالة الثالثة: الرد كائن واحد فقط (مقاول واحد)
      if (decoded is Map && decoded['_id'] != null) {
        final m = Map<String, dynamic>.from(decoded);
        _processProfileImage(m);
        return [m];
      }

      return [];
    }

    if (res.statusCode == 401) {
      throw Exception(tr('Unauthorized ({statusCode})', {'statusCode': res.statusCode}));
    }

    throw Exception("(${res.statusCode}) ${_errMsg(res)}");
  }

  /// ✅ دالة مساعدة لضمان أن رابط الصورة كامل وقابل للعرض في التطبيق
  void _processProfileImage(Map<String, dynamic> m) {
    // جلب القيمة الموجودة في profileImage أو profileImageUrl
    String? img = (m['profileImageUrl'] ?? m['profileImage'])?.toString();

    if (img != null && img.isNotEmpty) {
      if (!img.startsWith('http')) {
        m['profileImageUrl'] = ApiConfig.join(img);
      } else {
        m['profileImageUrl'] = img;
      }
    } else {
      m['profileImageUrl'] = ''; // قيمة افتراضية لتجنب الـ null في الـ UI
    }
  }
}