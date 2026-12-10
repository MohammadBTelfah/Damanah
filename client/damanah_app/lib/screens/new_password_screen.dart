import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/ui.dart';
import '../i18n/i18n.dart';

class NewPasswordScreen extends StatefulWidget {
  final String role;
  final String otp;
  final String email;

  const NewPasswordScreen({
    super.key,
    required this.role,
    required this.otp,
    required this.email,
  });

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passController = TextEditingController();
  final _confirmController = TextEditingController();
  final _authService = AuthService();
  bool _isLoading = false;

  @override
  void dispose() {
    _passController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final pass = _passController.text.trim();
      if (widget.role == 'client') {
        await _authService.resetPasswordClient(otp: widget.otp, email: widget.email, newPassword: pass);
      } else {
        await _authService.resetPasswordContractor(otp: widget.otp, email: widget.email, newPassword: pass);
      }
      if (!mounted) return;
      showDSnack(context, tr('Password updated. Log in with the new password'), tone: DTone.positive);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showDSnack(context, e.toString(), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      eyebrow: tr('Step 3 of 3'),
      title: tr('Choose a new password'),
      subtitle: tr('8 or more characters with upper and lower case, a number and a symbol'),
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DPasswordField(
                label: tr('New password'),
                controller: _passController,
                validator: strongPasswordValidator,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
              ),
              DPasswordField(
                label: tr('Repeat password'),
                controller: _confirmController,
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) => v != _passController.text ? tr('Passwords do not match') : null,
                onSubmitted: (_) => _reset(),
              ),
              const SizedBox(height: DSpace.x4),
              DPrimaryButton(label: tr('Update password'), loading: _isLoading, onPressed: _reset),
            ],
          ),
        ),
      ],
    );
  }
}
