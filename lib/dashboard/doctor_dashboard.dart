// ignore_for_file: dead_code, use_build_context_synchronously
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';
import '../providers/language_provider.dart';
import '../loginpage.dart';
import '../auth_service.dart';
import 'role_guard.dart';
import '../Shared/waiting_list_page.dart';
import '../Doctor/examined_patients_page.dart';
import '../Doctor/doctor_sidebar.dart';
import '../Doctor/prescription_page.dart';
import '../utils/name_utils.dart';
import '../Doctor/doctor_xray_request_page.dart';
import '../Doctor/clinical_procedures_form.dart';
import '../Doctor/cbct_approvals_page.dart';
import '../utils/logout_manager.dart';
import '../utils/named_route.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:dcs/config/api_config.dart';
import '../Shared/dashboard_branding.dart';

class SupervisorDashboard extends StatelessWidget {
  const SupervisorDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleGuard(
      allowedRole: UserRole.doctor,
      child: _SupervisorDashboardContent(),
    );
  }
}

class _SupervisorDashboardContent extends StatefulWidget {
  const _SupervisorDashboardContent();

  @override
  State<_SupervisorDashboardContent> createState() =>
      _SupervisorDashboardState();
}

class _SupervisorDashboardState extends State<_SupervisorDashboardContent> {
  // Helper to build a feature box. Replace with your actual implementation if needed.
  Widget _buildFeatureBox(BuildContext context, dynamic icon, String title,
      Color color, VoidCallback onTap) {
    final width = MediaQuery.of(context).size.width;
    final isSmallScreen = width < 350;
    final isTablet = width >= 600;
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
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center, // ✅ التصحيح هنا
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
                        width: isSmallScreen ? 24 : (isTablet ? 40 : 30),
                        height: isSmallScreen ? 24 : (isTablet ? 40 : 30),
                        color: color,
                        colorBlendMode: BlendMode.srcIn,
                      )
                    : Icon(
                        icon as IconData,
                        size: isSmallScreen ? 24 : (isTablet ? 40 : 30),
                        color: color,
                      ),
              ),
              SizedBox(height: isTablet ? 16 : 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: isSmallScreen ? 14 : (isTablet ? 18 : 16),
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
      ),
    );
  }

  List<String> allowedFeatures = [];
  final Color primaryColor = const Color(0xFF2A7A94);
  final Color accentColor = const Color(0xFF4AB8D8);
  String? _supervisorUid;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String _supervisorName = '';
  String _supervisorImageUrl = '';
  bool _isLoading = true;
  bool _hasError = false;
  final int _retryCount = 0;
  final int _maxRetries = 3;
  bool _isSidebarVisible = false;

  bool hasNewNotification = false;
  bool _isDean = false;

  final Map<String, Map<String, String>> _translations = {
    'supervisor': {'ar': 'مشرف', 'en': 'Supervisor'},
    'initial_examination': {'ar': 'الفحص الأولي', 'en': 'Initial Examination'},
    'students_evaluation': {'ar': 'تقييم الطلاب', 'en': 'Students Evaluation'},
    'waiting_list': {'ar': 'قائمة الانتظار', 'en': 'Waiting List'},
    'appointments': {'ar': 'المواعيد', 'en': 'Appointments'},
    'reports': {'ar': 'التقارير', 'en': 'Reports'},
    'profile': {'ar': 'الملف الشخصي', 'en': 'Profile'},
    'history': {'ar': 'السجل', 'en': 'History'},
    'xray_request': {'ar': 'طلب أشعة', 'en': 'X-Ray Request'},
    'cbct_approvals': {'ar': 'موافقات CBCT', 'en': 'CBCT Approvals'},
    'clinical_procedures': {
      'ar': 'الإجراءات السريرية',
      'en': 'Clinical Procedures'
    },
    'examined_patients': {'ar': 'المرضى المفحوصين', 'en': 'Examined Patients'},
    'prescription': {'ar': 'الوصفات الطبية', 'en': 'Prescription'},
    'error_loading_data': {
      'ar': 'خطأ في تحميل البيانات',
      'en': 'Error loading data'
    },
    'retry': {'ar': 'إعادة المحاولة', 'en': 'Retry'},
    'close': {'ar': 'إغلاق', 'en': 'Close'},
    'signing_out': {'ar': 'جاري تسجيل الخروج...', 'en': 'Signing out...'},
    'sign_out_error': {'ar': 'خطأ في تسجيل الخروج', 'en': 'Sign out error'},
    'hide_sidebar': {'ar': 'إخفاء القائمة الجانبية', 'en': 'Hide sidebar'},
    'show_sidebar': {'ar': 'إظهار القائمة الجانبية', 'en': 'Show sidebar'},
  };

  // ✅ دالة للحصول على التوكن من SharedPreferences
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  // ✅ دالة للحصول على headers مع التوكن
  Future<Map<String, String>> _getAuthHeaders() async {
    final token = await _getToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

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
    _loadSupervisorData();
  }

  Future<void> _loadSupervisorData() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    bool deanFlag = false;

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

      final userData = json.decode(userDataJson);
      _supervisorUid = userData['USER_ID']?.toString();
      deanFlag = (userData['IS_DEAN']?.toString() ?? '0') == '1';

      final headers = await _getAuthHeaders();
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/API/doctors/simple/$_supervisorUid'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        // منح صلاحية الموافقات للعميد أو للمستخدم الإداري (ROLE == 'admin')
        List<String> features = _processAllowedFeatures(responseData);
        try {
          final prefs = await SharedPreferences.getInstance();
          final role = prefs.getString('ROLE') ?? userData['ROLE']?.toString();
          if ((deanFlag || (role != null && role == 'admin')) &&
              !features.contains('cbct_approvals')) {
            features.add('cbct_approvals');
          }
        } catch (_) {}

        // ✅ تحديث الحالة مرة واحدة بعد اكتمال جميع العمليات
        setState(() {
          _isDean = deanFlag;
          allowedFeatures = features;
          _updateSupervisorData(userData);
          _isLoading = false;
          _hasError = false;
        });
      } else {
        // ✅ تحديث الحالة للبيانات الاحتياطية
        List<String> features = _processAllowedFeatures(userData);
        try {
          final prefs = await SharedPreferences.getInstance();
          final role = prefs.getString('ROLE') ?? userData['ROLE']?.toString();
          if ((deanFlag || (role != null && role == 'admin')) &&
              !features.contains('cbct_approvals')) {
            features.add('cbct_approvals');
          }
        } catch (_) {}

        setState(() {
          _isDean = deanFlag;
          _updateSupervisorData(userData);
          allowedFeatures = features;
          _isLoading = false;
          _hasError = false;
        });

      }
    } catch (e) {
      setState(() {
        _isDean = deanFlag;
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  // ✅ دالة لمعالجة allowedFeatures - معدلة لتعيد القائمة
  List<String> _processAllowedFeatures(Map<String, dynamic> data) {
    List<String> features = [];

    try {

      // المحاولة 1: من الحقل doctor ثم ALLOWED_FEATURES
      if (data['doctor'] != null && data['doctor'] is Map) {
        final doctorData = data['doctor'] as Map<String, dynamic>;

        if (doctorData['ALLOWED_FEATURES'] is List) {
          features = List<String>.from(doctorData['ALLOWED_FEATURES']);
        }
      }
      // المحاولة 2: من الحقل الجديد allowedFeatures في جدول الأطباء
      else if (data['allowedFeatures'] is List) {
        features = List<String>.from(data['allowedFeatures']);
      }
      // المحاولة 3: من الحقل ALLOWED_FEATURES في جدول الأطباء
      else if (data['ALLOWED_FEATURES'] is List) {
        features = List<String>.from(data['ALLOWED_FEATURES']);
      }
      // المحاولة 4: من نص JSON في ALLOWED_FEATURES
      else if (data['ALLOWED_FEATURES'] is String) {
        try {
          final parsed = json.decode(data['ALLOWED_FEATURES']);
          if (parsed is List) {
            features = List<String>.from(parsed);
          }
        // ignore: empty_catches
        } catch (e) {
        }
      }

      // ✅ إذا لم توجد فيتشرز، نستخدم الفيتشرز الافتراضية للدكتور
      if (features.isEmpty) {
        features = _getDefaultDoctorFeatures();
      }

      // منح العميد صلاحية الموافقات على CBCT دائماً
      if (_isDean && !features.contains('cbct_approvals')) {
        features.add('cbct_approvals');
      }

      // ✅ إذا كانت الفيتشرز أكثر من 2، نحددها حسب ما هو موجود في الداتا بيز
    } catch (e) {
      features = _getDefaultDoctorFeatures();
    }

    return features;
  }

  // ✅ دالة للحصول على الفيتشرز الافتراضية للدكتور
  List<String> _getDefaultDoctorFeatures() {
    return [
      'waiting_list',
      'clinical_procedures_form',
    ];
  }

  void _updateSupervisorData(Map data) {
    final name = extractFullName(Map<String, dynamic>.from(data));

    // ✅ جلب الصورة من IMAGE (من جدول users)
    final imageData = data['IMAGE']?.toString().trim() ?? '';
    String imageUrl = '';
    if (imageData.isNotEmpty &&
        (imageData.startsWith('http://') || imageData.startsWith('https://'))) {
      imageUrl = imageData;
    }

    _supervisorName = name.isNotEmpty
        ? _isArabic(context)
            ? "د. $name"
            :"د. $name"
        : _translate(context, 'supervisor');
    _supervisorImageUrl = imageUrl;
  }

  Future<void> _loadSupervisorDataOnce() async {
    await _loadSupervisorData();
    if (_hasError && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_translate(context, 'error_loading_data')),
          duration: const Duration(seconds: 3),
        ),
      );
    }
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
            child: Text(
              _translate(context, 'close'),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  String _translate(BuildContext context, String key) {
    final languageProvider =
        Provider.of<LanguageProvider>(context, listen: false);
    return _translations[key]?[languageProvider.currentLocale.languageCode] ??
        key;
  }

  bool _isArabic(BuildContext context) {
    final languageProvider =
        Provider.of<LanguageProvider>(context, listen: false);
    return languageProvider.currentLocale.languageCode == 'ar';
  }

  String _getErrorMessage() {
    return _translate(context, 'error_loading_data');
  }

  Future<void> _signOut() async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 20),
                Text(_translate(context, 'signing_out')),
              ],
            ),
          );
        },
      );

      await Future.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;

      Navigator.of(context).pop();
      await logoutAndNavigateToLogin(context);
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_translate(context, 'sign_out_error')}: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final mediaQuery = MediaQuery.of(context);
    final isSmallScreen = mediaQuery.size.width < 350;
    final isLargeScreen = mediaQuery.size.width >= 900;

    // ignore: deprecated_member_use
    return WillPopScope(
      onWillPop: () async {
        ScaffoldMessenger.of(context).clearMaterialBanners();
        return true;
      },
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          backgroundColor: primaryColor,
          title: Text(
            'AAUP Dental Clinics',
            style: TextStyle(
              color: Colors.white,
              fontSize: isSmallScreen ? 16 : 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: const Icon(Icons.menu, color: Colors.white),
            onPressed: () {
              if (isLargeScreen) {
                setState(() {
                  _isSidebarVisible = !_isSidebarVisible;
                });
              } else {
                _scaffoldKey.currentState?.openDrawer();
              }
            },
            tooltip: _isSidebarVisible
                ? _translate(context, 'hide_sidebar')
                : _translate(context, 'show_sidebar'),
          ),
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
        drawer: !isLargeScreen
            ? DoctorSidebar(
                primaryColor: primaryColor,
                accentColor: accentColor,
                userName: _supervisorName,
                userImageUrl: _supervisorImageUrl,
                onLogout: _signOut,
                parentContext: context,
                translate: _translate,
                doctorUid: _supervisorUid ?? '',
                allowedFeatures: allowedFeatures,
              )
            : null,
        body: Stack(
          children: [
            if (isLargeScreen && _isSidebarVisible)
              Directionality(
                textDirection:
                    _isArabic(context) ? TextDirection.rtl : TextDirection.ltr,
                child: SizedBox(
                  width: 260,
                  child: DoctorSidebar(
                    primaryColor: primaryColor,
                    accentColor: accentColor,
                    userName: _supervisorName,
                    userImageUrl: _supervisorImageUrl,
                    onLogout: _signOut,
                    parentContext: context,
                    collapsed: false,
                    translate: _translate,
                    doctorUid: _supervisorUid ?? '',
                    allowedFeatures: allowedFeatures,
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.only(
                left:
                    (isLargeScreen && _isSidebarVisible && !_isArabic(context))
                        ? 260
                        : 0,
                right:
                    (isLargeScreen && _isSidebarVisible && _isArabic(context))
                        ? 260
                        : 0,
              ),
              child: Directionality(
                textDirection:
                    _isArabic(context) ? TextDirection.rtl : TextDirection.ltr,
                child: _buildBody(context),
              ),
            ),
          ],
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
            Text(_getErrorMessage(), style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _loadSupervisorDataOnce,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: Text(_translate(context, 'retry'),
                  style: const TextStyle(color: Colors.white)),
            ),
            if (_retryCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text('($_retryCount/$_maxRetries)',
                    style: const TextStyle(color: Colors.grey)),
              ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final mediaQuery = MediaQuery.of(context);
        final allFeatureBoxes = [
          {
            'key': 'waiting_list',
            'icon': Icons.list_alt,
            'title': _translate(context, 'waiting_list'),
            'color': primaryColor,
            'onTap': () {
              Navigator.push(
                context,
                namedRoute(
                  '/doctor/waiting-list',
                  (context) => WaitingListPage(
                    userRole: 'doctor',
                    allowedFeatures: allowedFeatures,
                  ),
                ),
              );
            }
          },
          {
            'key': 'clinical_procedures_form',
            'icon': Icons.medical_information,
            'title': _isArabic(context)
                ? 'نموذج الإجراءات السريرية'
                : 'Clinical Procedures Form',
            'color': Colors.redAccent,
            'onTap': () {
              if (_supervisorUid != null) {
                Navigator.push(
                  context,
                  namedRoute(
                    '/doctor/clinical-procedures',
                    (context) => ClinicalProceduresForm(uid: _supervisorUid!),
                  ),
                );
              }
            }
          },
          {
            'key': 'examined_patients',
            'icon': Icons.check_circle,
            'title': _translate(context, 'examined_patients'),
            'color': Colors.teal,
            'onTap': () {
              Navigator.push(
                context,
                namedRoute(
                  '/doctor/examined-patients',
                  (context) => DoctorExaminedPatientsPage(
                    doctorName: _supervisorName,
                    doctorImageUrl: _supervisorImageUrl,
                    currentUserId: _supervisorUid,
                    userAllowedFeatures: allowedFeatures,
                  ),
                ),
              );
            }
          },
          {
            'key': 'prescription',
            'icon': Icons.medical_services,
            'title': _translate(context, 'prescription'),
            'color': Colors.deepPurple,
            'onTap': () {
              Navigator.push(
                context,
                namedRoute(
                  '/doctor/prescription',
                  (context) => PrescriptionPage(
                    uid: _supervisorUid!,
                  ),
                ),
              );
            }
          },
          {
            'key': 'xray_request',
            'icon': 'lib/assets/dental-x-ray.png',
            'title': _translate(context, 'xray_request'),
            'color': Colors.orange,
            'onTap': () {
              Navigator.push(
                context,
                namedRoute('/doctor/xray-request',
                    (context) => const DoctorXrayRequestPage()),
              );
            }
          },
          {
            'key': 'cbct_approvals',
            'icon': Icons.verified,
            'title': _translate(context, 'cbct_approvals'),
            'color': Colors.redAccent,
            'onTap': () {
              Navigator.push(
                context,
                namedRoute('/doctor/cbct-approvals',
                    (context) => const CbctApprovalsPage()),
              );
            }
          },
        ];

        // تصفية الفيتشرز بناءً على allowedFeatures
        final features = allFeatureBoxes
            .where((f) => allowedFeatures.contains(f['key']))
            .toList();

        final width = constraints.maxWidth;
        final isSmallScreen = width < 350;
        final isWide = width > 900;
        final isTablet = width >= 600 && width <= 900;
        final crossAxisCount = isWide ? 4 : (isTablet ? 3 : 2);
        final gridChildAspectRatio = isWide ? 1.1 : (isTablet ? 1.2 : 1.1);

        return Stack(
          children: [
            Container(
              decoration: const BoxDecoration(
                color: Colors.white,
              ),
            ),
            SingleChildScrollView(
              padding: EdgeInsets.only(
                bottom: mediaQuery.padding.bottom + (isSmallScreen ? 10 : 20),
              ),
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
                          // اسم الدكتور مع صورته في الوسط
                          Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                (_supervisorImageUrl.isNotEmpty &&
                                        (_supervisorImageUrl
                                                .startsWith('http://') ||
                                            _supervisorImageUrl
                                                .startsWith('https://')))
                                    ? CircleAvatar(
                                        radius: isSmallScreen
                                            ? 30
                                            : (isWide
                                                ? 55
                                                : (isTablet ? 45 : 40)),
                                        backgroundColor:
                                            Colors.white.withAlpha(204),
                                        child: ClipOval(
                                          child: Image.network(
                                            _supervisorImageUrl,
                                            width: isSmallScreen
                                                ? 60
                                                : (isWide
                                                    ? 110
                                                    : (isTablet ? 90 : 80)),
                                            height: isSmallScreen
                                                ? 60
                                                : (isWide
                                                    ? 110
                                                    : (isTablet ? 90 : 80)),
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (context, error, stackTrace) =>
                                                    const Icon(Icons.error,
                                                        color: Colors.red),
                                          ),
                                        ),
                                      )
                                    : CircleAvatar(
                                        radius: isSmallScreen
                                            ? 30
                                            : (isWide
                                                ? 55
                                                : (isTablet ? 45 : 40)),
                                        backgroundColor:
                                            Colors.white.withAlpha(204),
                                        child: Icon(
                                          Icons.person,
                                          size: isSmallScreen
                                              ? 30
                                              : (isWide
                                                  ? 55
                                                  : (isTablet ? 45 : 40)),
                                          color: accentColor,
                                        ),
                                      ),
                                SizedBox(
                                    height:
                                        isWide ? 30 : (isTablet ? 25 : 15)),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8),
                                  child: Text(
                                    _supervisorName,
                                    style: TextStyle(
                                      fontSize: isSmallScreen
                                          ? 16
                                          : (isWide
                                              ? 28
                                              : (isTablet ? 22 : 20)),
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (features.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Icon(Icons.info_outline,
                              size: 50, color: Colors.grey.shade400),
                          const SizedBox(height: 10),
                          Text(
                            _isArabic(context)
                                ? 'لا توجد صلاحيات متاحة حالياً'
                                : 'No features available at the moment',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey.shade600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: features.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: 15,
                          mainAxisSpacing: 15,
                          childAspectRatio: gridChildAspectRatio,
                        ),
                        itemBuilder: (context, index) {
                          final feature = features[index];
                          return _buildFeatureBox(
                            context,
                            feature['icon'],
                            feature['title'] as String,
                            feature['color'] as Color,
                            feature['onTap'] as VoidCallback,
                          );
                        },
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

}