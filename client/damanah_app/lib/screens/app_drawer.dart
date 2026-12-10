import 'package:material_ui/material_ui.dart';
import '../widgets/ui.dart';
import '../services/session_service.dart';
import 'profile_screen.dart';
import 'role_selection_screen.dart';
import 'create_project_flow.dart'; // ✅ صفحة إنشاء مشروع
import 'my_projects_page.dart'; // ✅ صفحة مشاريعي
import 'contractors_page.dart'; // ✅ صفحة المقاولين
import 'contracts_page.dart';
import '../i18n/i18n.dart';
import 'my_offers_page.dart'; // ✅ صفحة عروضي
import 'my_contracts_page.dart'; // ✅ صفحة عقودي

class AppDrawer extends StatefulWidget {
  final Map<String, dynamic> user;
  final String baseUrl;
  final Future<void> Function() onRefreshUser;

  const AppDrawer({
    super.key,
    required this.user,
    required this.baseUrl,
    required this.onRefreshUser,
  });

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  Map<String, dynamic>? _user;
  int _bust = DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final sessionUser = await SessionService.getUser();
    if (!mounted) return;
    setState(() {
      _user = sessionUser != null
          ? Map<String, dynamic>.from(sessionUser)
          : Map<String, dynamic>.from(widget.user);
      _bust = DateTime.now().millisecondsSinceEpoch;
    });
  }

  // ✅ التعديل الأهم: التعامل مع روابط Cloudinary
  String? _profileUrl(Map<String, dynamic> u) {
    final p = u["profileImage"];
    if (p == null) return null;
    final s = p.toString().trim();
    if (s.isEmpty) return null;

    // إذا كان الرابط يبدأ بـ http، فهو رابط Cloudinary كامل، نستخدمه كما هو.
    // خلاف ذلك، نستخدم دالة الـ join القديمة (للتوافق مع أي صور قديمة على السيرفر المحلي).
    if (s.startsWith('http')) {
      return "$s?t=$_bust";
    }

    final clean = _joinUrl(widget.baseUrl, s);
    return "$clean?t=$_bust";
  }

  String _joinUrl(String base, String path) {
    final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final p = path.startsWith('/') ? path.substring(1) : path;
    return '$b/$p';
  }

  Future<void> _logout(BuildContext context) async {
    Navigator.of(context).pop(); // أغلق الـ Drawer
    await SessionService.clear();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
      (route) => false,
    );
  }

  // ✅ دالة مساعدة لفتح الصفحات
  void _navTo(Widget page) async {
    Navigator.pop(context); // أغلق الـ Drawer أولاً
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
    // تحديث البيانات عند العودة
    await widget.onRefreshUser();
    await _loadUser();
  }

  @override
  Widget build(BuildContext context) {
    final u = _user ?? widget.user;
    final role = (u['role'] ?? 'client').toString().trim().toLowerCase();
    final name = (u['name'] ?? '').toString();
    final email = (u['email'] ?? '').toString();
    final url = _profileUrl(u);
    final isClient = role == 'client';
    final isContractor = role == 'contractor';
    void openProfile() => _navTo(ProfileScreen(user: u, baseUrl: widget.baseUrl, onRefreshUser: widget.onRefreshUser));

    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Pressable(
              onTap: openProfile,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(DSpace.x5, DSpace.x6, DSpace.x5, DSpace.x5),
                child: Row(
                  children: [
                    DAvatar(name: name, imageUrl: url, size: 44),
                    const SizedBox(width: DSpace.x3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: DText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text(email.isNotEmpty ? email : (isContractor ? tr('Contractor') : tr('Client')),
                              style: DText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 20, color: DColors.textMuted),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: DSpace.x3, vertical: DSpace.x3),
                children: [
                  if (isClient) ...[
                    _item(Icons.add_rounded, tr('New project'), () async {
                      Navigator.pop(context);
                      await showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => DraggableScrollableSheet(
                          initialChildSize: 0.94,
                          minChildSize: 0.7,
                          maxChildSize: 0.98,
                          builder: (_, sc) => CreateProjectFlow(scrollController: sc),
                        ),
                      );
                      await widget.onRefreshUser();
                    }),
                    _item(Icons.folder_open_rounded, tr('My projects'), () => _navTo(const MyProjectsPage())),
                    _item(Icons.engineering_outlined, tr('Contractors'), () => _navTo(const ContractorsPage())),
                    _item(Icons.description_outlined, tr('Contracts'), () => _navTo(const ContractsPage())),
                  ],
                  if (isContractor) ...[
                    _item(Icons.local_offer_outlined, tr('My offers'), () => _navTo(const MyOffersPage())),
                    _item(Icons.description_outlined, tr('Contracts'), () => _navTo(const MyContractsPage())),
                  ],
                  _item(Icons.person_outline_rounded, tr('Profile'), openProfile),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(DSpace.x3, DSpace.x3, DSpace.x3, 0),
              child: const _LanguageSwitch(),
            ),
            Padding(
              padding: const EdgeInsets.all(DSpace.x3),
              child: _item(Icons.logout_rounded, tr('Log out'), () => _logout(context), color: DColors.negative),
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(IconData icon, String title, VoidCallback onTap, {Color? color}) {
    return Pressable(
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: DSpace.x2),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color ?? DColors.textSecondary),
              const SizedBox(width: DSpace.x3),
              Text(title, style: DText.body.copyWith(color: color ?? DColors.text)),
            ],
          ),
        ),
      ),
    );
  }
}

/// English / العربية. Each option is written in its own language.
class _LanguageSwitch extends StatelessWidget {
  const _LanguageSwitch();

  @override
  Widget build(BuildContext context) {
    final current = AppLang.instance.code;
    Widget option(String code, String label) {
      final on = current == code;
      return Expanded(
        child: Pressable(
          onTap: () => AppLang.instance.set(code),
          child: AnimatedContainer(
            duration: DMotion.fast,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? DColors.raised : Colors.transparent,
              borderRadius: BorderRadius.circular(DRadius.control - 2),
              border: Border.all(color: on ? DColors.hairline : Colors.transparent),
            ),
            child: Text(label, style: DText.caption.copyWith(color: on ? DColors.text : DColors.textSecondary)),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DSpace.x2),
      child: Row(
        children: [
          const Icon(Icons.translate_rounded, size: 20, color: DColors.textSecondary),
          const SizedBox(width: DSpace.x3),
          Text(tr('Language'), style: DText.body),
          const SizedBox(width: DSpace.x3),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                border: Border.all(color: DColors.hairline),
                borderRadius: BorderRadius.circular(DRadius.control),
              ),
              child: Row(children: [option('en', 'English'), option('ar', 'العربية')]),
            ),
          ),
        ],
      ),
    );
  }
}
