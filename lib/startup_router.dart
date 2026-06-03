import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'auth_service.dart';
import 'loginpage.dart';
import 'providers/language_provider.dart';

class StartupRouter extends StatefulWidget {
  const StartupRouter({super.key});

  @override
  State<StartupRouter> createState() => _StartupRouterState();
}

class _StartupRouterState extends State<StartupRouter> {
  // ✅ مش final — عشان نقدر نغيرها لو صار خطأ
  bool _checking = true;

  // ✅ جدول موحد: كل role → dashboard route الخاص فيها
  // السبب: بدل ما يتكرر المنطق بـ _routeForRole و _isValidRoute
  static const Map<UserRole, String> _dashboardForRole = {
    UserRole.patient:        '/patient-dashboard',
    UserRole.dental_student: '/student-dashboard',
    UserRole.doctor:         '/doctor-dashboard',
    UserRole.secretary:      '/secretary-dashboard',
    UserRole.nurse:          '/nurse-dashboard',
    UserRole.admin:          '/admin-dashboard',
    UserRole.security:       '/security-dashboard',
    UserRole.radiology:      '/radiology-dashboard',
  };

  @override
  void initState() {
    super.initState();
    _redirect();
  }

  Future<void> _redirect() async {
    try {
      final isLoggedIn = await AuthService.isLoggedIn();
      if (!mounted) return;

      if (!isLoggedIn) {
        _navigateToLogin();
        return;
      }

      // ✅ جلب كل البيانات بالتوازي بدل 4 استدعاءات منفصلة
      final results = await Future.wait([
        AuthService.getUserRole(),
        AuthService.getUserId(),
        AuthService.getUserData(),
        AuthService.getLastRoute(),
      ]);

      if (!mounted) return;

      final roleString = results[0] as String?;
      final userId     = results[1] as String?;
      final userData   = results[2] as Map<String, dynamic>?;
      final lastRoute  = results[3] as String?;

      // ✅ Provider بعد mounted check مباشرة — آمن من مشكلة context بعد await
      final languageProvider = Provider.of<LanguageProvider>(
        context,
        listen: false,
      );

      UserRole? userRole;
      final trimmedRole = roleString?.trim();
      if (trimmedRole != null && trimmedRole.isNotEmpty) {
        userRole = languageProvider.parseUserRole(trimmedRole);
      }

      if (userRole != null && userId != null) {
        languageProvider.setUserData(
          role: userRole,
          userId: userId,
          userName: userData?['FULL_NAME']?.toString(),
          userImage: userData?['IMAGE']?.toString(),
        );
      }

      // ✅ الـ dashboard للدور الحالي
      final dashboardRoute = _dashboardForRole[userRole];

      // ✅ لو الـ lastRoute هو نفس dashboard اليوزر، استخدمه
      // لو لا (sub-page أو route تاني) — ارجع للداشبورد
      // هذا يحل مشكلة الـ reload اللي كان بيرجع على sub-page بدون arguments
      final routeToNavigate =
          (lastRoute != null && lastRoute == dashboardRoute)
              ? lastRoute
              : dashboardRoute;

      if (!mounted) return;

      if (routeToNavigate == null) {
        _navigateToLogin();
        return;
      }

      Navigator.of(context).pushReplacementNamed(routeToNavigate);
    } catch (e) {
      // ✅ لو صار أي خطأ غير متوقع — وقف اللودينج وروح للـ login
      if (mounted) {
        setState(() => _checking = false);
        _navigateToLogin();
      }
    }
  }

  void _navigateToLogin() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: _checking
            ? const CircularProgressIndicator()
            : const SizedBox.shrink(),
      ),
    );
  }
}