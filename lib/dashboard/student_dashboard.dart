// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import '../providers/language_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import '../loginpage.dart';
import '../auth_service.dart';
import 'role_guard.dart';
import '../Student/student_add_patient_page.dart';
import '../Student/examined_patients_page.dart';
import '../Student/student_pending_patients_page.dart';
import '../Student/student_sidebar.dart';
import '../Student/student_xray_upload_page.dart';
import '../utils/name_utils.dart';
import '../utils/logout_manager.dart';
import '../utils/named_route.dart';
import '../Student/student_appointments_page.dart';
import 'package:dcs/config/api_config.dart';
import '../Shared/dashboard_branding.dart';

class StudentDashboard extends StatelessWidget {
  const StudentDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleGuard(
      allowedRole: UserRole.dental_student,
      child: _StudentDashboardContent(),
    );
  }
}

class _StudentDashboardContent extends StatefulWidget {
  const _StudentDashboardContent();

  @override
  State<_StudentDashboardContent> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<_StudentDashboardContent> {
  final Color primaryColor = const Color(0xFF2A7A94);
  final Color accentColor = const Color(0xFF4AB8D8);

  String _userName = '';
  String _userImageUrl = '';
  int? _studyYear;
  List<Map<String, dynamic>> assignedPatients = [];
  bool _isLoading = true;
  bool _hasError = false;
  final int _retryCount = 0;
  final int _maxRetries = 3;

  bool hasNewNotification = false;
  String? _currentUserId;

  final Map<String, Map<String, String>> _translations = {
    'student_dashboard': {'ar': 'لوحة الطالب', 'en': 'Student Dashboard'},
    'view_examinations': {'ar': 'عرض الفحوصات', 'en': 'View Examinations'},
    'examine_patient': {'ar': 'فحص المريض', 'en': 'Examine Patient'},
    'add_patient': {'ar': 'إضافة مريض', 'en': 'Add Patient'},
    'student': {'ar': 'طالب', 'en': 'Student'},
    'study_year': {'ar': 'السنة الدراسية', 'en': 'Study Year'},
    'home': {'ar': 'الرئيسية', 'en': 'Home'},
    'settings': {'ar': 'الإعدادات', 'en': 'Settings'},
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
    'close': {'ar': 'إغلاق', 'en': 'Close'},
    'my_appointments': {'ar': 'مواعيدي', 'en': 'My Appointments'},
    'pending_patients': {'ar': 'المرضى المعلّقين', 'en': 'Pending patients'},
    'upload_xray': {'ar': 'رفع الأشعة', 'en': 'Upload X-ray'},
  };

  @override
  void initState() {
    super.initState();
    _validateAndLoadStudentData();
  }

  Future<void> _validateAndLoadStudentData() async {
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
    _loadStudentData();
  }

  Future<void> _loadStudentData() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final userDataJson = prefs.getString('userData');
      if (userDataJson == null) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
        return;
      }
      final data = json.decode(userDataJson);
      final name = extractFullName(Map<String, dynamic>.from(data));
      final userId = data['USER_ID']?.toString() ?? '';
      final localStudyYear = data['STUDY_YEAR'];
      // الصورة من IMAGE إذا كانت رابط مباشر
      final imageData = data['IMAGE']?.toString().trim() ?? '';
      String imageUrl = '';
      if (imageData.isNotEmpty &&
          (imageData.startsWith('http://') ||
              imageData.startsWith('https://'))) {
        imageUrl = imageData;
      }
      setState(() {
        _userName = name.isNotEmpty ? name : _translate(context, 'student');
        _userImageUrl = imageUrl;
        if (localStudyYear != null) {
          _studyYear = int.tryParse(localStudyYear.toString());
        }
        _currentUserId = userId.isNotEmpty ? userId : null;
        _isLoading = false;
        _hasError = false;
      });

      if (_studyYear == null && userId.isNotEmpty) {
        _loadStudyYear(userId);
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  Future<void> _loadStudyYear(String userId) async {
    try {
      final response = await http
          .get(Uri.parse('${ApiConfig.baseUrl}/API/students/$userId'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final studyYear = data['STUDY_YEAR'];
        if (mounted && studyYear != null) {
          setState(() {
            _studyYear = int.tryParse(studyYear.toString());
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading study year: $e');
    }
  }

  String _translate(BuildContext context, String key) {
    final languageProvider =
        Provider.of<LanguageProvider>(context, listen: false);
    return _translations[key]![languageProvider.currentLocale.languageCode] ??
        '';
  }

  bool _isArabic(BuildContext context) {
    final languageProvider =
        Provider.of<LanguageProvider>(context, listen: false);
    return languageProvider.currentLocale.languageCode == 'ar';
  }

  String _getErrorMessage() {
    return _translate(context, 'error_loading_data');
  }

  Future<void> _logout() async {
    await logoutAndNavigateToLogin(context);
  }

  void _openStudentXrayUpload(BuildContext context) {
    Navigator.push(
      context,
      namedRoute(
        '/student/xray-upload',
        (context) => StudentXrayUploadPage(
          studentId: _currentUserId ?? '',
          studentName: _userName,
          studentImageUrl: _userImageUrl,
        ),
      ),
    );
  }

  void _handleSidebarFeature(BuildContext context, String feature) {
    if (feature == 'xray_upload') {
      _openStudentXrayUpload(context);
    }
  }

  void showDashboardBanner(String message,
      {Color backgroundColor = Colors.green}) {
    ScaffoldMessenger.of(context).clearMaterialBanners();
    ScaffoldMessenger.of(context).showMaterialBanner(
      MaterialBanner(
        backgroundColor: Colors.transparent,
        elevation: 0,
        content: Container(
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                // ignore: deprecated_member_use
                color: Colors.black.withOpacity(0.15),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0, bottom: 4.0),
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                textStyle: const TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: () =>
                  ScaffoldMessenger.of(context).clearMaterialBanners(),
              child: const Text('إغلاق'),
            ),
          ),
        ],
        forceActionsBelow: true,
      ),
    );
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        ScaffoldMessenger.of(context).clearMaterialBanners();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final mediaQuery = MediaQuery.of(context);
    final isSmallScreen = mediaQuery.size.width < 350;

    return Directionality(
      textDirection: _isArabic(context) ? TextDirection.rtl : TextDirection.ltr,
      // ignore: deprecated_member_use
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
              Stack(
                children: [
                  if (hasNewNotification)
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              IconButton(
                onPressed: _logout,
                icon: const Icon(Icons.logout, color: Colors.white),
              )
            ],
          ),
          drawer: StudentSidebar(
            studentName: _userName,
            studentImageUrl: _userImageUrl,
            studentId: _currentUserId ?? '',
            allowedFeatures: const [
              'examined_patients',
              'add_patient',
              'appointments',
              'xray_upload',
            ],
            onFeatureTap: _handleSidebarFeature,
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
              onPressed: _loadStudentData,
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
            if (_retryCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  '($_retryCount/$_maxRetries)',
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
          ],
        ),
      );
    }

    final mediaQuery = MediaQuery.of(context);
    final isSmallScreen = mediaQuery.size.width < 350;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 900;
        final gridCount = isWide ? 4 : (constraints.maxWidth > 600 ? 3 : 2);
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
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Stack(
                      children: [
                        const DashboardHeaderBrandBackground(
                          borderRadius: BorderRadius.all(Radius.circular(15)),
                        ),
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0x33000000),
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                        ),
                        Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _userImageUrl.isNotEmpty
                                  ? CircleAvatar(
                                      radius: isSmallScreen ? 30 : 40,
                                      backgroundColor: Colors.white
                                          .withAlpha((0.8 * 255).toInt()),
                                      child: ClipOval(
                                        child: Image.network(
                                          _userImageUrl,
                                          width: isSmallScreen ? 60 : 80,
                                          height: isSmallScreen ? 60 : 80,
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (context, error, stackTrace) =>
                                                  Icon(
                                            Icons.person,
                                            size: isSmallScreen ? 30 : 40,
                                            color: accentColor,
                                          ),
                                        ),
                                      ),
                                    )
                                  : CircleAvatar(
                                      radius: isSmallScreen ? 30 : 40,
                                      backgroundColor: Colors.white
                                          .withAlpha((0.8 * 255).toInt()),
                                      child: Icon(
                                        Icons.person,
                                        size: isSmallScreen ? 30 : 40,
                                        color: accentColor,
                                      ),
                                    ),
                              const SizedBox(height: 15),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                child: Text(
                                  _userName,
                                  style: TextStyle(
                                    fontSize: isSmallScreen ? 16 : 20,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _translate(context, 'student'),
                                style: TextStyle(
                                  fontSize: isSmallScreen ? 14 : 16,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_translate(context, 'study_year')}: ${_studyYear?.toString() ?? '-'}',
                                style: TextStyle(
                                  fontSize: isSmallScreen ? 12 : 14,
                                  // ignore: deprecated_member_use
                                  color: Colors.white.withOpacity(0.9),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: gridCount,
                      crossAxisSpacing: 15,
                      mainAxisSpacing: 15,
                      childAspectRatio: 1.1,
                      children: [
                        _buildFeatureBox(
                          context,
                          Icons.assignment,
                          _translate(context, 'view_examinations'),
                          primaryColor,
                          onTap: () {
                            final languageProvider =
                                Provider.of<LanguageProvider>(context,
                                    listen: false);
                            if (!languageProvider.isEnglish) {
                              languageProvider.setLocale(const Locale('en'));
                            }
                            Navigator.push(
                              context,
                              namedRoute(
                                '/student/examined-patients',
                                (context) => StudentExaminedPatientsPage(
                                  studentName: _userName,
                                  studentImageUrl: _userImageUrl,
                                  currentUserId: _currentUserId,
                                  userAllowedFeatures: const [
                                    'examined_patients',
                                    'add_patient',
                                    'xray_upload',
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        _buildFeatureBox(
                          context,
                          Icons.person_add,
                          _translate(context, 'add_patient'),
                          Colors.blue,
                          onTap: () {
                            Navigator.push(
                              context,
                              namedRoute(
                                '/student/add-patient',
                                (context) => const StudentAddPatientPage(),
                              ),
                            );
                          },
                        ),
                        _buildFeatureBox(
                          context,
                          Icons.calendar_today,
                          _translate(context, 'my_appointments'),
                          Colors.orange,
                          onTap: () {
                            Navigator.push(
                              context,
                              namedRoute(
                                '/student/appointments',
                                (context) => const StudentAppointmentsPage(),
                              ),
                            );
                          },
                        ),
                        _buildFeatureBox(
                          context,
                          Icons.hourglass_empty,
                          _translate(context, 'pending_patients'),
                          Colors.green,
                          onTap: () {
                            Navigator.push(
                              context,
                              namedRoute(
                                '/student/pending-patients',
                                (context) => const StudentPendingPatientsPage(),
                              ),
                            );
                          },
                        ),
                        _buildFeatureBox(
                          context,
                          'lib/assets/dental-x-ray.png',
                          _translate(context, 'upload_xray'),
                          Colors.purple,
                          onTap: () => _openStudentXrayUpload(context),
                        ),
                      ],
                    ),
                  ),
                  const DashboardBrandFooter(),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildFeatureBox(
    BuildContext context,
    dynamic icon,
    String title,
    Color color, {
    int badgeCount = 0,
    required VoidCallback onTap,
  }) {
    final width = MediaQuery.of(context).size.width;
    final isSmallScreen = width < 350;
    final isTablet = width >= 600 && width <= 900;
    final isWide = width > 900;

    return Material(
      borderRadius: BorderRadius.circular(15),
      elevation: 3,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Stack(
            children: [
              // المحتوى الرئيسي - متمركز بالكامل
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment:
                      CrossAxisAlignment.center, // ✅ التصحيح هنا
                  children: [
                    Container(
                      padding: EdgeInsets.all(isTablet ? 18 : 12),
                      decoration: BoxDecoration(
                        color: color.withAlpha(25),
                        shape: BoxShape.circle,
                      ),
                      child: icon is String
                          ? Image.asset(
                              icon,
                              width: isSmallScreen
                                  ? 24
                                  : (isWide ? 40 : (isTablet ? 40 : 30)),
                              height: isSmallScreen
                                  ? 24
                                  : (isWide ? 40 : (isTablet ? 40 : 30)),
                              color: color,
                              colorBlendMode: BlendMode.srcIn,
                            )
                          : Icon(
                              icon as IconData,
                              size: isSmallScreen
                                  ? 24
                                  : (isWide ? 40 : (isTablet ? 40 : 30)),
                              color: color,
                            ),
                    ),
                    SizedBox(height: isWide ? 16 : (isTablet ? 16 : 8)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: isSmallScreen
                              ? 14
                              : (isWide ? 18 : (isTablet ? 18 : 16)),
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              if (badgeCount > 0)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      badgeCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}