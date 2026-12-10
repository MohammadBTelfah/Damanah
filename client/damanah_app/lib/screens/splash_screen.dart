import 'package:material_ui/material_ui.dart';

import '../services/session_service.dart';
import '../widgets/ui.dart';

/// Restores a saved session (so a refresh keeps you signed in), otherwise shows role selection.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _route();
  }

  Future<void> _route() async {
    final results = await Future.wait([
      SessionService.getToken(),
      SessionService.getUser(),
      Future.delayed(const Duration(milliseconds: 700)),
    ]);
    if (!mounted) return;
    final token = results[0] as String?;
    final user = results[1] as Map<String, dynamic>?;
    final signedIn = token != null && token.isNotEmpty && user != null;
    Navigator.of(context).pushReplacementNamed(signedIn ? '/main' : '/role');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DColors.bg,
      body: Center(
        child: FadeRise(
          child: Image.asset('assets/images/logo.png', width: 168, filterQuality: FilterQuality.medium),
        ),
      ),
    );
  }
}
