import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/ui.dart';
import 'login_screen.dart';
import 'scan_id_screen.dart';
import 'verify_email_screen.dart';
import '../i18n/i18n.dart';

class ClientRegisterScreen extends StatefulWidget {
  const ClientRegisterScreen({super.key});

  @override
  State<ClientRegisterScreen> createState() => _ClientRegisterScreenState();
}

class _ClientRegisterScreenState extends State<ClientRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _fullNameController = TextEditingController(); // English name from the ID
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _nationalIdController = TextEditingController();
  final AuthService _authService = AuthService();

  bool _isLoading = false;
  String? _profileImagePath;
  String? _profileImageName;
  File? _identityImageFile;

  @override
  void dispose() {
    for (final c in [
      _nameController,
      _fullNameController,
      _emailController,
      _phoneController,
      _passwordController,
      _confirmPasswordController,
      _nationalIdController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickProfileImage() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result != null && result.files.single.path != null) {
      setState(() {
        _profileImagePath = result.files.single.path!;
        _profileImageName = result.files.single.name;
      });
    }
  }

  Future<void> _scanNationalId() async {
    final result = await Navigator.push<ScanIdResult>(
      context,
      MaterialPageRoute(builder: (_) => const ScanIdScreen()),
    );
    if (result != null) {
      setState(() {
        _identityImageFile = result.imageFile;
        _nationalIdController.text = result.nationalId;
        _fullNameController.text = result.fullName;
      });
    }
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;
    if (_identityImageFile == null) {
      showDSnack(context, tr('Scan your national ID to continue'), tone: DTone.negative);
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _authService.registerClient(
        name: _nameController.text.trim(),
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
        phone: _phoneController.text.trim(),
        identityFilePath: _identityImageFile!.path,
        nationalId: _nationalIdController.text.trim(),
        profileImagePath: _profileImagePath,
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => VerifyEmailScreen(email: _emailController.text.trim(), role: 'client'),
        ),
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
      eyebrow: tr('Client account'),
      title: tr('Create your account'),
      subtitle: tr('Your ID is checked once by our team so contractors know who they work with'),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(tr('Already registered?'), style: DText.secondary),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: DColors.accent),
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen(role: 'client')),
            ),
            child: Text(tr('Log in')),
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
                DFormSection(tr('Your details'), first: true),
                DField(
                  label: tr('Name'),
                  controller: _nameController,
                  hint: tr('How contractors will see you'),
                  autofillHints: const [AutofillHints.name],
                  validator: (v) => (v ?? '').trim().isEmpty ? tr('Enter your name') : null,
                ),
                DField(
                  label: tr('Phone'),
                  controller: _phoneController,
                  hint: '07X XXX XXXX',
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  validator: (v) => (v ?? '').trim().length < 9 ? tr('Enter your phone number') : null,
                ),
                DField(
                  label: tr('E-mail'),
                  controller: _emailController,
                  hint: 'name@example.com',
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  validator: emailValidator,
                ),

                DFormSection(tr('Identity')),
                DFileTile(
                  icon: Icons.badge_outlined,
                  title: tr('National ID'),
                  hint: tr('Scan the front of your ID card'),
                  doneLabel: _identityImageFile == null ? null : tr('Scanned · tap to scan again'),
                  onTap: _scanNationalId,
                ),
                DField(
                  label: tr('National ID number'),
                  controller: _nationalIdController,
                  hint: tr('Filled in from the scan'),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final s = (v ?? '').trim();
                    if (s.isEmpty) return tr('Scan your ID or type the number');
                    if (!RegExp(r'^2\d{9}$').hasMatch(s)) return 'A Jordanian national ID has 10 digits starting with 2';
                    return null;
                  },
                ),
                DField(
                  label: tr('Full name in English'),
                  controller: _fullNameController,
                  hint: tr('As written on the ID'),
                ),
                DFileTile(
                  icon: Icons.account_circle_outlined,
                  title: tr('Profile photo'),
                  hint: tr('JPG or PNG, up to 5 MB'),
                  doneLabel: _profileImageName,
                  optional: true,
                  onTap: _pickProfileImage,
                ),

                DFormSection(tr('Password')),
                DPasswordField(
                  label: tr('Password'),
                  controller: _passwordController,
                  validator: strongPasswordValidator,
                  helper: tr('8+ characters, upper and lower case, a number and a symbol'),
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                ),
                DPasswordField(
                  label: tr('Repeat password'),
                  controller: _confirmPasswordController,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: (v) => (v ?? '').trim() != _passwordController.text.trim() ? tr('Passwords do not match') : null,
                ),
                const SizedBox(height: DSpace.x4),
                DPrimaryButton(label: tr('Create account'), loading: _isLoading, onPressed: _handleRegister),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
