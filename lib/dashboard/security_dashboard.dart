// ignore_for_file: use_build_context_synchronously, deprecated_member_use

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../auth_service.dart';
import '../loginpage.dart';
import '../providers/language_provider.dart';
import '../security/security_appointments_page.dart';
import '../security/security_sidebar.dart';
import '../utils/logout_manager.dart';
import '../Shared/dashboard_branding.dart';

class SecurityDashboard extends StatefulWidget {
  const SecurityDashboard({super.key});

  @override
  State<SecurityDashboard> createState() => _SecurityDashboardState();
}

class _SecurityDashboardState extends State<SecurityDashboard> {
  final Color primaryColor = const Color(0xFF2A7A94);
  final Color accentColor = const Color(0xFF4AB8D8);

  String _userName = '';
  bool _isLoading = true;
  bool _hasError = false;

  final Map<String, Map<String, String>> _translations = {
    'security_dashboard': {'ar': 'لوحة الأمان', 'en': 'Security Dashboard'},
    'face_recognition': {'ar': 'التعرف على الوجه', 'en': 'Face Recognition'},
    'security_officer': {'ar': 'ضابط أمن', 'en': 'Security Officer'},
    'home': {'ar': 'الرئيسية', 'en': 'Home'},
    'settings': {'ar': 'الإعدادات', 'en': 'Settings'},
    'appointments': {'ar': 'المواعيد', 'en': 'All Appointments'},
    'patient_search': {'ar': 'بحث عن مريض', 'en': 'Patient Search'},
    'notifications': {'ar': 'الإشعارات', 'en': 'Notifications'},
    'logout': {'ar': 'تسجيل الخروج', 'en': 'Log Out'},
    'app_name': {
      'ar': 'عيادات أسنان - الجامعة العربية الأمريكية',
      'en': 'AAUP Dental Clinics'
    },
    'error_loading_data': {
      'ar': 'حدث خطأ في تحميل البيانات',
      'en': 'Error loading data'
    },
    'retry': {'ar': 'إعادة المحاولة', 'en': 'Retry'},
    'no_internet': {
      'ar': 'لا يوجد اتصال بالإنترنت',
      'en': 'No internet connection'
    },
    'server_error': {'ar': 'خطأ في السيرفر', 'en': 'Server error'},
  };

  @override
  void initState() {
    super.initState();
    _validateAndLoadData();
  }

  Future<void> _validateAndLoadData() async {
    // 🔥 فحص التوكن قبل تحميل البيانات
    final isTokenValid = await AuthService.validateTokenValidity();
    if (!isTokenValid) {
      await AuthService.logout();
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginPage()),
          (route) => false,
        );
      }
      return;
    }

    // إذا التوكن صالح، حمل البيانات
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    final fallbackName = _translate(context, 'security_officer');

    try {
      final userData = await AuthService.getUserData();
      final fullName = (userData?['FULL_NAME']?.toString().trim() ?? '');
      final displayName = fullName.isNotEmpty ? fullName : fallbackName;

      if (!mounted) return;
      setState(() {
        _userName = displayName;
        _isLoading = false;
        _hasError = false;
      });
    } catch (error) {
      debugPrint('Error loading security profile: $error');
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  Future<void> _signOut() async {
    await logoutAndNavigateToLogin(context);
  }

  String _translate(BuildContext context, String key) {
    final languageProvider =
        Provider.of<LanguageProvider>(context, listen: false);
    final langCode = languageProvider.currentLocale.languageCode;
    final translationMap = _translations[key];
    if (translationMap != null) {
      return translationMap[langCode] ?? translationMap['en'] ?? key;
    }
    return key;
  }

  bool _isArabic(BuildContext context) {
    final languageProvider =
        Provider.of<LanguageProvider>(context, listen: false);
    return languageProvider.currentLocale.languageCode == 'ar';
  }

  String _getErrorMessage() {
    return _translate(context, 'error_loading_data');
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final mediaQuery = MediaQuery.of(context);
    final isSmallScreen = mediaQuery.size.width < 350;

    return Directionality(
      textDirection: _isArabic(context) ? TextDirection.rtl : TextDirection.ltr,
      child: WillPopScope(
        onWillPop: () async {
          ScaffoldMessenger.of(context).clearMaterialBanners();
          return true;
        },
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: primaryColor,
            title: Text(
              _translate(context, 'app_name'),
              style: TextStyle(
                color: Colors.white,
                fontSize: isSmallScreen ? 16 : 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            centerTitle: true,
            actions: [
              IconButton(
                icon: const Icon(Icons.language, color: Colors.white),
                onPressed: () => languageProvider.toggleLanguage(),
              ),
              IconButton(
                onPressed: _signOut,
                icon: const Icon(Icons.logout, color: Colors.white),
              )
            ],
          ),
          drawer: SecuritySidebar(
            primaryColor: primaryColor,
            accentColor: accentColor,
            userName: _userName,
            parentContext: context,
            translate: (ctx, key) => _translate(ctx, key),
            onLogout: _signOut,
          ),
          body: Builder(
            builder: (context) {
              Future.microtask(() {
                final args = ModalRoute.of(context)?.settings.arguments;
                if (args is Map && args['showBanner'] == true) {
                  showDashboardBanner(
                      args['bannerMessage'] ?? 'تمت قراءة الإشعار بنجاح');
                }
              });
              return _buildBody(context);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_hasError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 50, color: Colors.red),
            const SizedBox(height: 20),
            Text(
              _getErrorMessage(),
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _loadProfile,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: Text(
                _translate(context, 'retry'),
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
    }

    final mediaQuery = MediaQuery.of(context);
    final isSmallScreen = mediaQuery.size.width < 350;

    return Stack(
      children: [
        Container(
          decoration: const BoxDecoration(
            color: Colors.white,
          ),
        ),
        SingleChildScrollView(
          padding: EdgeInsets.only(bottom: mediaQuery.padding.bottom + 20),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.all(20),
                height: isSmallScreen ? 160 : 170,
                decoration: BoxDecoration(
                  color: const Color(0x4D000000),
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 10,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    const DashboardHeaderBrandBackground(
                      borderRadius: BorderRadius.all(Radius.circular(15)),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0x33000000),
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildProfileAvatar(isSmallScreen),
                          const SizedBox(height: 10),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              _userName,
                              style: TextStyle(
                                fontSize: isSmallScreen ? 15 : 18,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _translate(context, 'security_officer'),
                            style: TextStyle(
                              fontSize: isSmallScreen ? 13 : 15,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      int crossAxisCount;
                      double childAspectRatio;

                      if (constraints.maxWidth >= 1000) {
                        crossAxisCount = 4;
                        childAspectRatio = 1;
                      } else if (constraints.maxWidth >= 700) {
                        crossAxisCount = 3;
                        childAspectRatio = 1;
                      } else {
                        crossAxisCount = 2;
                        childAspectRatio = 1;
                      }

                      return GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: childAspectRatio,
                        children: [
                          _buildFeatureBox(
                            context,
                            Icons.event_note,
                            _translate(context, 'appointments'),
                            Colors.blue,
                            () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const SecurityAppointmentsPage()),
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const DashboardBrandFooter(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProfileAvatar(bool isSmallScreen) {
    const double whiteOpacity = 0.8;
    final radius = isSmallScreen ? 28.0 : 36.0;
    return CircleAvatar(
      radius: radius,
      backgroundColor: Colors.white.withOpacity(whiteOpacity),
      child: Icon(
        Icons.person,
        size: isSmallScreen ? 28 : 36,
        color: accentColor,
      ),
    );
  }

  void showDashboardBanner(String message,
      {Color backgroundColor = Colors.green}) {
    ScaffoldMessenger.of(context).clearMaterialBanners();
    ScaffoldMessenger.of(context).showMaterialBanner(
      MaterialBanner(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: backgroundColor,
        actions: [
          TextButton(
            onPressed: () =>
                ScaffoldMessenger.of(context).clearMaterialBanners(),
            child: const Text('إغلاق', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureBox(
    BuildContext context,
    IconData icon,
    String title,
    Color color,
    VoidCallback onTap,
  ) {
    final width = MediaQuery.of(context).size.width;
    final isSmallScreen = width < 350;
    final isTablet = width >= 600;
    final isWide = width >= 900;

    final double iconSize =
        isSmallScreen ? 20 : (isWide ? 34 : (isTablet ? 28 : 26));
    final double fontSize =
        isSmallScreen ? 12 : (isWide ? 16 : (isTablet ? 14 : 13));
    final double boxPadding = isWide ? 12 : (isTablet ? 10 : 8);
    const double boxRadius = 16;
    const double boxElevation = 3;
    const double spacing = 10;

    return Material(
      elevation: boxElevation,
      borderRadius: BorderRadius.circular(boxRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(boxRadius),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(boxRadius),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(boxPadding),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: iconSize,
                  color: color,
                ),
              ),
              const SizedBox(height: spacing),
              Text(
                title,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
