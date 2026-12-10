import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../services/session_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/ui.dart';
import 'MainShell.dart';
import 'client_register_screen.dart';
import 'contractor_register_screen.dart';
import 'forgot_password_screen.dart';
import '../i18n/i18n.dart';

class LoginScreen extends StatefulWidget {
  final String role; // 'client' or 'contractor'
  const LoginScreen({super.key, required this.role});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final AuthService _authService = AuthService();
  bool _isLoading = false;

  bool get _isClient => widget.role.toLowerCase() == 'client';

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      await SessionService.clear();
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();

      final Map<String, dynamic> session = _isClient
          ? await _authService.loginAndGetSessionClient(email: email, password: password)
          : await _authService.loginAndGetSessionContractor(email: email, password: password);

      final token = session['token'];
      final user = session['user'];
      if (token == null || user == null) throw Exception(tr('Invalid session data returned from server'));

      final userMap = Map<String, dynamic>.from(user);
      userMap['role'] = widget.role.toLowerCase().trim();
      await SessionService.saveSession(token: token.toString(), user: userMap);

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainShell()),
        (route) => false,
      );
    } catch (e) {
      if (mounted) showDSnack(context, e.toString(), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _goToSignup() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => _isClient ? const ClientRegisterScreen() : const ContractorRegisterScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      eyebrow: _isClient ? tr('Client account') : tr('Contractor account'),
      title: tr('Log in to Damanah'),
      subtitle: _isClient ? tr('Your projects, offers and contracts') : tr('Your offers, projects and contracts'),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(tr('New to Damanah?'), style: DText.secondary),
          TextButton(
            onPressed: _goToSignup,
            style: TextButton.styleFrom(foregroundColor: DColors.accent),
            child: Text(tr('Create an account')),
          ),
        ],
      ),
      children: [
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DField(
                  label: tr('E-mail'),
                  controller: _emailController,
                  hint: 'name@example.com',
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  validator: emailValidator,
                ),
                DPasswordField(
                  label: tr('Password'),
                  controller: _passwordController,
                  validator: (v) => (v == null || v.isEmpty) ? tr('Enter your password') : null,
                  onSubmitted: (_) => _handleLogin(),
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ForgotPasswordScreen(role: widget.role)),
                    ),
                    child: Text(tr('Forgot password')),
                  ),
                ),
                const SizedBox(height: DSpace.x4),
                DPrimaryButton(label: tr('Log in'), loading: _isLoading, onPressed: _handleLogin),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
