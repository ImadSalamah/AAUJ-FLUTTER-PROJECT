// ignore_for_file: depend_on_referenced_packages, use_build_context_synchronously, empty_catches, duplicate_ignore

import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/language_provider.dart';
import '../radiology/radiology_sidebar.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'radiology_report_page.dart';
import '../utils/name_utils.dart';
import 'package:dcs/config/api_config.dart';

class XrayRequestListPage extends StatefulWidget {
  const XrayRequestListPage({super.key});

  @override
  State<XrayRequestListPage> createState() => _XrayRequestListPageState();
}

class _XrayRequestListPageState extends State<XrayRequestListPage> {
  List<Map<String, dynamic>> xrayWaitingPatients = [];
  List<Map<String, dynamic>> filteredPatients = [];
  bool _isLoading = true;
  String userName = '';
  String userImageUrl = '';
  bool _filtersExpanded = false;
  final int _serverLimit = 100; // نحدّ من السيرفر لتخفيف الحمل
  final Set<String> _processingStatusUpdates = {};

  final TextEditingController _searchController = TextEditingController();
  String _selectedXrayTypeFilter = 'all';
  String _selectedClinicFilter = 'all';

  // ترتيب الأسنان الدقيقة (أطفال)
  // السطر الأول: 5 (يسار) | 6 (يمين)
  // السطر الثاني: 8 (يسار) | 7 (يمين)
  final List<String> deciduousTeethLabels = [
    '55', '54', '53', '52', '51',
    '61', '62', '63', '64', '65',
    '85', '84', '83', '82', '81',
    '71', '72', '73', '74', '75',
  ];

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadXrayWaitingPatients();
  }

  bool _isAwaitingDeanStatus(String status) {
    final normalized = status.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    final containsDean = normalized.contains('dean');
    final containsWaitingHint = normalized.contains('awaiting') ||
        normalized.contains('waiting') ||
        normalized.contains('approval') ||
        normalized.contains('pending');
    return containsDean && containsWaitingHint;
  }

  bool _parseBool(dynamic value) {
    if (value is bool) return value;
    if (value == null) return false;
    final normalized = value.toString().trim().toLowerCase();
    return normalized == '1' ||
        normalized == 'true' ||
        normalized == 'yes' ||
        normalized == 'awaiting_dean_approval';
  }

  String _normalizedStatus(dynamic status) {
    if (status == null) return '';
    return status.toString().trim().toLowerCase();
  }

  bool _isReadyForStudentStatus(String status) {
    final normalized = _normalizedStatus(status);
    return normalized == 'ready_for_student';
  }

  bool _isCompletedStatus(String status) {
    final normalized = _normalizedStatus(status);
    return normalized == 'completed';
  }

  bool _shouldDisplayStatus(String status) {
    return !_isReadyForStudentStatus(status) && !_isCompletedStatus(status);
  }

  bool _shouldDisplayRequest(Map<String, dynamic> patient) {
    final status =
        _normalizedStatus(patient['status'] ?? patient['STATUS'] ?? '');
    return _shouldDisplayStatus(status);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
        userName = name.isNotEmpty ? name : 'فني الأشعة';
        userImageUrl = '';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        userName = 'فني الأشعة';
        userImageUrl = '';
      });
    }
  }

  Future<void> _loadXrayWaitingPatients() async {
    if (mounted) setState(() => _isLoading = true);

    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/API/xray_requests')
          .replace(queryParameters: {'limit': _serverLimit.toString()});
      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);

        final List<Map<String, dynamic>> patients = data.map((e) {
          final Map<String, dynamic> patient = Map<String, dynamic>.from(e);

          return {
            'request_id': patient['REQUEST_ID'],
            'requires_dean_approval': patient['REQUIRES_DEAN_APPROVAL'] ??
                patient['requiresDeanApproval'] ??
                patient['requires_dean_approval'],
            'patient_id': patient['PATIENT_ID'],
            'patient_name': patient['PATIENT_NAME'],
            'student_id': patient['STUDENT_ID'],
            'student_name': patient['STUDENT_NAME'],
            'student_full_name': patient['STUDENT_FULL_NAME'],
            'student_year': patient['STUDENT_YEAR'],
            'xray_type': patient['XRAY_TYPE'],
            'jaw': patient['JAW'],
            'occlusal_jaw': patient['OCCLUSAL_JAW'],
            'cbct_jaw': patient['CBCT_JAW'],
            'side': patient['SIDE'],
            'tooth': patient['TOOTH'],
            'group_teeth': patient['GROUP_TEETH'],
            'periapical_teeth': patient['PERIAPICAL_TEETH'],
            'bitewing_teeth': patient['BITEWING_TEETH'],
            'timestamp': patient['TIMESTAMP'],
            'status': patient['STATUS'],
            'doctor_name': patient['DOCTOR_NAME'],
            'clinic': patient['CLINIC'],
            'doctor_uid': patient['DOCTOR_UID'],
            'created_at': patient['CREATED_AT'],
            'image': patient['IMAGE'] ?? patient['image'],
            'image_url': patient['IMAGE_URL'] ?? patient['imageUrl'],
            'cloudinary_url':
                patient['CLOUDINARY_URL'] ?? patient['cloudinary_url'],
          };
        }).toList();

        final waitingOnly =
            patients.where((patient) => _shouldDisplayRequest(patient)).toList();

        if (mounted) {
          setState(() {
            xrayWaitingPatients = waitingOnly;
            filteredPatients = waitingOnly;
            _isLoading = false;
          });
        }
      } else {
        throw Exception('Failed to load patients');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          xrayWaitingPatients = [];
          filteredPatients = [];
          _isLoading = false;
        });
      }
    }
  }

  void _applyFilters() {
    List<Map<String, dynamic>> filtered = xrayWaitingPatients;

    if (_selectedXrayTypeFilter != 'all') {
      filtered = filtered
          .where((p) =>
              (p['xray_type'] ?? '').toString().toLowerCase() ==
              _selectedXrayTypeFilter)
          .toList();
    }
    if (_selectedClinicFilter != 'all') {
      filtered =
          filtered.where((p) => p['clinic'] == _selectedClinicFilter).toList();
    }
    if (_searchController.text.isNotEmpty) {
      final term = _searchController.text.toLowerCase();
      filtered = filtered
          .where((p) =>
              (p['patient_name'] ?? '').toLowerCase().contains(term) ||
              (p['patient_id'] ?? '').toLowerCase().contains(term) ||
              (p['student_name'] ?? '').toLowerCase().contains(term))
          .toList();
    }

    setState(() => filteredPatients = filtered);
  }

  void _resetFilters() {
    setState(() {
      _selectedXrayTypeFilter = 'all';
      _selectedClinicFilter = 'all';
      _searchController.clear();
      filteredPatients = xrayWaitingPatients;
    });
  }

  Future<void> _markRequestAsReadyForStudent(
      Map<String, dynamic> patient) async {
    final String xrayType =
        (patient['xray_type'] ?? '').toString().toLowerCase();
    final String status = (patient['status'] ?? '').toString().toLowerCase();
    final dynamic requiresFlag = patient['REQUIRES_DEAN_APPROVAL'] ??
        patient['requiresDeanApproval'] ??
        patient['requires_dean_approval'];
    final bool needsDean = xrayType == 'cbct' &&
        (_parseBool(requiresFlag) || _isAwaitingDeanStatus(status));
    if (needsDean) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('هذه الـ CBCT تحتاج موافقة العميد قبل إتمام التصوير')),
      );
      return;
    }

    final requestId = _extractRequestId(patient);
    if (requestId == null || requestId.isEmpty) return;

    if (_processingStatusUpdates.contains(requestId)) return;

    setState(() => _processingStatusUpdates.add(requestId));

    try {
      final payload = {
        'status': 'ready_for_student',
        'captured_at': DateTime.now().toIso8601String(),
        'captured_by': userName.isNotEmpty ? userName : null,
      }..removeWhere(
          (key, value) => value == null || value.toString().trim().isEmpty);

      final response = await http.put(
        Uri.parse('${ApiConfig.baseUrl}/API/xray_requests/$requestId/status'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        if (!mounted) return;
        final responseData = _tryParseJson(response.body);
        final updatedStatus =
            responseData?['status']?.toString().toLowerCase() ??
                payload['status']!.toString().toLowerCase();
        final updates = {
          'status': updatedStatus,
          'captured_at': responseData?['captured_at'] ?? payload['captured_at'],
          'captured_by': responseData?['captured_by'] ?? payload['captured_by'],
        };

        setState(() {
          if (_shouldDisplayStatus(updatedStatus)) {
            _updateLocalPatientStatus(requestId, updates);
          } else {
            _removeRequestFromLists(requestId);
          }
        });

        final lang = Provider.of<LanguageProvider>(context, listen: false)
            .currentLocale
            .languageCode;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            lang == 'ar'
                ? 'تم تسجيل التصوير، الطالب الآن يرفع الصورة'
                : 'Captured — student can now upload the image',
          ),
        ));
      } else {
        _showStatusUpdateError();
      }
    } catch (e) {
      debugPrint('❌ Failed to mark request ready: $e');
      _showStatusUpdateError();
    } finally {
      if (mounted) {
        setState(() => _processingStatusUpdates.remove(requestId));
      } else {
        _processingStatusUpdates.remove(requestId);
      }
    }
  }

  String? _extractRequestId(Map<String, dynamic> patient) {
    return patient['request_id']?.toString() ??
        patient['REQUEST_ID']?.toString();
  }

  bool _matchesRequestId(Map<String, dynamic> entry, String requestId) {
    return (entry['request_id'] ?? entry['REQUEST_ID'])?.toString() ==
        requestId;
  }

  void _removeRequestFromLists(String requestId) {
    xrayWaitingPatients
        .removeWhere((entry) => _matchesRequestId(entry, requestId));
    filteredPatients.removeWhere((entry) => _matchesRequestId(entry, requestId));
  }

  void _updateLocalPatientStatus(
      String requestId, Map<String, dynamic> updates) {
    void apply(List<Map<String, dynamic>> list) {
      final idx = list.indexWhere((entry) => _matchesRequestId(entry, requestId));
      if (idx != -1) {
        final updated = Map<String, dynamic>.from(list[idx]);
        updated.addAll(updates);
        list[idx] = updated;
      }
    }

    apply(xrayWaitingPatients);
    apply(filteredPatients);
  }

  Map<String, dynamic>? _tryParseJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  void _showStatusUpdateError() {
    if (!mounted) return;
    final lang = Provider.of<LanguageProvider>(context, listen: false)
        .currentLocale
        .languageCode;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        lang == 'ar'
            ? 'تعذر تحديث حالة الطلب، أعد المحاولة'
            : 'Could not update the request status, please try again.',
      ),
    ));
  }

  // دالة نسخ اسم المريض
  void _copyPatientName(String patientName) {
    Clipboard.setData(ClipboardData(text: patientName));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('تم نسخ اسم المريض: $patientName'),
      duration: const Duration(seconds: 2),
    ));
  }

  Widget _buildFilterPanel() {
    final lang =
        Provider.of<LanguageProvider>(context).currentLocale.languageCode;

    return Card(
      margin: const EdgeInsets.all(8),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.filter_list,
                    color: Color(0xFF2A7A94), size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    lang == 'ar' ? 'بحث وتصفية' : 'Search & Filter',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      setState(() => _filtersExpanded = !_filtersExpanded),
                  icon: Icon(_filtersExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down),
                  label: Text(_filtersExpanded
                      ? (lang == 'ar' ? 'إخفاء' : 'Hide')
                      : (lang == 'ar' ? 'إظهار' : 'More')),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: lang == 'ar'
                    ? 'ابحث باسم أو رقم...'
                    : 'Search name or ID...',
                prefixIcon: const Icon(Icons.search, size: 20),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              ),
              onChanged: (value) => _applyFilters(),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                _buildChipSummary(
                  label: lang == 'ar' ? 'نوع' : 'Type',
                  value: _filterLabel(_selectedXrayTypeFilter, lang, {
                    'all': lang == 'ar' ? 'الكل' : 'All',
                    'periapical': 'Periapical',
                    'bitewing': 'Bitewing',
                    'occlusal': 'Occlusal',
                    'panoramic': 'Panoramic',
                    'tmj': 'T.M.J',
                    'cbct': 'CBCT',
                    'cephalometry': 'Cephalometry',
                  }),
                ),
                const SizedBox(width: 4),
                _buildChipSummary(
                  label: lang == 'ar' ? 'عيادة' : 'Clinic',
                  value: _filterLabel(_selectedClinicFilter, lang, {
                    'all': 'All',
                    'Surgery': 'Surgery',
                    'Pedo': 'Pedo',
                    'Cons': 'Cons',
                    'Ortho': 'Ortho',
                    'Prosth': 'Prosth',
                    'Perio': 'Perio',
                    'Endo': 'Endo',
                    'Other': 'Other',
                  }),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _resetFilters,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: Text(lang == 'ar' ? 'إعادة' : 'Reset'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    textStyle: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 200),
              crossFadeState: _filtersExpanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: const SizedBox.shrink(),
              secondChild: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildFilterDropdown(
                      value: _selectedXrayTypeFilter,
                      items: {
                        'all': lang == 'ar' ? 'جميع الأنواع' : 'All Types',
                        'periapical': 'Periapical',
                        'bitewing': 'Bitewing',
                        'occlusal': 'Occlusal',
                        'panoramic': 'Panoramic',
                        'tmj': 'T.M.J',
                        'cbct': 'CBCT',
                        'cephalometry': 'Cephalometry',
                      },
                      onChanged: (v) => setState(() {
                        _selectedXrayTypeFilter = v!;
                        _applyFilters();
                      }),
                      label: lang == 'ar' ? 'نوع الأشعة' : 'X-ray Type',
                    ),
                    _buildFilterDropdown(
                      value: _selectedClinicFilter,
                      items: {
                        'all': 'All Clinics',
                        'Surgery': 'Surgery',
                        'Pedo': 'Pedo',
                        'Cons': 'Cons',
                        'Ortho': 'Ortho',
                        'Prosth': 'Prosth',
                        'Perio': 'Perio',
                        'Endo': 'Endo',
                        'Other': 'Other',
                      },
                      onChanged: (v) => setState(() {
                        _selectedClinicFilter = v!;
                        _applyFilters();
                      }),
                      label: lang == 'ar' ? 'العيادة' : 'Clinic',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(children: [
                const Icon(Icons.info_outline, size: 14, color: Colors.blue),
                const SizedBox(width: 6),
                Text(
                    '${lang == 'ar' ? 'عرض' : 'Showing'} ${min(filteredPatients.length, 10)}/${filteredPatients.length}',
                    style: const TextStyle(fontSize: 11, color: Colors.blue)),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterDropdown({
    required String value,
    required Map<String, String> items,
    required Function(String?) onChanged,
    required String label,
  }) {
    return SizedBox(
      width: 170,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 4),
          Container(
            height: 40,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(4),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: value,
                isExpanded: true,
                items: items.entries
                    .map((e) => DropdownMenuItem(
                          value: e.key,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(e.value,
                                style: const TextStyle(fontSize: 14)),
                          ),
                        ))
                    .toList(),
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChipSummary({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(width: 6),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  String _filterLabel(String value, String lang, Map<String, String> labels) {
    return labels[value] ?? 'All';
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final lang =
        Provider.of<LanguageProvider>(context).currentLocale.languageCode;

    return Scaffold(
      drawer: RadiologySidebar(
        primaryColor: const Color(0xFF2A7A94),
        accentColor: const Color(0xFF4AB8D8),
        userName: userName,
        onClose: () => Navigator.pop(context),
        onHome: () =>
            Navigator.pushReplacementNamed(context, '/radiology-dashboard'),
        onWaitingList: () => Navigator.pop(context),
        onReports: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const RadiologyReportPage())),
        lang: lang,
        localizedStrings: {},
      ),
      appBar: AppBar(
        title: Text(
            lang == 'ar' ? 'طلبات انتظار الأشعة' : 'X-ray Waiting Requests'),
        backgroundColor: const Color(0xFF2A7A94),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadXrayWaitingPatients,
            tooltip: lang == 'ar' ? 'تحديث' : 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.bar_chart),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const RadiologyReportPage())),
            tooltip: lang == 'ar' ? 'التقارير' : 'Reports',
          ),
        ],
      ),
      body: Column(children: [
        _buildFilterPanel(),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : filteredPatients.isEmpty
                  ? Center(
                      child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.inbox_outlined,
                            size: 64, color: Colors.grey),
                        const SizedBox(height: 16),
                        Text(
                          xrayWaitingPatients.isEmpty
                              ? (lang == 'ar'
                                  ? 'لا يوجد طلبات حالياً'
                                  : 'No requests currently')
                              : (lang == 'ar'
                                  ? 'لا توجد نتائج مطابقة'
                                  : 'No matching results'),
                          style: const TextStyle(color: Colors.grey),
                        ),
                        if (xrayWaitingPatients.isNotEmpty &&
                            filteredPatients.isEmpty)
                          TextButton(
                              onPressed: _resetFilters,
                              child: Text(lang == 'ar'
                                  ? 'إعادة تعيين الفلتر'
                                  : 'Reset Filter')),
                      ],
                    ))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 8),
                      itemCount: min(filteredPatients.length, 10),
                      itemBuilder: (context, index) => _buildPatientCard(
                          filteredPatients[index], context, lang),
                    ),
        ),
      ]),
    );
  }

  Widget _buildPatientCard(
      Map<String, dynamic> patient, BuildContext context, String lang) {
    final String statusValue = _normalizedStatus(patient['status'] ?? '');
    final String xrayType =
        (patient['xray_type'] ?? '').toString().toLowerCase();
    final dynamic requiresFlag = patient['REQUIRES_DEAN_APPROVAL'] ??
        patient['requiresDeanApproval'] ??
        patient['requires_dean_approval'];
    final bool awaitingDeanApproval = xrayType == 'cbct' &&
        (_parseBool(requiresFlag) || _isAwaitingDeanStatus(statusValue));
    final bool isCompleted = _isCompletedStatus(statusValue);
    final bool isReadyForStudent = _isReadyForStudentStatus(statusValue);
    final String requestId = _extractRequestId(patient) ?? '';
    final bool isProcessing =
        requestId.isNotEmpty && _processingStatusUpdates.contains(requestId);
    final Color statusBgColor = isCompleted
        ? Colors.green.shade100
        : awaitingDeanApproval
            ? Colors.red.shade100
            : isReadyForStudent
                ? Colors.blue.shade50
                : Colors.orange.shade100;
    final Color statusTextColor = isCompleted
        ? Colors.green.shade800
        : awaitingDeanApproval
            ? Colors.red.shade800
            : isReadyForStudent
                ? Colors.blue.shade800
                : Colors.orange.shade800;
    final String statusLabel = isCompleted
        ? (lang == 'ar' ? '🟢 مكتمل' : '🟢 Completed')
        : awaitingDeanApproval
            ? (lang == 'ar'
                ? '🔴 بانتظار موافقة العميد'
                : '🔴 Awaiting dean approval')
            : isReadyForStudent
                ? (lang == 'ar'
                    ? '🟢 تم التصوير، الطالب يرفع الصورة'
                    : '🟢 Ready for student upload')
                : (lang == 'ar' ? '🟠 قيد الانتظار' : '🟠 Pending');

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Directionality(
        textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // التشارت في الأعلى (مركز)
              _buildCompactTeethChart(patient, context, lang),

              const SizedBox(height: 16),

              // معلومات المريض - عمودين
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: lang == 'ar'
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                      children: [
                        // اسم المريض مع أيقونة النسخ
                        Row(
                          mainAxisAlignment: lang == 'ar'
                              ? MainAxisAlignment.end
                              : MainAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                patient['patient_name']?.toString() ??
                                    'غير معروف',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(Icons.content_copy, size: 20),
                              onPressed: () => _copyPatientName(
                                  patient['patient_name'] ?? ''),
                              tooltip: lang == 'ar' ? 'نسخ الاسم' : 'Copy Name',
                              padding: const EdgeInsets.all(4),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // معلومات المريض - اليمين
                        _buildInfoRow(
                            Icons.person_outline,
                            '${lang == 'ar' ? 'رقم' : 'ID'}: ${patient['patient_id'] ?? 'غير محدد'}',
                            lang),

                        // الطالب
                        if ((patient['student_name'] ?? '')
                            .toString()
                            .isNotEmpty)
                          _buildInfoRow(
                              Icons.school,
                              '${lang == 'ar' ? 'الطالب' : 'Student'}: ${patient['student_name']}',
                              lang),

                        // السنة الدراسية
                        if (patient['student_year'] != null)
                          _buildInfoRow(
                              Icons.class_,
                              '${lang == 'ar' ? 'سنة' : 'Year'}: ${patient['student_year']}',
                              lang),

                        // الطبيب
                        if ((patient['doctor_name'] ?? '')
                            .toString()
                            .isNotEmpty)
                          _buildInfoRow(
                              Icons.medical_services,
                              '${lang == 'ar' ? 'الطبيب' : 'Doctor'}: ${patient['doctor_name']}',
                              lang),
                      ],
                    ),
                  ),
                  // خط الفاصل الرأسي
                  Container(
                    width: 1.5,
                    height: 120,
                    color: Colors.grey.shade300,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  // العمود الثاني - اليسار
                  Expanded(
                    child: Column(
                      crossAxisAlignment: lang == 'ar'
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                      children: [
                        // العيادة
                        if ((patient['clinic'] ?? '').toString().isNotEmpty)
                          _buildInfoRow(
                              Icons.local_hospital,
                              '${lang == 'ar' ? 'عيادة' : 'Clinic'}: ${patient['clinic']}',
                              lang),

                        // نوع الأشعة
                        _buildInfoRow(
                            Icons.photo_camera,
                            '${lang == 'ar' ? 'أشعة' : 'X-ray'}: ${patient['xray_type'] ?? '?'}',
                            lang),

                        // وقت الطلب
                        if ((patient['created_at'] ?? patient['timestamp'] ?? '')
                            .toString()
                            .isNotEmpty)
                          _buildInfoRow(
                              Icons.schedule,
                              '${lang == 'ar' ? 'وقت' : 'Time'}: ${(patient['created_at'] ?? patient['timestamp']).toString().substring(5, 16)}',
                              lang),

                        const SizedBox(height: 8),
                        // حالة الطلب
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: statusBgColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                                color: statusTextColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 11),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // زر التصوير
              if (!isCompleted && !isReadyForStudent)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: awaitingDeanApproval || isProcessing
                        ? null
                        : () =>
                            _markRequestAsReadyForStudent(patient),
                    icon: const Icon(Icons.check, size: 14),
                    label: Text(isProcessing
                        ? (lang == 'ar'
                            ? 'جاري...'
                            : 'Updating...')
                        : (lang == 'ar'
                            ? 'تم التصوير'
                            : 'Mark captured')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: awaitingDeanApproval
                          ? Colors.red.shade200
                          : const Color(0xFF2A7A94),
                      foregroundColor: awaitingDeanApproval
                          ? Colors.red.shade800
                          : Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      textStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              if (isReadyForStudent)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: lang == 'ar'
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Text(
                      lang == 'ar'
                          ? '✓ تم التصوير، يستطيع الطالب الرفع الآن'
                          : '✓ Captured — student ready to upload',
                      style: TextStyle(
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.start,
                    ),
                  ),
                ),
              if (awaitingDeanApproval) ...[
                const SizedBox(height: 8),
                Text(
                  lang == 'ar'
                      ? '⚠ قيد انتظار موافقة العميد'
                      : '⚠ Awaiting dean approval',
                  style: TextStyle(
                      color: Colors.red.shade700,
                      fontWeight: FontWeight.w600,
                      fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text, String lang) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment:
            lang == 'ar' ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (lang != 'ar') Icon(icon, size: 16, color: Colors.grey.shade600),
          if (lang != 'ar') const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (lang == 'ar') const SizedBox(width: 8),
          if (lang == 'ar') Icon(icon, size: 16, color: Colors.grey.shade600),
        ],
      ),
    );
  }

  Widget _buildCompactTeethChart(
      Map<String, dynamic> patient, BuildContext context, String lang) {
    // استخراج الأسنان المطلوبة
    List<String> selectedTeeth = [];
    final xrayType = patient['xray_type']?.toString().toLowerCase() ?? '';

    debugPrint('🔍 تحليل طلب - نوع الأشعة: $xrayType');
    debugPrint('🔍 البيانات المتاحة: periapical_teeth=${patient['periapical_teeth']}, bitewing_teeth=${patient['bitewing_teeth']}, group_teeth=${patient['group_teeth']}');

    try {
      // معالجة periapical
      if (xrayType == 'periapical' && patient['periapical_teeth'] != null) {
        final teeth = patient['periapical_teeth'];
        debugPrint('✓ وجدنا periapical_teeth: $teeth');
        if (teeth is String) {
          try {
            final parsed = jsonDecode(teeth);
            if (parsed is List) {
              selectedTeeth = parsed.map((t) => t.toString()).toList();
              debugPrint('✓ تم تحويل JSON string إلى list: $selectedTeeth');
            }
          } catch (e) {
            // إذا كانت بصيغة string عادية
            if (teeth.isNotEmpty) {
              selectedTeeth = [teeth];
              debugPrint('✓ string عادي: $selectedTeeth');
            }
          }
        } else if (teeth is List) {
          selectedTeeth = teeth.map((t) => t.toString()).toList();
          debugPrint('✓ list مباشر: $selectedTeeth');
        }
      } 
      // معالجة bitewing
      else if (xrayType == 'bitewing' && patient['bitewing_teeth'] != null) {
        final teeth = patient['bitewing_teeth'];
        debugPrint('✓ وجدنا bitewing_teeth: $teeth');
        if (teeth is String) {
          try {
            final parsed = jsonDecode(teeth);
            if (parsed is List) {
              selectedTeeth = parsed.map((t) => t.toString()).toList();
              debugPrint('✓ تم تحويل JSON string إلى list: $selectedTeeth');
            }
          } catch (e) {
            if (teeth.isNotEmpty) {
              selectedTeeth = [teeth];
              debugPrint('✓ string عادي: $selectedTeeth');
            }
          }
        } else if (teeth is List) {
          selectedTeeth = teeth.map((t) => t.toString()).toList();
          debugPrint('✓ list مباشر: $selectedTeeth');
        }
      } 
      // معالجة group teeth
      else if (patient['group_teeth'] != null) {
        final group = patient['group_teeth'];
        debugPrint('✓ وجدنا group_teeth: $group');
        if (group is List) {
          for (final t in group) {
            if (t is Map && t['tooth'] != null) {
              selectedTeeth.add(t['tooth'].toString());
            } else if (t is String) {
              selectedTeeth.add(t);
            }
          }
          debugPrint('✓ تم استخراج من group_teeth: $selectedTeeth');
        }
      }
    } catch (e) {
      debugPrint('❌ خطأ في استخراج الأسنان: $e');
    }

    debugPrint('📊 النتيجة النهائية - عدد الأسنان: ${selectedTeeth.length}, الأسنان: $selectedTeeth');

    // التحقق من نوع الأسنان (أطفال أم دائمة)
    final hasDeciduous = selectedTeeth.any((tooth) => 
      tooth.startsWith('5') || tooth.startsWith('6') || 
      tooth.startsWith('7') || tooth.startsWith('8'));
    final hasPermanent = selectedTeeth.any((tooth) => 
      tooth.startsWith('1') || tooth.startsWith('2') || 
      tooth.startsWith('3') || tooth.startsWith('4'));

    debugPrint('🦷 نوع الأسنان - أطفال: $hasDeciduous، كبار: $hasPermanent');

    // إذا كان occlusal أو cbct، أظهر مربع الفك فقط
    if (xrayType == 'occlusal' || xrayType == 'cbct') {
      final jaw =
          patient['occlusal_jaw'] ?? patient['cbct_jaw'] ?? patient['jaw'];
      if (jaw != null && (jaw == 'upper' || jaw == 'lower')) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            children: [
              Icon(
                Icons.architecture,
                size: 50,
                color: jaw == 'upper'
                    ? Colors.blue.shade600
                    : Colors.brown.shade600,
              ),
              const SizedBox(height: 12),
              Text(
                jaw == 'upper'
                    ? (lang == 'ar' ? 'الفك العلوي' : 'Upper Jaw')
                    : (lang == 'ar' ? 'الفك السفلي' : 'Lower Jaw'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: jaw == 'upper'
                      ? Colors.blue.shade700
                      : Colors.brown.shade700,
                ),
              ),
              Text(
                '(${xrayType.toUpperCase()})',
                style: const TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ],
          ),
        );
      }
    }

    // إذا لم تكن هناك أسنان مختارة
    if (selectedTeeth.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.yellow.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.yellow.shade300),
        ),
        child: Column(
          children: [
            Icon(Icons.warning_amber, size: 40, color: Colors.yellow.shade700),
            const SizedBox(height: 8),
            Text(
              lang == 'ar' ? 'لا توجد أسنان محددة' : 'No teeth selected',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.yellow.shade900),
            ),
            const SizedBox(height: 4),
            Text(
              lang == 'ar' 
                ? 'لم يتم تحديد أسنان في الطلب' 
                : 'No teeth were specified in the request',
              style: TextStyle(fontSize: 12, color: Colors.yellow.shade800),
            ),
          ],
        ),
      );
    }

    // التشارت المضغوط والمركز
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          // العنوان
          Text(
            '${lang == 'ar' ? 'خريطة الأسنان' : 'Teeth Chart'} - ${xrayType.toUpperCase()}',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2A7A94),
            ),
          ),
          const SizedBox(height: 16),

          // إذا كانت أسنان الأطفال فقط
          if (hasDeciduous && !hasPermanent) ...[
            // الفك العلوي (Quadrant 5 و 6)
            _buildCompactJawRow([
              '55', '54', '53', '52', '51',
              '61', '62', '63', '64', '65'
            ], selectedTeeth, true, 
                lang == 'ar' ? 'الفك العلوي (أطفال)' : 'Upper Jaw (Children)',
                isReversed: false),

            const SizedBox(height: 12),
            // خط الفاصل
            Container(height: 2, color: Colors.grey.shade400),
            const SizedBox(height: 12),

            // الفك السفلي (Quadrant 8 و 7)
            _buildCompactJawRow([
              '85', '84', '83', '82', '81',
              '71', '72', '73', '74', '75'
            ], selectedTeeth, false, 
                lang == 'ar' ? 'الفك السفلي (أطفال)' : 'Lower Jaw (Children)',
                isReversed: false),
          ] else if (hasDeciduous && hasPermanent) ...[
            // الطفل اختار من الشارتين - اظهر النوعين
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Text(
                lang == 'ar' 
                  ? '🧒 طفل - أسنان من النوعين (دائمة + لبنية)' 
                  : '🧒 Child - Teeth from both types (Permanent + Deciduous)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue.shade700,
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // أسنان دائمة
            Text(
              lang == 'ar' ? 'الأسنان الدائمة:' : 'Permanent Teeth:',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
            ),
            const SizedBox(height: 8),
            
            // الفك العلوي (أسنان دائمة)
            _buildCompactJawRow([
              '18', '17', '16', '15', '14', '13', '12', '11',
              '21', '22', '23', '24', '25', '26', '27', '28'
            ], selectedTeeth, true, lang == 'ar' ? 'الفك العلوي' : 'Upper Jaw',
                isReversed: false),

            const SizedBox(height: 12),
            // خط الفاصل
            Container(height: 2, color: Colors.grey.shade400),
            const SizedBox(height: 12),

            // الفك السفلي (أسنان دائمة)
            _buildCompactJawRow([
              '48', '47', '46', '45', '44', '43', '42', '41',
              '31', '32', '33', '34', '35', '36', '37', '38'
            ], selectedTeeth, false, lang == 'ar' ? 'الفك السفلي' : 'Lower Jaw',
                isReversed: false),
            
            const SizedBox(height: 16),
            
            // أسنان الأطفال
            Text(
              lang == 'ar' ? 'أسنان الأطفال:' : 'Deciduous Teeth:',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
            ),
            const SizedBox(height: 8),
            
            // الفك العلوي (أسنان أطفال)
            _buildCompactJawRow([
              '55', '54', '53', '52', '51',
              '61', '62', '63', '64', '65'
            ], selectedTeeth, true, 
                lang == 'ar' ? 'الفك العلوي' : 'Upper Jaw',
                isReversed: false),

            const SizedBox(height: 12),
            // خط الفاصل
            Container(height: 2, color: Colors.grey.shade400),
            const SizedBox(height: 12),

            // الفك السفلي (أسنان أطفال)
            _buildCompactJawRow([
              '85', '84', '83', '82', '81',
              '71', '72', '73', '74', '75'
            ], selectedTeeth, false, 
                lang == 'ar' ? 'الفك السفلي' : 'Lower Jaw',
                isReversed: false),
          ] else ...[
            // أسنان دائمة فقط (بالغ)
            // الفك العلوي (أسنان دائمة)
            _buildCompactJawRow([
              '18', '17', '16', '15', '14', '13', '12', '11',
              '21', '22', '23', '24', '25', '26', '27', '28'
            ], selectedTeeth, true, lang == 'ar' ? 'الفك العلوي' : 'Upper Jaw',
                isReversed: false),

            const SizedBox(height: 12),
            // خط الفاصل
            Container(height: 2, color: Colors.grey.shade400),
            const SizedBox(height: 12),

            // الفك السفلي (أسنان دائمة)
            _buildCompactJawRow([
              '48', '47', '46', '45', '44', '43', '42', '41',
              '31', '32', '33', '34', '35', '36', '37', '38'
            ], selectedTeeth, false, lang == 'ar' ? 'الفك السفلي' : 'Lower Jaw',
                isReversed: false),
          ],

          // إحصائيات
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.assignment, size: 20, color: Colors.blue.shade700),
                const SizedBox(width: 8),
                Text(
                  '${lang == 'ar' ? 'الأسنان المطلوبة:' : 'Teeth Required:'} ${selectedTeeth.length}',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue.shade700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactJawRow(List<String> teeth, List<String> selectedTeeth,
      bool isUpperJaw, String jawLabel,
      {bool isReversed = false}) {
    // إذا كان مطلوب عكس الترتيب، نعكس القائمة
    final displayTeeth = isReversed ? teeth.reversed.toList() : teeth;

    return Column(
      children: [
        Text(
          jawLabel,
          style: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: displayTeeth.map((tooth) {
              final isSelected = selectedTeeth.contains(tooth);
              
              // تحديد اللون بناءً على نوع السن (أطفال = أخضر، دائم = أزرق)
              final isDeciduous = tooth.startsWith('5') || 
                                  tooth.startsWith('6') || 
                                  tooth.startsWith('7') || 
                                  tooth.startsWith('8');
              
              final selectedColor = isDeciduous 
                  ? Colors.green.shade600 
                  : Colors.blue.shade600;
              final selectedShadeColor = isDeciduous 
                  ? Colors.green.shade400 
                  : Colors.blue.shade400;
              final selectedBorderColor = isDeciduous 
                  ? Colors.green.shade700 
                  : Colors.blue.shade700;

              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  children: [
                    // رقم السن (أكبر)
                    Container(
                      width: 28,
                      height: 22,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? selectedColor
                            : Colors.transparent,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(6),
                          topRight: Radius.circular(6),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          tooth,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? Colors.white
                                : Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ),
                    // شكل السن (أكبر)
                    Container(
                      width: 24,
                      height: 26,
                      decoration: BoxDecoration(
                        color: isSelected ? selectedShadeColor : Colors.white,
                        border: Border.all(
                          color: isSelected
                              ? selectedBorderColor
                              : Colors.grey.shade400,
                          width: isSelected ? 2 : 1.5,
                        ),
                        borderRadius: isUpperJaw
                            ? const BorderRadius.only(
                                bottomLeft: Radius.circular(8),
                                bottomRight: Radius.circular(8),
                              )
                            : const BorderRadius.only(
                                topLeft: Radius.circular(8),
                                topRight: Radius.circular(8),
                              ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
