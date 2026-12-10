import 'package:material_ui/material_ui.dart';

import '../services/user_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/ui.dart';
import '../i18n/i18n.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _newP = TextEditingController();
  final _confirm = TextEditingController();
  final _service = UserService();
  bool _loading = false;

  @override
  void dispose() {
    _current.dispose();
    _newP.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await _service.changePassword(currentPassword: _current.text.trim(), newPassword: _newP.text.trim());
      if (!mounted) return;
      showDSnack(context, tr('Password changed'), tone: DTone.positive);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showDSnack(context, e.toString(), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: tr('Change password'),
      subtitle: tr('Other devices stay signed in until their session ends'),
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DPasswordField(
                label: tr('Current password'),
                controller: _current,
                textInputAction: TextInputAction.next,
                validator: (v) => (v ?? '').isEmpty ? tr('Enter your current password') : null,
              ),
              DPasswordField(
                label: tr('New password'),
                controller: _newP,
                textInputAction: TextInputAction.next,
                validator: strongPasswordValidator,
                helper: tr('8+ characters, upper and lower case, a number and a symbol'),
                autofillHints: const [AutofillHints.newPassword],
              ),
              DPasswordField(
                label: tr('Repeat new password'),
                controller: _confirm,
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) => (v ?? '').trim() != _newP.text.trim() ? tr('Passwords do not match') : null,
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: DSpace.x4),
              DPrimaryButton(label: tr('Change password'), loading: _loading, onPressed: _submit),
            ],
          ),
        ),
      ],
    );
  }
}
