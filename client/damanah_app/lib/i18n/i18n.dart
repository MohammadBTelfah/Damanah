import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ar.dart';

/// The app language. English text is the key; Arabic comes from [ar].
/// Missing translations fall back to English, so nothing breaks.
class AppLang extends ChangeNotifier {
  AppLang._();
  static final instance = AppLang._();
  static const _key = 'app_lang';
  static const supported = [Locale('en'), Locale('ar')];

  Locale _locale = const Locale('en');
  Locale get locale => _locale;
  bool get isArabic => _locale.languageCode == 'ar';
  String get code => _locale.languageCode;

  /// Saved choice, else the phone's language.
  Future<void> load() async {
    String? saved;
    try {
      saved = (await SharedPreferences.getInstance()).getString(_key);
    } catch (_) {}
    final device = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    _locale = Locale(saved ?? (device == 'ar' ? 'ar' : 'en'));
  }

  Future<void> set(String code) async {
    if (code == _locale.languageCode || (code != 'ar' && code != 'en')) return;
    _locale = Locale(code);
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setString(_key, code);
    } catch (_) {}
  }
}

String _fill(String s, Map<String, Object?>? args) {
  if (args == null) return s;
  var out = s;
  args.forEach((k, v) => out = out.replaceAll('{$k}', '${v ?? ''}'));
  return out;
}

/// Translate outside widgets (helpers, services). Prefer [TrContext.tr] in build methods.
String tr(String en, [Map<String, Object?>? args]) =>
    _fill(AppLang.instance.isArabic ? (ar[en] ?? en) : en, args);

extension TrContext on BuildContext {
  /// Translate and rebuild this widget when the language changes.
  /// Placeholders look like {name}: tr('Message {name}', {'name': n}).
  String tr(String en, [Map<String, Object?>? args]) {
    final isAr = Localizations.localeOf(this).languageCode == 'ar';
    return _fill(isAr ? (ar[en] ?? en) : en, args);
  }

  bool get isArabic => Localizations.localeOf(this).languageCode == 'ar';
}

const _monthKeys = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Short month names in the current language (index 0 = January).
List<String> monthsShort() => _monthKeys.map(tr).toList();
