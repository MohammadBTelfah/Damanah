import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../widgets/auth_layout.dart';
import '../widgets/ui.dart';
import 'new_password_screen.dart';
import '../i18n/i18n.dart';

class TokenScreen extends StatefulWidget {
  final String role; // client / contractor
  final String email; // the reset code is checked against this account
  const TokenScreen({super.key, required this.role, required this.email});

  @override
  State<TokenScreen> createState() => _TokenScreenState();
}

class _TokenScreenState extends State<TokenScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => NewPasswordScreen(role: widget.role, otp: _otpController.text.trim(), email: widget.email),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      eyebrow: tr('Step 2 of 3'),
      title: tr('Enter the code'),
      subtitle: tr('Sent to {email}', {'email': widget.email}),
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('6-digit code'), style: DText.label),
              const SizedBox(height: DSpace.x2),
              TextFormField(
                controller: _otpController,
                autofocus: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                autofillHints: const [AutofillHints.oneTimeCode],
                style: DText.figure.copyWith(letterSpacing: 10),
                cursorColor: DColors.accent,
                decoration: const InputDecoration(counterText: '', hintText: '••••••'),
                onFieldSubmitted: (_) => _continue(),
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return tr('Enter the code from the e-mail');
                  if (!RegExp(r'^[1-9]\d{5}$').hasMatch(s)) return 'The code has 6 digits';
                  return null;
                },
              ),
              const SizedBox(height: DSpace.x8),
              DPrimaryButton(label: tr('Continue'), onPressed: _continue),
            ],
          ),
        ),
      ],
    );
  }
}
