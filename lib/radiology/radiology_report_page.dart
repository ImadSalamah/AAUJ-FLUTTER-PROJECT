// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/name_utils.dart';

import '../providers/language_provider.dart';
import 'radiology_sidebar.dart';
import 'xray_request_list_page.dart';
import 'package:dcs/config/api_config.dart';

class RadiologyReportPage extends StatefulWidget {
  const RadiologyReportPage({super.key});

  @override
  State<RadiologyReportPage> createState() => _RadiologyReportPageState();
}

class _RadiologyReportPageState extends State<RadiologyReportPage> {
  DateTime selectedDate = DateTime.now();
  DateTime? customStartDate;
  DateTime? customEndDate;
  String reportType = 'day'; // 'day', 'week', 'month', 'custom'
  bool isLoading = false;
  Map<dynamic, dynamic>? reportData;
  Map<String, String>? _localizedErrorMessage;
  String userName = '';

  Locale get _currentLocale => Localizations.localeOf(context);
  bool get _isArabic => _currentLocale.languageCode == 'ar';
  String _localized(String arabic, String english) =>
      !_isArabic ? english : arabic;
  String? _localizedFromMap(Map<String, String>? map) {
    if (map == null || map.isEmpty) return null;
    return map[_currentLocale.languageCode] ??
        map['en'] ??
        map.values.first;
  }
  Map<String, String> _buildLocalized(String arabic, String english) =>
      {'ar': arabic, 'en': english};
  String _formatShortDate(DateTime date) =>
      DateFormat('yyyy-MM-dd').format(date);
  String _formatMonthYear(DateTime date) =>
      DateFormat('MMMM yyyy', _currentLocale.languageCode).format(date);

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _fetchReport();
  }

  Future<void> _loadUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userDataJson = prefs.getString('userData');
      if (userDataJson == null) return;

      final userData = jsonDecode(userDataJson);
      final name = extractFullName(Map<String, dynamic>.from(userData));

        if (!mounted) return;
        setState(() {
          userName = name;
        });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        userName = '';
      });
    }
  }

  // دالة لحساب الفترات الزمنية
  Map<String, String> _calculateDateRange() {
    final DateFormat formatter = DateFormat('yyyy-MM-dd');

    switch (reportType) {
      case 'day':
        // اليوم: من التاريخ المحدد إلى نفس التاريخ
        return {
          'startDate': formatter.format(selectedDate),
          'endDate': formatter.format(selectedDate)
        };

      case 'week':
        // الأسبوع: من التاريخ المحدد إلى +6 أيام
        final endDate = selectedDate.add(Duration(days: 6));
        return {
          'startDate': formatter.format(selectedDate),
          'endDate': formatter.format(endDate)
        };

      case 'month':
        // الشهر: من أول الشهر إلى آخر الشهر
        final startOfMonth = DateTime(selectedDate.year, selectedDate.month, 1);
        final endOfMonth = DateTime(selectedDate.year, selectedDate.month + 1, 0);
        return {
          'startDate': formatter.format(startOfMonth),
          'endDate': formatter.format(endOfMonth)
        };

      case 'custom':
        // فترة مخصصة
        if (customStartDate != null && customEndDate != null) {
          return {
            'startDate': formatter.format(customStartDate!),
            'endDate': formatter.format(customEndDate!)
          };
        } else {
          return {
            'startDate': formatter.format(DateTime.now()),
            'endDate': formatter.format(DateTime.now())
          };
        }

      default:
        return {
          'startDate': formatter.format(selectedDate),
          'endDate': formatter.format(selectedDate)
        };
    }
  }

  Future<void> _fetchReport() async {
    setState(() {
      isLoading = true;
      _localizedErrorMessage = null;
      reportData = null;
    });

    try {
      // حساب الفترة الزمنية
      final dateRange = _calculateDateRange();
      final startDate = dateRange['startDate']!;
      final endDate = dateRange['endDate']!;

      // حاول جلب التقرير من جدول XRAY_IMAGES الجديد مع إبقاء مسار قديم كخيار احتياطي
      final endpoints = [
        '${ApiConfig.baseUrl}/API/xray-images/report?startDate=$startDate&endDate=$endDate',
        '${ApiConfig.baseUrl}/API/xray_custom_report?startDate=$startDate&endDate=$endDate',
      ];

      String? lastErrorAr;
      String? lastErrorEn;
      for (final endpoint in endpoints) {
        final response =
            await http.get(Uri.parse(endpoint)).timeout(Duration(seconds: 10));

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final normalized = _normalizeReportResponse(data);

          setState(() {
            reportData = normalized;
            isLoading = false;
            _localizedErrorMessage = normalized.isEmpty
                ? _buildLocalized(
                    'لا يوجد بيانات للفترة المختارة',
                    'No data found for the selected range',
                  )
                : null;
          });
          return;
        } else {
          lastErrorAr = 'خطأ في السيرفر (${response.statusCode})';
          lastErrorEn = 'Server error (${response.statusCode})';
        }
      }

      setState(() {
        reportData = {};
        _localizedErrorMessage = _buildLocalized(
          lastErrorAr ?? 'تعذر جلب البيانات',
          lastErrorEn ?? 'Unable to fetch data',
        );
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        reportData = {};
        if (e is TimeoutException) {
          _localizedErrorMessage = _buildLocalized(
            'انتهت مهلة الاتصال بالسيرفر',
            'Server connection timed out',
          );
        } else {
          _localizedErrorMessage = _buildLocalized(
            'حدث خطأ أثناء جلب البيانات',
            'An error occurred while fetching data',
          );
        }
        isLoading = false;
      });
    }
  }

  Map<dynamic, dynamic> _normalizeReportResponse(dynamic data) {
    if (data is Map) {
      final map = Map<dynamic, dynamic>.from(data);
      if (map.containsKey('data') && map['data'] is Map) {
        return Map<dynamic, dynamic>.from(map['data'] as Map);
      }
      return map;
    }

    if (data is List) {
      final Map<String, Map<String, Map<String, int>>> grouped = {};
      for (final item in data) {
        if (item is Map) {
          final mapItem = Map<dynamic, dynamic>.from(item);
          final xrayType = (mapItem['xray_type'] ?? mapItem['XRAY_TYPE'] ?? 'غير محدد').toString();
          final clinic = _normalizeClinicName(
            mapItem['clinic'] ??
                mapItem['CLINIC'] ??
                mapItem['clinic_name'] ??
                mapItem['CLINIC_NAME'],
          );

          final countValue =
              mapItem['count'] ?? mapItem['COUNT'] ?? mapItem['total'] ?? mapItem['TOTAL'] ?? 1;
          final count = _parseCount(countValue);

          final clinicMap = grouped.putIfAbsent(xrayType, () => <String, Map<String, int>>{});
          final yearMap = clinicMap.putIfAbsent(clinic, () => {'year_4': 0, 'year_5': 0});

          // إذا كان الرد فيه year_4 / year_5 أو YEAR4_COUNT مباشرةً
          final hasYearColumns = mapItem.keys.any((k) =>
              k.toString().toLowerCase().contains('year_4') ||
              k.toString().toLowerCase().contains('year4') ||
              k.toString().toLowerCase().contains('year5'));
          if (hasYearColumns) {
            final y4 = _parseCount(
              mapItem['year_4'] ??
                  mapItem['YEAR_4'] ??
                  mapItem['year4'] ??
                  mapItem['YEAR4'] ??
                  mapItem['year4_count'] ??
                  mapItem['YEAR4_COUNT'],
            );
            final y5 = _parseCount(
              mapItem['year_5'] ??
                  mapItem['YEAR_5'] ??
                  mapItem['year5'] ??
                  mapItem['YEAR5'] ??
                  mapItem['year5_count'] ??
                  mapItem['YEAR5_COUNT'],
            );
            yearMap['year_4'] = (yearMap['year_4'] ?? 0) + y4;
            yearMap['year_5'] = (yearMap['year_5'] ?? 0) + y5;
            continue;
          }

          final studyYearRaw = mapItem['study_year'] ??
              mapItem['STUDY_YEAR'] ??
              mapItem['studyYear'] ??
              mapItem['STUDYYEAR'] ??
              mapItem['student_year'] ??
              mapItem['STUDENT_YEAR'] ??
              mapItem['year'] ??
              mapItem['YEAR'];
          final studyYear = _parseStudyYear(studyYearRaw);

          if (studyYear == 4) {
            yearMap['year_4'] = (yearMap['year_4'] ?? 0) + count;
          } else if (studyYear == 5) {
            yearMap['year_5'] = (yearMap['year_5'] ?? 0) + count;
          } else {
            yearMap['year_4'] = (yearMap['year_4'] ?? 0) + count;
          }
        }
      }
      return grouped;
    }

    return {};
  }

  int _parseCount(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value == null) return 0;
    return int.tryParse(value.toString()) ?? 0;
  }

  String _normalizeClinicName(dynamic value) {
    if (value == null) return 'غير محدد';
    final text = value.toString().trim();
    if (text.isEmpty) return 'غير محدد';
    final lower = text.toLowerCase();
    if (lower == 'null' ||
        lower == 'unknown clinic' ||
        lower == 'unknown clinic (null)' ||
        lower == 'unknown' ||
        lower == 'undefined') {
      return 'غير محدد';
    }
    return text;
  }

  int? _parseStudyYear(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    final text = value.toString().toLowerCase();

    // أرقام مباشرة (كاملة أو داخل النص)
    final digitMatch = RegExp(r'(4|5|\\d+)').firstMatch(text);
    if (digitMatch != null) {
      final numVal = int.tryParse(digitMatch.group(1)!);
      if (numVal != null) return numVal;
    }

    // كلمات عربية/إنجليزية
    if (text.contains('خامس') || text.contains('خامسة') || text.contains('fifth')) return 5;
    if (text.contains('رابع') || text.contains('رابعة') || text.contains('fourth')) return 4;

    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2023, 1, 1),
      lastDate: DateTime.now(),
      locale: _currentLocale,
    );
    if (picked != null) {
      setState(() {
        selectedDate = picked;
      });
      _fetchReport();
    }
  }

  Future<void> _pickCustomDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? (customStartDate ?? DateTime.now()) : (customEndDate ?? DateTime.now()),
      firstDate: DateTime(2023, 1, 1),
      lastDate: DateTime.now(),
      locale: _currentLocale,
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          customStartDate = picked;
          if (customEndDate != null && customEndDate!.isBefore(customStartDate!)) {
            customEndDate = customStartDate;
          }
        } else {
          customEndDate = picked;
          if (customStartDate != null && customEndDate!.isBefore(customStartDate!)) {
            customStartDate = customEndDate;
          }
        }
      });
      if (customStartDate != null && customEndDate != null) {
        setState(() {
          reportType = 'custom';
        });
        _fetchReport();
      }
    }
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_localized('اختر نوع التقرير', 'Choose report type'),
            textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // زر التقرير اليومي
            ListTile(
              leading: const Icon(Icons.today, color: Color(0xFF2A7A94)),
              title: Text(_localized('تقرير يومي', 'Daily report')),
              subtitle: Text(_getDateRangeText('day')),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () {
                setState(() {
                  reportType = 'day';
                });
                Navigator.pop(context);
                _fetchReport();
              },
            ),

            const Divider(),

            // زر التقرير الأسبوعي
            ListTile(
              leading:
                  const Icon(Icons.calendar_view_week, color: Color(0xFF2A7A94)),
              title: Text(_localized('تقرير أسبوعي', 'Weekly report')),
              subtitle: Text(_getDateRangeText('week')),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () {
                setState(() {
                  reportType = 'week';
                });
                Navigator.pop(context);
                _fetchReport();
              },
            ),

            const Divider(),

            // زر التقرير الشهري
            ListTile(
              leading:
                  const Icon(Icons.calendar_view_month, color: Color(0xFF2A7A94)),
              title: Text(_localized('تقرير شهري', 'Monthly report')),
              subtitle: Text(_getDateRangeText('month')),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () {
                setState(() {
                  reportType = 'month';
                });
                Navigator.pop(context);
                _fetchReport();
              },
            ),

            const Divider(),

            // زر الفترة المحددة
            ListTile(
              leading: const Icon(Icons.date_range, color: Color(0xFF2A7A94)),
              title: Text(_localized('فترة محددة', 'Custom range')),
              subtitle: Text(_getDateRangeText('custom')),
              trailing: const Icon(Icons.arrow_forward_ios),
              onTap: () {
                Navigator.pop(context);
                _showCustomDateRangePicker();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_localized('إلغاء', 'Cancel')),
          ),
        ],
      ),
    );
  }

  void _showCustomDateRangePicker() {
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            _localized('اختر الفترة المحددة', 'Select custom range'),
            textAlign: TextAlign.center,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // تاريخ البداية
              Card(
                child: ListTile(
                  leading: const Icon(Icons.start, color: Colors.green),
                  title: Text(_localized('تاريخ البداية', 'Start date')),
                  subtitle: Text(customStartDate != null 
                      ? DateFormat('yyyy-MM-dd').format(customStartDate!)
                      : _localized('اختر التاريخ', 'Select date')),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: customStartDate ?? DateTime.now(),
                      firstDate: DateTime(2023, 1, 1),
                      lastDate: DateTime.now(),
                      locale: _currentLocale,
                    );
                    if (picked != null) {
                      setDialogState(() {
                        customStartDate = picked;
                        if (customEndDate != null && customEndDate!.isBefore(customStartDate!)) {
                          customEndDate = customStartDate;
                        }
                      });
                    }
                  },
                ),
              ),
              
              const SizedBox(height: 10),
              
              // تاريخ النهاية
              Card(
                child: ListTile(
                  leading: const Icon(Icons.flag, color: Colors.red),
                  title: Text(_localized('تاريخ النهاية', 'End date')),
                  subtitle: Text(customEndDate != null 
                      ? DateFormat('yyyy-MM-dd').format(customEndDate!)
                      : _localized('اختر التاريخ', 'Select date')),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: customEndDate ?? (customStartDate ?? DateTime.now()),
                      firstDate: customStartDate ?? DateTime(2023, 1, 1),
                      lastDate: DateTime.now(),
                      locale: _currentLocale,
                    );
                    if (picked != null) {
                      setDialogState(() {
                        customEndDate = picked;
                      });
                    }
                  },
                ),
              ),
              
              const SizedBox(height: 15),
              
              // عرض الفترة المختارة
              if (customStartDate != null && customEndDate != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A7A94).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        DateFormat('yyyy-MM-dd').format(customStartDate!),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Icon(Icons.arrow_forward, size: 16),
                      ),
                      Text(
                        DateFormat('yyyy-MM-dd').format(customEndDate!),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_localized('إلغاء', 'Cancel')),
            ),
            ElevatedButton(
              onPressed: customStartDate != null && customEndDate != null
                  ? () {
                      setState(() {
                        reportType = 'custom';
                      });
                      Navigator.pop(context);
                      _fetchReport();
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2A7A94),
                foregroundColor: Colors.white,
              ),
              child: Text(_localized('تأكيد', 'Confirm')),
            ),
          ],
        ),
      ),
    );
  }

  String _getDateRangeText(String type) {
    final dateRange = _calculateDateRange();
    final startDate = dateRange['startDate']!;
    final endDate = dateRange['endDate']!;
    if (type == 'day') {
      return _localized('يوم $startDate', 'Day $startDate');
    } else if (type == 'week') {
      return _localized('من $startDate إلى $endDate', 'From $startDate to $endDate');
    } else if (type == 'month') {
      final monthName = _formatMonthYear(selectedDate);
      return _localized('شهر $monthName', 'Month $monthName');
    } else if (type == 'custom') {
      if (customStartDate != null && customEndDate != null) {
        final customStart = _formatShortDate(customStartDate!);
        final customEnd = _formatShortDate(customEndDate!);
        return _localized('من $customStart إلى $customEnd',
            'From $customStart to $customEnd');
      } else {
        return _localized('اختر الفترة', 'Select range');
      }
    }

    return '';
  }

  String _getReportTitle() {
    final dateRange = _calculateDateRange();
    final startDate = dateRange['startDate']!;
    final endDate = dateRange['endDate']!;
    
    switch (reportType) {
      case 'day':
        return _localized('تقرير يومي - $startDate', 'Daily report - $startDate');
      case 'week':
        return _localized('تقرير أسبوعي - من $startDate إلى $endDate',
            'Weekly report - from $startDate to $endDate');
      case 'month':
        final monthName = _formatMonthYear(selectedDate);
        return _localized('تقرير شهري - $monthName', 'Monthly report - $monthName');
      case 'custom':
        return _localized('تقرير فترة محددة - من $startDate إلى $endDate',
            'Custom range report - from $startDate to $endDate');
      default:
        return _localized('تقرير الأشعة', 'Radiology report');
    }
  }

  Widget _buildDateSelector() {
    if (reportType == 'custom') {
      return Row(
        children: [
          // زر تاريخ البداية
          ElevatedButton.icon(
            onPressed: () => _pickCustomDate(isStart: true),
            icon: const Icon(Icons.start),
          label: Text(customStartDate != null
              ? DateFormat('yyyy-MM-dd').format(customStartDate!)
              : _localized('بداية', 'Start')),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
          ),
          const SizedBox(width: 8),
          // زر تاريخ النهاية
          ElevatedButton.icon(
            onPressed: () => _pickCustomDate(isStart: false),
            icon: const Icon(Icons.flag),
          label: Text(customEndDate != null
              ? DateFormat('yyyy-MM-dd').format(customEndDate!)
              : _localized('نهاية', 'End')),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      );
    } else {
      return ElevatedButton.icon(
        onPressed: _pickDate,
        icon: const Icon(Icons.date_range),
        label: Text(DateFormat('yyyy-MM-dd').format(selectedDate)),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF4AB8D8),
          foregroundColor: Colors.white,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lang = Provider.of<LanguageProvider>(context).currentLocale.languageCode;
    const primaryColor = Color(0xFF2A7A94);
    const accentColor = Color(0xFF4AB8D8);
    final isDark = theme.brightness == Brightness.dark;
    final displayUserName = userName.isNotEmpty
        ? userName
        : _localized('فني الأشعة', 'Radiology Technician');
    
    return Scaffold(
      drawer: RadiologySidebar(
        primaryColor: primaryColor,
        accentColor: accentColor,
        userName: displayUserName,
        onHome: () {
          Navigator.pop(context);
          Navigator.pushReplacementNamed(context, '/radiology-dashboard');
        },
        onWaitingList: () {
          Navigator.pop(context);
          Navigator.push(context, MaterialPageRoute(builder: (_) => const XrayRequestListPage()));
        },
        onReports: () => Navigator.pop(context),
        onClose: () => Navigator.pop(context),
        collapsed: false,
        lang: lang,
        localizedStrings: const <String, Map<String, String>>{},
      ),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu, color: Colors.white),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Text(_localized('تقرير الأشعة', 'Radiology Report')),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      body: Container(
        color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF7F9FA),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // بطاقة الفلتر
              Card(
                color: Colors.white,
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // عنوان التقرير
                      Text(
                        _getReportTitle(),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2A7A94),
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      // أزرار التحكم
                      Row(
                        children: [
                          // زر اختيار التاريخ (يتغير حسب نوع التقرير)
                          _buildDateSelector(),
                          const SizedBox(width: 12),
                          
                          // زر الفلتر
                          ElevatedButton.icon(
                            onPressed: _showFilterDialog,
                            icon: const Icon(Icons.filter_list),
                            label: Text(_localized('تغيير نوع التقرير', 'Change report type')),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 18),
              
              // حالة التحميل
              if (isLoading)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(_localized('جاري تحميل البيانات...', 'Loading data...')),
                      ],
                    ),
                  ),
                ),
              
              // رسالة الخطأ
              if (!isLoading && _localizedErrorMessage != null)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline, color: Colors.red, size: 64),
                        const SizedBox(height: 16),
                        Text(
                          _localizedFromMap(_localizedErrorMessage) ?? '',
                          style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 18),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              
              // البيانات
              if (!isLoading && reportData != null && reportData!.isNotEmpty)
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return Card(
                        color: Colors.white,
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.vertical,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                                child: _buildReportTable(reportData!, primaryColor, accentColor),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReportTable(Map<dynamic, dynamic> data, Color primaryColor, Color accentColor) {
    return DataTable(
      headingRowColor: MaterialStateProperty.all(primaryColor.withOpacity(0.1)),
      headingTextStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF2A7A94)),
      dataRowColor: MaterialStateProperty.all(Colors.white),
      columns: [
        DataColumn(label: Text(_localized('نوع الأشعة', 'X-ray type'))),
        DataColumn(label: Text(_localized('العيادة', 'Clinic'))),
        DataColumn(label: Text(_localized('السنة 4', '4th Year'))),
        DataColumn(label: Text(_localized('السنة 5', '5th Year'))),
      ],
      rows: [
        for (final entry in data.entries)
          if (entry.value is Map)
            for (final clinicEntry in (entry.value as Map<dynamic, dynamic>).entries)
              DataRow(cells: [
                DataCell(Text(entry.key.toString(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
                DataCell(Text(clinicEntry.key.toString())),
                DataCell(Text(
                  (clinicEntry.value is Map ? clinicEntry.value['year_4'] : clinicEntry.value ?? 0).toString(),
                  style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold),
                )),
                DataCell(Text(
                  (clinicEntry.value is Map ? clinicEntry.value['year_5'] : 0).toString(),
                  style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
                )),
              ])
      ],
    );
  }
}
