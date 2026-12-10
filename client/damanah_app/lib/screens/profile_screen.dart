import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../widgets/ui.dart';

import '../services/session_service.dart';
import '../services/user_service.dart';
import '../widgets/auth_layout.dart';
import 'change_password_screen.dart';
import 'role_selection_screen.dart';
import '../i18n/i18n.dart';

class ProfileScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final String baseUrl;
  final bool isRoot;
  final Future<void> Function() onRefreshUser;

  const ProfileScreen({
    super.key,
    required this.user,
    required this.baseUrl,
    this.isRoot = false,
    required this.onRefreshUser,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _user;
  late TextEditingController _name;
  late TextEditingController _phone;
  final _service = UserService();
  bool _saving = false;
  String? _pickedImagePath;
  int _imageBust = DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: "");
    _phone = TextEditingController(text: "");
    _loadUser();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _loadUser() async {
    final sessionUser = await SessionService.getUser();
    final u = (sessionUser != null)
        ? Map<String, dynamic>.from(sessionUser)
        : Map<String, dynamic>.from(widget.user);

    if (!mounted) return;
    setState(() {
      _user = u;
      _name.text = (u["name"] ?? "").toString();
      _phone.text = (u["phone"] ?? "").toString();
      _imageBust = DateTime.now().millisecondsSinceEpoch;
    });
  }

  String _joinUrlSmart(String base, String path) {
    final t = path.trim();
    if (t.startsWith("http://") || t.startsWith("https://")) return t;
    final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final p = t.startsWith('/') ? t.substring(1) : t;
    return '$b/$p';
  }

  String? get _profileUrl {
    final u = _user;
    if (u == null) return null;
    
    final raw = (u["profileImage"] ?? "").toString().trim();
    if (raw.isEmpty) return null;

    if (raw.startsWith('http')) {
      return "$raw?t=$_imageBust";
    }

    final clean = _joinUrlSmart(widget.baseUrl, raw);
    return "$clean?t=$_imageBust";
  }

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result != null && result.files.single.path != null) {
      setState(() => _pickedImagePath = result.files.single.path!);
    }
  }

  Future<void> _saveProfile() async {
    setState(() => _saving = true);
    try {
      final res = await _service.updateMe(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        profileImagePath: _pickedImagePath,
      );

      final updatedUser = Map<String, dynamic>.from(res["user"]);
      final token = await SessionService.getToken();
      if (token == null) throw Exception("No token found");

      await SessionService.saveSession(token: token, user: updatedUser);

      if (!mounted) return;
      setState(() {
        _user = updatedUser;
        _name.text = (updatedUser["name"] ?? "").toString();
        _phone.text = (updatedUser["phone"] ?? "").toString();
        _pickedImagePath = null;
        _imageBust = DateTime.now().millisecondsSinceEpoch;
      });

      await widget.onRefreshUser();

      if (mounted) {
        showDSnack(context, tr('Profile saved'), tone: DTone.positive);
      }

    } catch (e) {
      if (mounted) {
        showDSnack(context, e.toString(), tone: DTone.negative);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(context, title: tr('Log out?'), message: tr('You can log in again any time.'), confirm: tr('Log out'));
    if (!ok) return;
    await SessionService.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
      (route) => false,
    );
  }

  bool get _dirty {
    final u = _user;
    if (u == null) return false;
    return _pickedImagePath != null ||
        _name.text.trim() != (u['name'] ?? '').toString() ||
        _phone.text.trim() != (u['phone'] ?? '').toString();
  }

  @override
  Widget build(BuildContext context) {
    final u = _user;
    if (u == null) return const Scaffold(body: DLoading());

    final isContractor = (u['role'] ?? '').toString().toLowerCase() == 'contractor';
    final email = (u['email'] ?? '').toString();
    final officialName = (u['fullNameFromId'] ?? '').toString();
    final nationalId = (u['nationalId'] ?? '').toString();
    final status = (u['contractorStatus'] ?? u['verificationStatus'] ?? '').toString();

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Profile')),
        automaticallyImplyLeading: !widget.isRoot,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(DSpace.page, DSpace.x2, DSpace.page, DSpace.x10),
        children: [
          FadeRise(
            child: Row(
              children: [
                Pressable(
                  onTap: _pickImage,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _Avatar(pickedPath: _pickedImagePath, networkUrl: _profileUrl, name: _name.text),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: DColors.raised,
                            shape: BoxShape.circle,
                            border: Border.all(color: DColors.bg, width: 2),
                          ),
                          child: const Icon(Icons.photo_camera_outlined, size: 14, color: DColors.text),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: DSpace.x4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_name.text.trim().isEmpty ? tr('Your name') : _name.text.trim(), style: DText.heading),
                      const SizedBox(height: 2),
                      Text(isContractor ? tr('Contractor') : tr('Client'), style: DText.caption),
                    ],
                  ),
                ),
                if (status.isNotEmpty) DStatus(status),
              ],
            ),
          ),
          const SizedBox(height: DSpace.x8),
          DSectionHeader(tr('Contact')),
          DField(label: isContractor ? tr('Company or display name') : tr('Display name'), controller: _name, onChanged: (_) => setState(() {})),
          DField(label: tr('Phone'), controller: _phone, keyboardType: TextInputType.phone, onChanged: (_) => setState(() {})),
          AnimatedSwitcher(
            duration: DMotion.base,
            child: _dirty
                ? Padding(
                    key: const ValueKey('save'),
                    padding: const EdgeInsets.only(top: DSpace.x2),
                    child: DPrimaryButton(label: tr('Save changes'), loading: _saving, onPressed: _saving ? null : _saveProfile),
                  )
                : const SizedBox(key: ValueKey('none'), width: double.infinity),
          ),
          const SizedBox(height: DSpace.x8),
          DSectionHeader(tr('Account')),
          DCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DInfoRow(tr('E-mail'), email.isEmpty ? '—' : email),
                if (officialName.isNotEmpty) DInfoRow(tr('Name on ID'), officialName),
                if (nationalId.isNotEmpty) DInfoRow(tr('National ID'), nationalId, mono: true),
              ],
            ),
          ),
          const SizedBox(height: DSpace.x3),
          DCard(
            padding: const EdgeInsets.symmetric(vertical: DSpace.x1),
            child: Column(
              children: [
                _row(Icons.lock_outline_rounded, tr('Change password'), () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ChangePasswordScreen()));
                }),
                const Divider(height: 1, indent: 52),
                _row(Icons.logout_rounded, tr('Log out'), _logout, color: DColors.negative),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String title, VoidCallback onTap, {Color? color}) => Pressable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DSpace.x4, vertical: DSpace.x3),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color ?? DColors.textSecondary),
              const SizedBox(width: DSpace.x4),
              Expanded(child: Text(title, style: DText.body.copyWith(color: color ?? DColors.text))),
              if (color == null) const Icon(Icons.chevron_right_rounded, size: 20, color: DColors.textMuted),
            ],
          ),
        ),
      );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.pickedPath, required this.networkUrl, required this.name});
  final String? pickedPath;
  final String? networkUrl;
  final String name;

  @override
  Widget build(BuildContext context) {
    if (pickedPath != null) {
      return ClipOval(child: Image.file(File(pickedPath!), width: 64, height: 64, fit: BoxFit.cover, cacheWidth: 192));
    }
    return DAvatar(name: name, imageUrl: networkUrl, size: 64);
  }
}
