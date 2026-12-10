import 'package:material_ui/material_ui.dart';

import '../services/session_service.dart';
import '../config/api_config.dart';
import '../widgets/ui.dart';

// ✅ استدعاء الصفحات
import 'client_home_screen.dart';
import 'contractor_home_screen.dart';
import 'profile_screen.dart';
import 'my_projects_page.dart';

import 'contractors_page.dart';
import 'my_offers_page.dart';
import '../i18n/i18n.dart';
import 'contractor_stats_pages.dart'; // فيها MyWorksPage

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  Map<String, dynamic>? _user;

  String get baseUrl => ApiConfig.baseUrl;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  /// دالة لجلب أحدث بيانات للمستخدم من الـ Session
  Future<void> _loadUser() async {
    final u = await SessionService.getUser();
    if (!mounted) return;
    setState(() => _user = u);
  }

  void _goToProfileTab() {
    // بما أن ترتيب البروفايل هو الأخير دائماً (رقم 3)
    setState(() => _index = 3);
  }

  @override
  Widget build(BuildContext context) {
    final role = (_user?["role"] ?? "client").toString().toLowerCase().trim();
    final isContractor = role == "contractor";

    // ✅ مفتاح فريد يعتمد على رابط الصورة لضمان تحديث الـ Widget عند تغييرها
    final profileKey = ValueKey(_user?["profileImage"] ?? "no-image");

    // ====================================================
    // 🏗️ فصل القوائم (Shells) بناءً على الدور
    // ====================================================

    List<Widget> pages;
    List<NavigationDestination> destinations;

    if (isContractor) {
      // 👷‍♂️ إعدادات المقاول (Contractor Shell)
      pages = [
        ContractorHomeScreen(
          user: _user, // يمرر أحدث نسخة محدثة
          baseUrl: baseUrl,
          onRefreshUser: _loadUser,
        ),
        const MyWorksPage(),
        const MyOffersPage(), 
        if (_user != null)
          ProfileScreen(
            key: profileKey, // مهم جداً لإجبار Flutter على إعادة بناء الصفحة عند تغيير الصورة
            user: _user!,
            baseUrl: baseUrl,
            isRoot: true,
            onRefreshUser: _loadUser, // نمرر الدالة لتحديث الحالة هنا عند الحفظ
          )
        else
          const _LoadingPage(),
      ];

      destinations = [
        NavigationDestination(
          icon: Icon(Icons.space_dashboard_outlined),
          selectedIcon: Icon(Icons.space_dashboard_rounded),
          label: tr('Overview'),
        ),
        NavigationDestination(
          icon: Icon(Icons.assignment_outlined),
          selectedIcon: Icon(Icons.assignment_rounded),
          label: tr('Projects'),
        ),
        NavigationDestination(
          icon: Icon(Icons.local_offer_outlined),
          selectedIcon: Icon(Icons.local_offer_rounded),
          label: tr('Offers'),
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: tr('Profile'),
        ),
      ];
    } else {
      // 👤 إعدادات العميل (Client Shell)
      pages = [
        ClientHomeScreen(
          user: _user,
          baseUrl: baseUrl,
          onRefreshUser: _loadUser,
          onOpenProfile: _goToProfileTab,
        ),
        const MyProjectsPage(), 
        const ContractorsPage(), 
        if (_user != null)
          ProfileScreen(
            key: profileKey, // مهم جداً لإجبار التحديث
            user: _user!,
            baseUrl: baseUrl,
            isRoot: true,
            onRefreshUser: _loadUser,
          )
        else
          const _LoadingPage(),
      ];

      destinations = [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: tr('Home'),
        ),
        NavigationDestination(
          icon: Icon(Icons.folder_copy_outlined),
          selectedIcon: Icon(Icons.folder_copy_rounded),
          label: tr('Projects'),
        ),
        NavigationDestination(
          icon: Icon(Icons.engineering_outlined),
          selectedIcon: Icon(Icons.engineering_rounded),
          label: tr('Contractors'),
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: tr('Profile'),
        ),
      ];
    }

    // ====================================================

    return Scaffold(
      // IndexedStack keeps each tab alive; keys above force a rebuild when the photo changes
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: DColors.hairline))),
        child: NavigationBar(
          selectedIndex: _index,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (i) {
            setState(() => _index = i);
            _loadUser();
          },
          destinations: destinations,
        ),
      ),
    );
  }
}

class _LoadingPage extends StatelessWidget {
  const _LoadingPage();
  @override
  Widget build(BuildContext context) => const SafeArea(child: DLoading());
}
