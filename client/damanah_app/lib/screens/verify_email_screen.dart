import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/ui.dart';
import 'login_screen.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String email;
  final String role; // 'client' or 'contractor'
  const VerifyEmailScreen({super.key, required this.email, required this.role});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _authService = AuthService();
  bool _isLoading = false;

  Future<void> _resendEmail() async {
    setState(() => _isLoading = true);
    try {
      if (widget.role == 'client') {
        await _authService.resendClientVerificationEmail(email: widget.email);
      } else {
        await _authService.resendContractorVerificationEmail(email: widget.email);
      }
      if (mounted) showDSnack(context, 'A new link is on its way', tone: DTone.positive);
    } catch (e) {
      if (mounted) showDSnack(context, e.toString(), tone: DTone.negative);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _goToLogin() {
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => LoginScreen(role: widget.role)));
  }

  @override
  Widget build(BuildContext context) {
    final steps = [
      'Open the e-mail from Damanah',
      'Tap Verify e-mail. The link works for 24 hours',
      widget.role == 'contractor'
          ? 'Log in. You can send offers once your licence is approved'
          : 'Come back here and log in',
    ];
    return AuthLayout(
      eyebrow: 'Account created',
      title: 'Check your inbox',
      subtitle: 'We sent a verification link to ${widget.email}',
      onBack: _goToLogin,
      footer: Center(
        child: TextButton(
          onPressed: _isLoading ? null : _resendEmail,
          child: Text(_isLoading ? 'Sending' : 'Send the link again'),
        ),
      ),
      children: [
        DCard(
          padding: const EdgeInsets.symmetric(horizontal: DSpace.x4, vertical: DSpace.x2),
          child: Column(
            children: [
              for (var i = 0; i < steps.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: DSpace.x3),
                  child: Row(
                    children: [
                      SizedBox(width: 24, child: Text('0${i + 1}', style: DText.meta)),
                      const SizedBox(width: DSpace.x2),
                      Expanded(child: Text(steps[i], style: DText.body.copyWith(fontSize: 14))),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: DSpace.x8),
        DPrimaryButton(label: 'Go to log in', onPressed: _goToLogin),
      ],
    );
  }
}
