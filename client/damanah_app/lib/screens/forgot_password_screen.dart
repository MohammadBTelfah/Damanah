import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/ui.dart';
import 'token_screen.dart';
import '../i18n/i18n.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String role; // 'client' or 'contractor'
  const ForgotPasswordScreen({super.key, required this.role});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final AuthService _authService = AuthService();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleSend() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final email = _emailController.text.trim();
      if (widget.role == 'client') {
        await _authService.forgotPasswordClient(email: email);
      } else {
        await _authService.forgotPasswordContractor(email: email);
      }
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => TokenScreen(role: widget.role, email: email)),
      );
    } catch (e) {
      if (mounted) showDSnack(context, e.toString(), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      eyebrow: tr('Step 1 of 3'),
      title: tr('Reset your password'),
      subtitle: tr('We will e-mail you a 6-digit code. It works for 15 minutes'),
      children: [
        Form(
          key: _formKey,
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
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _handleSend(),
              ),
              const SizedBox(height: DSpace.x4),
              DPrimaryButton(label: tr('Send code'), loading: _isLoading, onPressed: _handleSend),
            ],
          ),
        ),
      ],
    );
  }
}
