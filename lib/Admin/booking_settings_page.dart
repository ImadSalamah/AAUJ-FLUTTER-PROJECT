// ignore_for_file: empty_catches, use_build_context_synchronously, deprecated_member_use, unnecessary_type_check

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import "../Secretry/secretary_sidebar.dart" as secretary;
import '../Admin/admin_sidebar.dart' as admin;
import 'dart:convert';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:provider/provider.dart';
import '../../providers/language_provider.dart';
import 'package:dcs/config/api_config.dart';
import '../auth_service.dart';
import '../loginpage.dart';

// ─── Booking Limits Dialog ────────────────────────────────────────────────────

void showBookingLimitsDialog(BuildContext context) async {
  final TextEditingController fourthYearController = TextEditingController();
  final TextEditingController fifthYearController  = TextEditingController();
  bool loading = false;

  try {
    final response = await http.get(Uri.parse('${ApiConfig.baseUrl}/API/bookingSettings'));
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      fourthYearController.text = data['fourthYearLimit']?.toString() ?? '2';
      fifthYearController.text  = data['fifthYearLimit']?.toString()  ?? '3';
    }
  } catch (e) {
    fourthYearController.text = '2';
    fifthYearController.text  = '3';
  }

  showDialog(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text('حدود الحجوزات اليومية',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Card(
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(Icons.school, color: Color(0xFF2A7A94), size: 20),
                            const SizedBox(width: 8),
                            const Text('طلاب السنة الرابعة',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF2A7A94))),
                          ]),
                          const SizedBox(height: 8),
                          TextField(
                            controller: fourthYearController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'الحد الأقصى للحجوزات اليومية',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.light),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(Icons.school, color: Color(0xFF00B4D8), size: 20),
                            const SizedBox(width: 8),
                            const Text('طلاب السنة الخامسة',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF00B4D8))),
                          ]),
                          const SizedBox(height: 8),
                          TextField(
                            controller: fifthYearController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'الحد الأقصى للحجوزات اليومية',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.light),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('💡 معلومات:',
                            style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2A7A94))),
                        const SizedBox(height: 4),
                        Text(
                          'هذه الإعدادات تحدد الحد الأقصى لعدد الحجوزات التي يمكن لكل طالب القيام بها في اليوم الواحد',
                          style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('إلغاء', style: TextStyle(fontSize: 16)),
              ),
              ElevatedButton(
                onPressed: loading
                    ? null
                    : () async {
                        final fourthYearLimit = int.tryParse(fourthYearController.text);
                        final fifthYearLimit  = int.tryParse(fifthYearController.text);

                        if (fourthYearLimit == null || fifthYearLimit == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('يرجى إدخال أرقام صحيحة')));
                          return;
                        }
                        if (fourthYearLimit <= 0 || fifthYearLimit <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('يجب أن يكون العدد أكبر من الصفر')));
                          return;
                        }

                        setState(() => loading = true);

                        try {
                          final response = await http.put(
                            Uri.parse('${ApiConfig.baseUrl}/API/bookingSettings'),
                            headers: {'Content-Type': 'application/json'},
                            body: json.encode({
                              'fourthYearLimit': fourthYearLimit,
                              'fifthYearLimit':  fifthYearLimit,
                            }),
                          );
                          if (response.statusCode == 200) {
                            Navigator.of(context).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تم حفظ إعدادات حدود الحجوزات بنجاح.')));
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('فشل في حفظ الإعدادات.')));
                          }
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('حدث خطأ أثناء حفظ الإعدادات.')));
                        } finally {
                          setState(() => loading = false);
                        }
                      },
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2A7A94), foregroundColor: Colors.white),
                child: loading
                    ? const SizedBox(
                        width: 20, height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white)))
                    : const Text('حفظ', style: TextStyle(fontSize: 16)),
              ),
            ],
          );
        },
      );
    },
  );
}

// ─── Page ─────────────────────────────────────────────────────────────────────

class BookingSettingsPage extends StatefulWidget {
  const BookingSettingsPage({super.key});

  @override
  State<BookingSettingsPage> createState() => _BookingSettingsPageState();
}

class _BookingSettingsPageState extends State<BookingSettingsPage> {
  String translate(BuildContext context, String key) => key;

  String  _searchText = '';
  String? userType;
  String? userName;
  String? userImageUrl;

  final TextEditingController _searchController = TextEditingController();

  // ─── Data ────────────────────────────────────────────────────────────────────
  List<Map<String, dynamic>> bookings = [];



  bool _loading      = true;
  bool _accessDenied = false;

  DateTime selectedDate = DateTime.now();

  // ─── Statistics (from /statistics endpoint) ──────────────────────────────────
  int  _year4Count        = 0;
  int  _year5Count        = 0;

  // ─── Today exams count ───────────────────────────────────────────────────────
  int  _todayExamsCount    = 0;
  bool _isLoadingTodayExams = false;

  // ─────────────────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _checkUserAccess();
  }

  // ─── Auth helpers ─────────────────────────────────────────────────────────────

  Future<Map<String, String>> _getAuthHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<void> _checkUserAccess() async {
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

    final languageProvider = Provider.of<LanguageProvider>(context, listen: false);
    final userId           = languageProvider.currentUserId;
    final prefs            = await SharedPreferences.getInstance();
    final storedUserId     = prefs.getString('USER_ID');
    final storedRole       = prefs.getString('ROLE');
    final storedUserName   = prefs.getString('FULL_NAME');
    final storedUserImage  = prefs.getString('IMAGE');

    final effectiveUserId = storedUserId ?? userId;
    final effectiveRole   = storedRole;

    if (effectiveUserId == null || effectiveRole == null) {
      setState(() { _accessDenied = true; _loading = false; });
      return;
    }

    if (effectiveRole != 'admin' && effectiveRole != 'secretary') {
      setState(() { _accessDenied = true; _loading = false; });
      return;
    }

    setState(() {
      userType     = effectiveRole;
      userName     = storedUserName ?? 'المستخدم';
      userImageUrl = storedUserImage;
      _loading     = false;
    });

    _fetchAll();
  }

  // ─── Sidebar ─────────────────────────────────────────────────────────────────

  Widget? _buildSidebar(BuildContext context) {
    if (userType == 'secretary') {
      return secretary.SecretarySidebar(
        primaryColor: const Color(0xFF2A7A94),
        accentColor:  const Color(0xFF00B4D8),
        parentContext: context,
        translate:    translate,
        userName:     userName,
        userImageUrl: userImageUrl,
        userRole:     'secretary',
      );
    } else if (userType == 'admin') {
      return admin.AdminSidebar(
        primaryColor: const Color(0xFF2A7A94),
        accentColor:  const Color(0xFF00B4D8),
        parentContext: context,
        translate:    translate,
        userName:     userName,
        userImageUrl: userImageUrl,
        userRole:     'admin',
      );
    }
    return null;
  }

  // ─── Data loading ─────────────────────────────────────────────────────────────

  Future<void> _fetchAll() => _loadAllData();

  Future<void> _refreshBookingData() => _loadAllData();

  Future<void> _loadAllData() async {
    if (_accessDenied) return;
    setState(() => _loading = true);

    try {
      await Future.wait([
        _fetchBookings(),
        _loadTodayExamsCount(),
        _loadStatistics(),
      ]);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ─── Fetch appointments ───────────────────────────────────────────────────────
  /// ✅ FIX: التاريخ يُؤخذ مباشرة بـ split('T') بدون تحويل UTC→Local
  /// اللي كان يسبب اختلاف اليوم وظهور الجدول فاضي
  Future<void> _fetchBookings() async {
    final List<Map<String, dynamic>> loaded = [];
    try {
      final headers  = await _getAuthHeaders();
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/API/appointments'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        List<dynamic> appointmentsList = [];
        if (data is List) {
          appointmentsList = data;
        } else if (data is Map && data['data'] is List) {
          appointmentsList = data['data'];
        }

        for (final booking in appointmentsList) {
          final bookingMap      = Map<String, dynamic>.from(booking);
          final appointmentDate = booking['APPOINTMENT_DATE']?.toString() ?? '';

          if (appointmentDate.isNotEmpty) {
            try {
              final localDate = DateTime.parse(appointmentDate).toLocal();
              final dateOnly  = "${localDate.year.toString().padLeft(4, '0')}-"
                                "${localDate.month.toString().padLeft(2, '0')}-"
                                "${localDate.day.toString().padLeft(2, '0')}";
              bookingMap['DISPLAY_DATE'] = dateOnly;
              bookingMap['DATE_ONLY']    = dateOnly;
            } catch (_) {
              bookingMap['DISPLAY_DATE'] = appointmentDate.split('T').first;
              bookingMap['DATE_ONLY']    = appointmentDate.split('T').first;
            }
          }

          // ✅ نقرأ IS_EXAMINED مباشرة من الـ API بدل N requests منفصلة
          bookingMap['IS_EXAMINED'] = (booking['IS_EXAMINED'] == 1);

          loaded.add(bookingMap);
        }
      }
    } catch (e) {
      // keep loaded empty on error
    }

    if (mounted) setState(() => bookings = loaded);
  }

  Future<void> _loadStatistics() async {
    try {
      final headers  = await _getAuthHeaders();
      final dateStr  = _formatDate(selectedDate);
      final search   = _searchText.isNotEmpty ? '&search=${Uri.encodeComponent(_searchText)}' : '';
      final url      = Uri.parse('${ApiConfig.baseUrl}/API/statistics?date=$dateStr$search');

      final response = await http.get(url, headers: headers)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _year4Count = data['year4'] ?? 0;
            _year5Count = data['year5'] ?? 0;
          });
        }
      }
    } catch (e) {
      // ignore
    }
  }

  // ─── Today exams count ────────────────────────────────────────────────────────
  /// ✅ FIX: نرسل التاريخ من الـ app بدل الاعتماد على server
  /// المشكلة: server بيستخدم UTC والـ app بـ local timezone
  Future<void> _loadTodayExamsCount() async {
    setState(() => _isLoadingTodayExams = true);
    try {
      final headers  = await _getAuthHeaders();
      final dateStr  = _formatDate(DateTime.now()); // ✅ نجيب التاريخ الحالي بـ local timezone
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/API/examinations/count/today?date=$dateStr'),
        headers: headers,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data  = json.decode(response.body);
        final count = data['examCount'] ?? data['totalExams'] ?? data['count'] ?? 0;
        if (mounted) setState(() { _todayExamsCount = count; _isLoadingTodayExams = false; });
      } else {
        if (mounted) setState(() => _isLoadingTodayExams = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingTodayExams = false);
    }
  }

  // ─── Delete appointment ───────────────────────────────────────────────────────

  Future<void> _deleteAppointment(String appointmentId, String patientName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف الحجز', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('هل أنت متأكد من حذف حجز المريض: $patientName؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final headers  = await _getAuthHeaders();
      final response = await http.delete(
        Uri.parse('${ApiConfig.baseUrl}/API/appointments/$appointmentId'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ تم حذف الحجز بنجاح'), backgroundColor: Colors.green));
        _refreshBookingData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('❌ فشل حذف الحجز: ${response.statusCode}'), backgroundColor: Colors.red));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ خطأ: $e'), backgroundColor: Colors.red));
    }
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────────

  String _formatDate(DateTime d) =>
      "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  String _firstNonEmptyValue(Map<String, dynamic>? source, List<String> keys) {
    if (source == null) return '';
    for (final key in keys) {
      final value = source[key];
      if (value != null) {
        final text = value.toString().trim();
        if (text.isNotEmpty) return text;
      }
    }
    return '';
  }



  // ─── Filtered bookings ────────────────────────────────────────────────────────

  List<Map<String, dynamic>> get _filteredBookings {
    return bookings.where((b) {
      final searchQuery = _searchText.trim();

      if (searchQuery.isNotEmpty) {
        final names = [
          b['PATIENT_NAME'], b['FULL_NAME'], b['FIRSTNAME'],
          b['FAMILYNAME'],   b['STUDENT_NAME'],
        ].map((v) => v?.toString() ?? '').join(' ');
        return names.contains(searchQuery);
      }

      // ✅ FIX: نقارن DISPLAY_DATE (اللي حسبناه بـ split) مع selectedDate
      final displayDate = b['DISPLAY_DATE']?.toString() ?? '';
      return displayDate == _formatDate(selectedDate);
    }).toList();
  }

  // ─── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_accessDenied) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF2A7A94),
          title: const Text('رفض الوصول', style: TextStyle(color: Colors.white)),
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.block, size: 80, color: Colors.red),
              SizedBox(height: 20),
              Text('غير مسموح لك بالوصول إلى هذه الصفحة',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red),
                  textAlign: TextAlign.center),
              SizedBox(height: 10),
              Text('يجب أن تكون أدمن أو سكرتير للوصول إلى إعدادات الحجوزات',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    const Color primaryColor     = Color(0xFF2A7A94);
    const Color accentColor      = Color(0xFF00B4D8);
    const Color backgroundColor  = Color(0xFFF6F8FA);

    final filtered = _filteredBookings;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: primaryColor,
        title: Text(
          'جدول الحجوزات - ${userType == 'admin' ? 'أدمن' : 'سكرتير'}',
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        iconTheme:               const IconThemeData(color: Colors.white),
        automaticallyImplyLeading: true,
        actions: [
          IconButton(
            icon:    const Icon(Icons.refresh),
            tooltip: 'تحديث الجدول',
            onPressed: _loading ? null : _refreshBookingData,
          ),
        ],
      ),
      drawer: _buildSidebar(context),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // ─── Statistics bar ─────────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(12),
                  color: const Color(0xFFF0F5F9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(children: [
                        Icon(Icons.assessment, color: Color(0xFF2A7A94), size: 20),
                        SizedBox(width: 8),
                        Text('الإحصائيات',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF2A7A94))),
                      ]),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildStatCard('🔬 الفحوصات اليوم',
                                _isLoadingTodayExams ? '...' : _todayExamsCount.toString(),
                                Colors.purple),
                            const SizedBox(width: 12),
                            _buildStatCard('عدد المرضى', filtered.length.toString(), Colors.blue),
                            const SizedBox(width: 12),
                            _buildStatCard('السنة 4️⃣', _year4Count.toString(), const Color(0xFF6C5CE7)),
                            const SizedBox(width: 12),
                            _buildStatCard('السنة 5️⃣', _year5Count.toString(), const Color(0xFFA29BFE)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // ─── Search & date bar ──────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      const Text('اليوم:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: accentColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context:     context,
                            initialDate: selectedDate,
                            firstDate:   DateTime(2020),
                            lastDate:    DateTime(2100),
                          );
                          if (picked != null) {
                            setState(() => selectedDate = picked);
                            _loadAllData();
                          }
                        },
                        child: Text(_formatDate(selectedDate),
                            style: const TextStyle(fontSize: 14)),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: const InputDecoration(
                            labelText:      'بحث باسم المريض...',
                            prefixIcon:     Icon(Icons.search),
                            border:         OutlineInputBorder(),
                            fillColor:      Colors.white,
                            filled:         true,
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          onChanged: (val) {
                            setState(() => _searchText = val);
                            // ✅ تحديث الإحصائيات عند البحث
                            _loadStatistics();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (userType == 'admin')
                        Tooltip(
                          message: 'حدود الحجوزات',
                          child: IconButton(
                            icon:      const Icon(Icons.light, color: Color(0xFF2A7A94)),
                            onPressed: () => showBookingLimitsDialog(context),
                          ),
                        ),
                    ],
                  ),
                ),

                // ─── Table / Empty state ────────────────────────────────────────
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _searchText.trim().isNotEmpty ? Icons.search_off : Icons.calendar_today,
                                size:  64,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _searchText.trim().isNotEmpty
                                    ? 'لم يتم العثور على نتائج لـ: "$_searchText"'
                                    : 'لا يوجد حجوزات في هذا اليوم',
                                style:     const TextStyle(fontSize: 18, color: Colors.grey),
                                textAlign: TextAlign.center,
                              ),
                              if (_searchText.trim().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      setState(() { _searchText = ''; _searchController.clear(); });
                                      _loadStatistics();
                                    },
                                    icon:  const Icon(Icons.clear),
                                    label: const Text('مسح البحث'),
                                    style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF2A7A94),
                                        foregroundColor: Colors.white),
                                  ),
                                ),
                            ],
                          ),
                        )
                      : _buildBookingsTable(context, filtered),
                ),
              ],
            ),
    );
  }

  // ─── Table ────────────────────────────────────────────────────────────────────

  Widget _buildBookingsTable(BuildContext context, List<Map<String, dynamic>> filteredBookings) {
    final bookingRows = <Map<String, dynamic>>[];

    for (var i = 0; i < filteredBookings.length; i++) {
      final booking = filteredBookings[i];

      final studentName = _firstNonEmptyValue(booking, [
        'STUDENT_NAME', 'student_name', 'STUDENT_FULL_NAME', 'FULL_NAME', 'full_name',
      ]);
      final year             = (booking['STUDY_YEAR'] as num?)?.toInt() ?? 0;
      final patientIdNumber  = _firstNonEmptyValue(booking, [
        'PATIENT_ID_NUMBER', 'patient_id_number', 'IDNUMBER',
      ]);
      final day              = booking['DISPLAY_DATE'] ?? booking['APPOINTMENT_DATE']?.toString().split('T').first ?? '';
      final patientName      = booking['PATIENT_NAME']?.toString() ?? '';
      final appointmentId    = booking['ID'] ?? booking['id'] ?? '';

      bookingRows.add({
        'serial':        (i + 1).toString(),
        'studentName':   studentName,
        'displayYear':   year,
        'patientName':   patientName,
        'patientIdNumber': patientIdNumber,
        'day':           day,
        'appointmentId': appointmentId,
        'isExamined':    booking['IS_EXAMINED'] == true,
      });
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 900;

        if (isMobile) {
          return ListView.builder(
            padding:     const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount:   bookingRows.length,
            physics:     const AlwaysScrollableScrollPhysics(),
            itemBuilder: (context, index) =>
                _buildMobileBookingCard(context, bookingRows[index]),
          );
        }

        return SingleChildScrollView(
          scrollDirection: Axis.vertical,
          physics:         const AlwaysScrollableScrollPhysics(),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics:         const ClampingScrollPhysics(),
            child: DataTable(
              border:           TableBorder.all(color: Colors.grey, width: 1),
              headingRowColor:  WidgetStateProperty.all(const Color(0xFF005DAA).withOpacity(0.9)),
              dataRowColor:     WidgetStateProperty.resolveWith<Color?>((states) {
                if (states.contains(WidgetState.selected)) {
                  return const Color(0xFF00B4D8).withOpacity(0.2);
                }
                return null;
              }),
              columns: const [
                DataColumn(label: Text('حذف',            style: TextStyle(color: Colors.white, fontSize: 14))),
                DataColumn(label: Text('الرقم التسلسلي', style: TextStyle(color: Colors.white, fontSize: 14))),
                DataColumn(label: Text('اسم الطالب',     style: TextStyle(color: Colors.white, fontSize: 14))),
                DataColumn(label: Text('سنة الطالب',     style: TextStyle(color: Colors.white, fontSize: 14))),
                DataColumn(label: Text('اسم المريض',     style: TextStyle(color: Colors.white, fontSize: 14))),
                DataColumn(label: Text('اليوم',          style: TextStyle(color: Colors.white, fontSize: 14))),
                DataColumn(label: Text('حالة الفحص',     style: TextStyle(color: Colors.white, fontSize: 14))),
              ],
              rows: bookingRows.map((row) {
                final isExamined = row['isExamined'] as bool? ?? false;

                return DataRow(cells: [
                  DataCell(Center(
                    child: IconButton(
                      icon:     const Icon(Icons.delete, color: Colors.red, size: 20),
                      tooltip:  'حذف الحجز',
                      onPressed: (row['appointmentId'].toString().isEmpty || userType != 'admin')
                          ? null
                          : () => _deleteAppointment(
                                row['appointmentId'].toString(), row['patientName'] as String),
                    ),
                  )),
                  DataCell(Text(row['serial']      as String, style: const TextStyle(fontSize: 12))),
                  DataCell(Text(row['studentName'] as String, style: const TextStyle(fontSize: 12))),
                  DataCell(Text(
                    (row['displayYear'] as int) > 0
                        ? (row['displayYear'] as int).toString()
                        : 'غير متوفر',
                    style: const TextStyle(fontSize: 12),
                  )),
                  DataCell(Text(row['patientName'] as String, style: const TextStyle(fontSize: 12))),
                  DataCell(Text(row['day']         as String, style: const TextStyle(fontSize: 12))),
                  DataCell(Center(child: _buildExamStatusBadge(isExamined))),
                ]);
              }).toList(),
            ),
          ),
        );
      },
    );
  }

  // ─── Mobile card ─────────────────────────────────────────────────────────────

  Widget _buildMobileBookingCard(BuildContext context, Map<String, dynamic> row) {
    final isExamined = row['isExamined'] as bool? ?? false;

    return Card(
      color:  Colors.white,
      margin: const EdgeInsets.symmetric(vertical: 6),
      child:  Padding(
        padding: const EdgeInsets.all(12),
        child:   Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${row['serial']} • ${row['studentName']}',
                    style:    const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(children: [
                  IconButton(
                    icon:       const Icon(Icons.delete, color: Colors.red, size: 20),
                    tooltip:    'حذف الحجز',
                    onPressed:  userType != 'admin' ? null : () {
                      final id = row['appointmentId']?.toString() ?? '';
                      if (id.isNotEmpty) {
                        _deleteAppointment(id, row['patientName'] as String);
                      }
                    },
                    padding:     EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  ),
                  Text(
                    (row['displayYear'] as int) > 0
                        ? 'السنة ${row['displayYear']}'
                        : 'السنة غير متوفرة',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ]),
              ],
            ),
            const SizedBox(height: 6),
            Text('المريض: ${row['patientName']}', style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.calendar_today, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  (row['day'] as String).isNotEmpty ? row['day'] as String : 'تاريخ غير متوفر',
                  style:    const TextStyle(fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ]),
            const SizedBox(height: 10),
            _buildExamStatusBadge(isExamined),
          ],
        ),
      ),
    );
  }

  // ─── Exam status badge (sync – no FutureBuilder) ──────────────────────────────
  /// ✅ FIX: مش FutureBuilder – بيتحقق مباشرة من الـ Set اللي حملناه مرة وحدة
  Widget _buildExamStatusBadge(bool isExamined) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color:        isExamined ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
        border:       Border.all(color: isExamined ? Colors.green : Colors.red, width: 1),
      ),
      child: Text(
        isExamined ? 'تم الفحص ✅' : 'لم يتم ❌',
        style: TextStyle(
          color:      isExamined ? Colors.green : Colors.red,
          fontWeight: FontWeight.bold,
          fontSize:   11,
        ),
      ),
    );
  }

  // ─── Stat card ────────────────────────────────────────────────────────────────

  Widget _buildStatCard(String title, String value, Color color) {
    return Container(
      constraints: const BoxConstraints(minWidth: 120),
      padding:     const EdgeInsets.all(12),
      decoration:  BoxDecoration(
        color:        color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border:       Border.all(color: color, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 4),
          Text(title,
              style:     TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}