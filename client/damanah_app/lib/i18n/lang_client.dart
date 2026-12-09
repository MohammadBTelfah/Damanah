import 'package:http/http.dart' as http;

import 'i18n.dart';

/// Adds the app language to every request made with package:http, so the
/// server answers in Arabic or English. Installed once in main() through
/// http.runWithClient; services keep calling http.get/post as before.
class LangClient extends http.BaseClient {
  LangClient(this._inner);
  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Accept-Language'] = AppLang.instance.code;
    return _inner.send(request);
  }

  // The top-level http.get/post close their client after each call; the
  // shared inner client must stay open.
  @override
  void close() {}
}
