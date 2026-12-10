import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations;
import 'package:http/http.dart' as http;

import 'i18n/i18n.dart';
import 'i18n/lang_client.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/role_selection_screen.dart';
import 'screens/MainShell.dart';

void main() {
  // Created outside the zone below, so it is the platform's default client
  final inner = http.Client();
  http.runWithClient(() async {
    WidgetsFlutterBinding.ensureInitialized();
    await AppLang.instance.load();
    runApp(const DamanahApp());
  }, () => LangClient(inner));
}

class DamanahApp extends StatefulWidget {
  const DamanahApp({super.key});

  @override
  State<DamanahApp> createState() => _DamanahAppState();
}

class _DamanahAppState extends State<DamanahApp> {
  @override
  void initState() {
    super.initState();
    AppLang.instance.addListener(_onLanguage);
  }

  @override
  void dispose() {
    AppLang.instance.removeListener(_onLanguage);
    super.dispose();
  }

  // Text translated with tr() is not tied to the locale, so rebuild every
  // widget. Screens keep their state and the navigation stack.
  void _onLanguage() {
    setState(() {});
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: tr('Damanah'),
        theme: AppTheme.dark,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        // Arabic switches the whole layout to right-to-left
        locale: AppLang.instance.locale,
        supportedLocales: AppLang.supported,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          flutter_localizations.GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const SplashScreen(),
        routes: {
          '/role': (context) => const RoleSelectionScreen(),
          '/main': (context) => const MainShell(),
        },
      ),
    );
  }
}
