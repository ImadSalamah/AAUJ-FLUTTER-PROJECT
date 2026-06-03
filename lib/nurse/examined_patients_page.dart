// ignore_for_file: deprecated_member_use, use_build_context_synchronously, avoid_types_as_parameter_names, duplicate_ignore, unused_field, unused_element, empty_catches

import '../Doctor/dental_form_table_readonly.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:intl/intl.dart';
import 'dart:async';
import 'dart:convert';
import '../utils/name_utils.dart';
import 'dart:ui' as ui;
import '../nurse/nurse_sidebar.dart';
import '../utils/logout_manager.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:dcs/config/api_config.dart';
import 'package:dcs/utils/dental_helpers.dart';
import 'package:dcs/widgets/smart_image_loader.dart';

// ─────────────────────────────────────────────
// TOOTH DISEASE MODEL
// ─────────────────────────────────────────────

class ToothDisease {
  final String number;
  final String? disease;
  ToothDisease({required this.number, this.disease});
}

// ─────────────────────────────────────────────
// DENTAL CHART WIDGET
// ─────────────────────────────────────────────

class DentalChartWidget extends StatelessWidget {
  final List<ToothDisease> upperTeeth;
  final List<ToothDisease> lowerTeeth;
  final double lineSpacing;
  final bool isChildChart;

  const DentalChartWidget({
    super.key,
    required this.upperTeeth,
    required this.lowerTeeth,
    this.lineSpacing = 8.0,
    this.isChildChart = false,
  });

  Widget buildToothBox(ToothDisease tooth, bool isUpper, bool isEdge,
      double boxSize, double fontSize) {
    final Color boxColor =
        tooth.disease != null && tooth.disease!.trim().isNotEmpty
            ? _NurseExaminedPatientsPageState.primaryColor
            : Colors.grey[200]!;
    return SizedBox(
      width: boxSize,
      height: boxSize,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: boxColor,
          border: Border.all(color: Colors.black12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          tooth.number,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: fontSize),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget buildDiseaseRow(List<ToothDisease> teeth, bool isUpper,
        double boxSize, double fontSize) {
      int dividerIndex = isChildChart ? 5 : 8;
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(teeth.length + 1, (i) {
          if (i == dividerIndex) {
            return Container(
              width: 8,
              height: boxSize,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              color: Colors.transparent,
            );
          } else if (i < dividerIndex) {
            final disease = teeth[i].disease;
            return Padding(
              padding: const EdgeInsets.all(2.0),
              child: Container(
                width: boxSize,
                height: boxSize + 32,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.0),
                  border: Border.all(color: Colors.black26),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Center(
                  child: (disease != null && disease.trim().isNotEmpty)
                      ? Text(
                          disease,
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: fontSize * 0.5,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        )
                      : null,
                ),
              ),
            );
          } else if (i > dividerIndex) {
            final idx = i - 1;
            final disease = teeth[idx].disease;
            return Padding(
              padding: const EdgeInsets.all(2.0),
              child: Container(
                width: boxSize,
                height: boxSize + 32,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.0),
                  border: Border.all(color: Colors.black26),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Center(
                  child: (disease != null && disease.trim().isNotEmpty)
                      ? Text(
                          disease,
                          style: TextStyle(
                              color: Colors.red,
                              fontSize: fontSize * 0.5,
                              fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        )
                      : null,
                ),
              ),
            );
          } else {
            return const SizedBox.shrink();
          }
        }),
      );
    }

    Widget buildRow(List<ToothDisease> teeth, bool isUpper, double boxSize,
        double fontSize) {
      int dividerIndex = isChildChart ? 5 : 8;
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(teeth.length + 1, (i) {
          if (i == dividerIndex) {
            return Container(
              width: lineSpacing,
              height: 32,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              color: Colors.black,
            );
          } else if (i < dividerIndex) {
            final isEdge = i == 0 || i == teeth.length - 1;
            return Padding(
              padding: const EdgeInsets.all(2.0),
              child:
                  buildToothBox(teeth[i], isUpper, isEdge, boxSize, fontSize),
            );
          } else if (i > dividerIndex && i <= teeth.length) {
            final idx = i - 1;
            final isEdge = idx == 0 || idx == teeth.length - 1;
            return Padding(
              padding: const EdgeInsets.all(2.0),
              child:
                  buildToothBox(teeth[idx], isUpper, isEdge, boxSize, fontSize),
            );
          } else {
            return const SizedBox.shrink();
          }
        }),
      );
    }

    final double screenWidth = MediaQuery.of(context).size.width;
    double boxSize = 80;
    double fontSize = 20;
    if (screenWidth < 350) {
      boxSize = 24;
      fontSize = 12;
    } else if (screenWidth < 420) {
      boxSize = 28;
      fontSize = 14;
    } else if (screenWidth < 500) {
      boxSize = 34;
      fontSize = 16;
    } else if (screenWidth < 700) {
      boxSize = 48;
      fontSize = 18;
    }

    return Directionality(
      textDirection: ui.TextDirection.ltr,
      child: GestureDetector(
        onHorizontalDragStart: (_) {},
        behavior: HitTestBehavior.opaque,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            children: [
              buildDiseaseRow(upperTeeth, true, boxSize, fontSize),
              buildRow(upperTeeth, true, boxSize, fontSize),
              Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                width: (boxSize * (isChildChart ? 5 : 8)) +
                    (4.0 * (isChildChart ? 5 : 8)) +
                    lineSpacing,
                height: 4,
                color: Colors.black26,
              ),
              buildRow(lowerTeeth, false, boxSize, fontSize),
              buildDiseaseRow(lowerTeeth, false, boxSize, fontSize),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// HELPERS
// ─────────────────────────────────────────────

Map<String, dynamic> safeConvertMap(dynamic data) {
  if (data == null) return {};
  if (data is Map<String, dynamic>) return data;
  if (data is Map) {
    try {
      final converted = Map<String, dynamic>.from(data);
      final normalized = <String, dynamic>{};
      converted.forEach((key, value) {
        normalized[key.toString().toLowerCase()] = value;
        normalized[key.toString()] = value;
      });
      return normalized;
    } catch (e) {
      return {};
    }
  }
  return {};
}

class _EnglishOnlyDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _EnglishOnlyDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'en';
  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      DefaultMaterialLocalizations.load(locale);
  @override
  bool shouldReload(_EnglishOnlyDelegate old) => false;
}

// ─────────────────────────────────────────────
// PAGE WIDGET
// ─────────────────────────────────────────────

class NurseExaminedPatientsPage extends StatefulWidget {
  final String? nurseName;
  final String? nurseImageUrl;
  final String? currentUserId;
  final List<String>? userAllowedFeatures;

  const NurseExaminedPatientsPage({
    super.key,
    this.nurseName,
    this.nurseImageUrl,
    this.currentUserId,
    this.userAllowedFeatures,
  });

  @override
  State<NurseExaminedPatientsPage> createState() =>
      _NurseExaminedPatientsPageState();
}

class _NurseExaminedPatientsPageState
    extends State<NurseExaminedPatientsPage> with WidgetsBindingObserver {
  // ── API URLs ──────────────────────────────
  final String _baseApiUrl = ApiConfig.baseUrl;
  final String _allExaminationsApi =
      '${ApiConfig.baseUrl}/API/all-examinations-full';
  final String _prescriptionsApi = '${ApiConfig.baseUrl}/API/prescriptions';
  final String _xrayImagesApi = '${ApiConfig.baseUrl}/API/xray-images/patient';
  final String _patientNotesApi = '${ApiConfig.baseUrl}/API/patient-notes';

  // ── Theme ─────────────────────────────────
  static const Color primaryColor = Color(0xFF2A7A94);
  static const Color cardColor = Colors.white;
  static const Color textPrimary = Color(0xFF333333);
  static const Color textSecondary = Color(0xFF666666);
  static const Color borderColor = Color(0xFFEEEEEE);

  // ── State ─────────────────────────────────
  List<Map<String, dynamic>> _filteredExaminations = [];
  bool _isLoading = true;
  bool _hasError = false;

  // ── Pagination ────────────────────────────
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalCount = 0;
  static const int _pageSize = 20;

  // ── Search mode state ─────────────────────
  // When non-null, we are in "search mode": all results fetched at once
  List<Map<String, dynamic>>? _allSearchResults;
  int _searchResultPage = 1;
  int _searchResultTotalPages = 1;

  Timer? _searchDebounceTimer;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  String? _nurseName;
  String? _nurseImageUrl;
  String? _currentUserId;

  // ── Translations ──────────────────────────
  final Map<String, String> _translations = {
    'examined_patients': 'Examined Patients',
    'name': 'Name',
    'phone': 'Phone',
    'age': 'Age',
    'no_patients': 'No examined patients',
    'error_loading': 'Error loading data',
    'retry': 'Retry',
    'examination_date': 'Examination Date',
    'examining_doctor': 'Examining Doctor',
    'examination_details': 'Examination Details',
    'gender': 'Gender',
    'patient_information': 'Patient Information',
    'examination_information': 'Examination Information',
    'dental_chart': 'Dental Chart',
    'search_hint': 'Search by name or ID number...',
    'years': 'years',
    'months': 'months',
    'days': 'days',
    'age_unknown': 'Age unknown',
    'unknown': 'Unknown',
    'copied_to_clipboard': 'Copied to clipboard',
    'no_number': 'No number',
    'prescriptions': 'Prescriptions',
    'clinical_procedures': 'Clinical Procedures',
    'no_prescriptions': 'No prescriptions available',
    'no_clinical_procedures': 'No clinical procedures available',
    'xray_images': 'X-ray Images',
    'no_xray_images': 'No X-ray images available',
    'assigned_students': 'Assigned Students',
    'no_assigned_students': 'No students assigned',
    'nurse_access': 'Nurse Access — Read Only',
  };

  String _tr(String key) => _translations[key] ?? key;

  // ─────────────────────────────────────────
  // LIFECYCLE
  // ─────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentUserId = widget.currentUserId;
    _nurseName = widget.nurseName ?? 'Nurse';
    _nurseImageUrl = widget.nurseImageUrl;
    _loadAllExaminationsDirect(page: 1);
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Future.delayed(const Duration(milliseconds: 300),
          () => _loadAllExaminationsDirect(page: _currentPage));
    }
  }

  void _onSearchChanged() {
    // No-op: search is now triggered manually via button or keyboard action
  }

  void _triggerSearch() {
    _searchDebounceTimer?.cancel();
    final query = _searchController.text.trim();
    // Dismiss keyboard safely without locking focus on iOS
    _searchFocusNode.unfocus();
    if (query.isEmpty) {
      setState(() {
        _allSearchResults = null;
        _searchResultPage = 1;
        _searchResultTotalPages = 1;
        _filteredExaminations = [];
      });
      _loadAllExaminationsDirect(page: 1);
      return;
    }
    setState(() {
      _allSearchResults = null;
      _filteredExaminations = [];
    });
    if (mounted) _loadAllSearchResults(query);
  }

  // ─────────────────────────────────────────
  // SEARCH — fetch ALL pages from API then filter + sort locally
  // ─────────────────────────────────────────

  Future<void> _loadAllSearchResults(String query) async {
    if (!mounted) return;
    // Guard: if user kept typing and query changed, drop this stale call
    if (_searchController.text.trim() != query) return;
    setState(() { _isLoading = true; _hasError = false; });
    try {
      // Send query to backend — it searches full name + per-field + ID
      // Use limit=500: search filters results so 9999 is wasteful
      final uri = Uri.parse(_allExaminationsApi).replace(queryParameters: {
        'limit': '500',
        'offset': '0',
        'search': query,
        't': DateTime.now().millisecondsSinceEpoch.toString(),
      });
      final response = await http.get(uri, headers: {
        'Content-Type': 'application/json',
        'Cache-Control': 'no-cache, no-store, must-revalidate, max-age=0',
        'Pragma': 'no-cache',
        'Expires': '0',
      }).timeout(const Duration(seconds: 30));

      // After await, check again in case user changed the query
      if (!mounted || _searchController.text.trim() != query) return;

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        final List<dynamic> rawData = body['data'] ?? (body is List ? body : []);
        final allExams = rawData
            .whereType<Map>()
            .map((e) => _processExam(Map<String, dynamic>.from(e)))
            .whereType<Map<String, dynamic>>()
            .toList();

        // Light local filter as safety net (handles edge cases the API may miss)
        final filtered = _filterExaminationsLocally(query, allExams);

        // Sort: full-name prefix match first, then partial
        final lowerQuery = query.toLowerCase().trim();
        filtered.sort((a, b) {
          final pa = safeConvertMap(a['patient'] ?? {});
          final pb = safeConvertMap(b['patient'] ?? {});
          final fullNameA = '${pa['firstName'] ?? ''} ${pa['fatherName'] ?? ''} ${pa['grandfatherName'] ?? ''} ${pa['familyName'] ?? ''}'.toLowerCase().trim();
          final fullNameB = '${pb['firstName'] ?? ''} ${pb['fatherName'] ?? ''} ${pb['grandfatherName'] ?? ''} ${pb['familyName'] ?? ''}'.toLowerCase().trim();
          final aStarts = fullNameA.startsWith(lowerQuery) ? 0 : 1;
          final bStarts = fullNameB.startsWith(lowerQuery) ? 0 : 1;
          return aStarts.compareTo(bStarts);
        });

        // Paginate results locally
        final totalSearchPages = (filtered.length / _pageSize).ceil().clamp(1, 9999);
        final firstPage = _paginateLocally(filtered, 1);

        if (mounted) {
          setState(() {
            _allSearchResults = filtered;
            _searchResultPage = 1;
            _searchResultTotalPages = totalSearchPages;
            _filteredExaminations = firstPage;
            _currentPage = 1;
            _totalPages = totalSearchPages;
            _totalCount = filtered.length;
            _isLoading = false;
          });
        }
      } else {
        throw Exception('Status \${response.statusCode}');
      }
    } catch (e) {
      if (mounted) {
        setState(() { _isLoading = false; _hasError = true; });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Failed to load data: $e'),
            backgroundColor: Colors.red));
      }
    }
  }

  List<Map<String, dynamic>> _paginateLocally(
      List<Map<String, dynamic>> all, int page) {
    final start = (page - 1) * _pageSize;
    if (start >= all.length) return [];
    final end = (start + _pageSize).clamp(0, all.length);
    return all.sublist(start, end);
  }

  // ─────────────────────────────────────────
  // DATA LOADING
  // ─────────────────────────────────────────

  Future<void> _loadAllExaminationsDirect({int page = 1}) async {
    setState(() => _isLoading = true);
    try {
      final searchQuery = _searchController.text.trim();
      final words = searchQuery.split(RegExp(r'\s+'));
      
      // إذا كانت أكثر من كلمة - لا ترسل البحث للـ API، اجلب كل البيانات ثم فلتر محلياً
      final isMultiWordSearch = words.length > 1 && searchQuery.isNotEmpty;
      final apiSearchQuery = isMultiWordSearch ? '' : searchQuery;
      
      final uri = Uri.parse(_allExaminationsApi).replace(queryParameters: {
        'limit': _pageSize.toString(),
        'offset': ((page - 1) * _pageSize).toString(),
        if (apiSearchQuery.isNotEmpty) 'search': apiSearchQuery,
        't': DateTime.now().millisecondsSinceEpoch.toString(),
      });

      final response = await http.get(uri, headers: {
        'Content-Type': 'application/json',
        'Cache-Control': 'no-cache, no-store, must-revalidate, max-age=0',
        'Pragma': 'no-cache',
        'Expires': '0',
      }).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        final List<dynamic> rawData =
            body['data'] ?? (body is List ? body : []);
        var exams = rawData
            .whereType<Map>()
            .map((e) => _processExam(Map<String, dynamic>.from(e)))
            .whereType<Map<String, dynamic>>()
            .toList();

        // احفظ البيانات وفلترها محلياً بناءً على البحث الحالي
        final searchQuery = _searchController.text.trim();
        final filtered = searchQuery.isNotEmpty 
            ? _filterExaminationsLocally(searchQuery, exams)
            : exams;

        setState(() {
          _filteredExaminations = filtered;
          _currentPage = page;
          _totalPages = (body is Map) ? (body['totalPages'] ?? 1) : 1;
          _totalCount = (body is Map) ? (body['total'] ?? rawData.length) : rawData.length;
          _isLoading = false;
        });
      } else {
        throw Exception('Status ${response.statusCode}');
      }
    } catch (e) {
      setState(() { 
        _isLoading = false; 
        _hasError = true;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Failed to load data: $e'),
            backgroundColor: Colors.red));
      }
    }
  }

  // ─────────────────────────────────────────
  // FILTER EXAMINATIONS LOCALLY
  // ─────────────────────────────────────────

  /// فلترة محلية تبحث عن كل كلمة في حقول الاسم المختلفة (الاسم الأول، اسم الأب، اسم الجد، الاسم العائلي، رقم الهوية)
  List<Map<String, dynamic>> _filterExaminationsLocally(
    String searchQuery, [
    List<Map<String, dynamic>>? examinations,
  ]) {
    examinations ??= _filteredExaminations;
    if (searchQuery.isEmpty) return examinations;

    final lowerQuery = searchQuery.toLowerCase().trim();

    return examinations.where((exam) {
      final patient = safeConvertMap(exam['patient'] ?? {});
      final firstName      = (patient['firstName']      ?? patient['FIRSTNAME']      ?? '').toString().toLowerCase();
      final fatherName     = (patient['fatherName']     ?? patient['FATHERNAME']     ?? '').toString().toLowerCase();
      final grandfatherName= (patient['grandfatherName']?? patient['GRANDFATHERNAME']?? '').toString().toLowerCase();
      final familyName     = (patient['familyName']     ?? patient['FAMILYNAME']     ?? '').toString().toLowerCase();
      final idNumber       = (patient['idNumber']       ?? patient['IDNUMBER']       ?? '').toString().toLowerCase();

      // Build the full concatenated name so "احمد عبد الله" matches across fields
      final fullName = '$firstName $fatherName $grandfatherName $familyName'.trim();

      // Check if the full query appears anywhere in the full name OR id
      if (fullName.contains(lowerQuery) || idNumber.contains(lowerQuery)) {
        return true;
      }

      // Fallback: every word must appear somewhere in the name fields (handles partial word searches)
      final words = lowerQuery.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      return words.every((word) =>
          firstName.contains(word) ||
          fatherName.contains(word) ||
          grandfatherName.contains(word) ||
          familyName.contains(word) ||
          idNumber.contains(word));
    }).toList();
  }

  void _goToPage(int page) {
    if (page < 1 || page > _totalPages || page == _currentPage) return;
    if (_allSearchResults != null) {
      // Search mode: paginate locally from cached results
      final pageData = _paginateLocally(_allSearchResults!, page);
      setState(() {
        _filteredExaminations = pageData;
        _currentPage = page;
        _searchResultPage = page;
      });
    } else {
      _loadAllExaminationsDirect(page: page);
    }
  }

  // ─────────────────────────────────────────
  // PROCESS EXAM ROW
  // ─────────────────────────────────────────

  Map<String, dynamic>? _processExam(Map<String, dynamic> raw) {
    try {
      String nk(String key) =>
          key.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toLowerCase();
      dynamic pick(List<String> keys) {
        for (final k in keys) { if (raw.containsKey(k)) return raw[k]; }
        final nKeys = keys.map(nk).toSet();
        for (final e in raw.entries) {
          if (nKeys.contains(nk(e.key))) return e.value;
        }
        return null;
      }

      DateTime examDate;
      try {
        examDate = raw['EXAM_DATE'] is String
            ? DateTime.parse(raw['EXAM_DATE'])
            : DateTime.now();
      } catch (_) {
        examDate = DateTime.now();
      }

      final patient = safeConvertMap(
          pick(const ['PATIENT_DATA', 'patient_data']) ?? {});
      final doctor = safeConvertMap(
          pick(const ['DOCTOR_DATA', 'doctor_data']) ?? {});
      final examId =
          pick(const ['EXAM_ID', 'exam_id', 'examId'])?.toString();
      final patientUid =
          pick(const ['PATIENT_UID', 'patient_uid', 'patientId'])?.toString();
      final doctorId =
          pick(const ['DOCTOR_ID', 'doctor_id', 'doctorId'])?.toString();

      Map<String, dynamic> parseField(dynamic raw) {
        if (raw == null) return {};
        if (raw is String && raw.isNotEmpty) {
          try { return safeConvertMap(json.decode(raw)); } catch (_) {}
        }
        if (raw is Map) return safeConvertMap(raw);
        return {};
      }

      return {
        'exam_id': examId,
        'patient': {
          ...patient,
          'id': patient['PATIENT_UID'] ?? patient['patient_uid'] ?? patientUid,
          'firstName': patient['FIRSTNAME'] ?? '',
          'fatherName': patient['FATHERNAME'] ?? '',
          'grandfatherName': patient['GRANDFATHERNAME'] ?? '',
          'familyName': patient['FAMILYNAME'] ?? '',
          'idNumber': patient['IDNUMBER'] ?? '',
          'birthDate': patient['BIRTHDATE'] ?? '',
          'gender': patient['GENDER'] ?? '',
          'phone': patient['PHONE'] ?? '',
          'medicalRecordNo': patient['MEDICAL_RECORD_NO'] ?? '',
          'idImage': patient['IDIMAGE']?.toString(),
          'iqrar': patient['IQRAR']?.toString(),
          'IDIMAGE': patient['IDIMAGE']?.toString(),
          'IQRAR': patient['IQRAR']?.toString(),
        },
        'examination': {
          'timestamp': examDate.millisecondsSinceEpoch,
          'examData':
              parseField(pick(const ['EXAM_DATA', 'exam_data', 'examData'])),
          'screening': parseField(pick(
              const ['SCREENING_DATA', 'screening_data', 'screening'])),
          'dentalFormData': parseField(pick(
              const ['DENTAL_FORM_DATA', 'dental_form_data', 'dentalFormData'])),
          'notes': raw['NOTES'],
          'DOCTOR_ID': doctorId,
          'doctor_id': doctorId,
          'EXAM_ID': examId,
          'exam_id': examId,
          'EXAM_DATE': raw['EXAM_DATE'],
        },
        'doctor': {
          ...doctor,
          'name': doctor['FULL_NAME'] ?? 'Unknown Doctor',
          'id': doctorId,
        },
      };
    } catch (_) {
      return null;
    }
  }

  // ─────────────────────────────────────────
  // LOAD FULL EXAM (lazy)
  // ─────────────────────────────────────────

  Future<Map<String, dynamic>> _loadFullExam(String examId) async {
    try {
      String nk(String key) =>
          key.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toLowerCase();
      final response = await http
          .get(Uri.parse('$_baseApiUrl/API/examination-full/$examId'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return {};
      final fullData = json.decode(response.body);
      if (fullData is! Map) return {};
      final map = Map<String, dynamic>.from(fullData);

      dynamic pick(List<String> keys) {
        for (final k in keys) { if (map.containsKey(k)) return map[k]; }
        final nKeys = keys.map(nk).toSet();
        for (final e in map.entries) {
          if (nKeys.contains(nk(e.key.toString()))) return e.value;
        }
        return null;
      }

      Map<String, dynamic> parseField(dynamic raw) {
        if (raw == null) return {};
        if (raw is String && raw.isNotEmpty) {
          try { return safeConvertMap(json.decode(raw)); } catch (_) {}
        }
        if (raw is Map) return safeConvertMap(raw);
        return {};
      }

      return {
        'examData': parseField(pick(
            const ['EXAM_DATA', 'exam_data', 'examData', 'EXAMDATA'])),
        'screening': parseField(pick(const [
          'SCREENING_DATA', 'screening_data', 'screening', 'SCREENING',
          'screeningData'
        ])),
        'dentalFormData': parseField(pick(const [
          'DENTAL_FORM_DATA', 'dental_form_data', 'dentalFormData',
          'DENTALFORMDATA'
        ])),
        'notes': fullData['NOTES'] ?? fullData['notes'],
      };
    } catch (_) {
      return {};
    }
  }

  // ─────────────────────────────────────────
  // API HELPERS (READ-ONLY — no POST/PUT/DELETE)
  // ─────────────────────────────────────────

  Future<List<Map<String, dynamic>>> _getAssignedStudents(
      String? patientId) async {
    if (patientId == null || patientId.isEmpty) return [];
    try {
      final response = await http
          .get(Uri.parse('$_baseApiUrl/API/patient_assignments/$patientId'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = json.decode(response.body);
      if (data is! List) return [];
      return data.whereType<Map>().map((item) {
        final m = Map<String, dynamic>.from(item);
        return {
          'student_id': item['STUDENT_ID']?.toString() ?? '',
          'full_name': extractFullName(m),
          'first_name': extractFirstName(m),
          'student_university_id':
              item['STUDENT_UNIVERSITY_ID']?.toString() ?? '',
          'assigned_date': item['ASSIGNED_DATE']?.toString() ?? '',
        };
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _getPrescriptions(
      String? patientId) async {
    if (patientId == null || patientId.isEmpty) return [];
    try {
      final response = await http
          .get(Uri.parse('$_prescriptionsApi/patient/$patientId'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = json.decode(response.body);
      if (data is! List) return [];
      return data.whereType<Map>().map((item) => {
            'prescription_id': item['PRESCRIPTION_ID'] ?? '',
            'medicine_name': item['MEDICINE_NAME'] ?? '',
            'quantity': item['QUANTITY'] ?? '',
            'usage_time': item['USAGE_TIME'] ?? '',
            'doctor_name': item['DOCTOR_NAME'] ?? '',
            'prescription_date': item['PRESCRIPTION_DATE'] ?? '',
          }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _getClinicalProcedures(
      String? patientId, String? patientIdNumber) async {
    final id =
        patientId?.isNotEmpty == true ? patientId : patientIdNumber;
    if (id == null || id.isEmpty) return [];
    try {
      final response = await http
          .get(Uri.parse('$_baseApiUrl/API/clinical_procedures/patient/$id'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = json.decode(response.body);
      if (data is! List) return [];
      return data.whereType<Map>().map((item) => {
            'procedure_id': item['PROCEDURE_ID'] ?? '',
            'clinic_name': item['CLINIC_NAME'] ?? '',
            'date_of_operation': item['DATE_OF_OPERATION'] ?? '',
            'date_of_second_visit': item['DATE_OF_SECOND_VISIT'] ?? '',
            'patient_name': item['PATIENT_NAME'] ?? '',
            'student_name': item['STUDENT_NAME'] ?? '',
            'supervisor_name': item['SUPERVISOR_NAME'] ?? '',
            'tooth_no': item['TOOTH_NO'] ?? '',
            'type_of_operation': item['TYPE_OF_OPERATION'] ?? '',
          }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _getXrayImages(
      String? patientId) async {
    if (patientId == null || patientId.isEmpty) return [];
    try {
      final response = await http
          .get(Uri.parse('$_xrayImagesApi/$patientId'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = json.decode(response.body);
      final list = data is List
          ? data
          : (data is Map && data['data'] is List)
              ? data['data'] as List
              : (data is Map && data['images'] is List)
                  ? data['images'] as List
                  : null;
      if (list == null) return [];
      return list
          .whereType<Map>()
          .map((item) {
            final m = Map<String, dynamic>.from(item);
            final url = (m['IMAGE_URL'] ?? m['image_url'] ??
                    m['CLOUDINARY_URL'] ?? m['cloudinary_url'] ?? m['url'])
                ?.toString() ?? '';
            return {
              'image_url': url,
              'student_name':
                  (m['STUDENT_NAME'] ?? m['student_name'] ?? 'Unknown')
                      .toString(),
              'xray_type':
                  (m['XRAY_TYPE'] ?? m['xray_type'] ?? 'Unknown').toString(),
              'uploaded_at':
                  (m['UPLOADED_AT'] ?? m['uploaded_at'] ?? m['created_at'] ?? '')
                      .toString(),
            };
          })
          .where((img) =>
              img['image_url']!.isNotEmpty &&
              img['image_url']!.toLowerCase() != 'null')
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _getAttachments(String? patientId) async {
    if (patientId == null || patientId.isEmpty) return [];
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/API/patient-attachments/$patientId');
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = json.decode(response.body);
      if (data is! Map) return [];
      final attachmentsList = data['data'] ?? [];
      if (attachmentsList is! List) return [];
      return attachmentsList.whereType<Map>().map((item) {
        return {
          'attachment_id': item['ATTACHMENT_ID']?.toString() ?? '',
          'file_name': item['FILE_NAME']?.toString() ?? '',
          'file_url': item['FILE_URL']?.toString() ?? '',
          'uploaded_at': item['UPLOADED_AT']?.toString() ?? '',
          'uploaded_by': item['UPLOADED_BY']?.toString() ?? '',
        };
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _getNotes(String patientId) async {
    if (patientId.isEmpty) return [];
    try {
      final r = await http
          .get(Uri.parse('$_patientNotesApi/$patientId'))
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return [];
      final body = json.decode(r.body);
      final list = body is List
          ? body
          : (body['data'] is List ? body['data'] as List : []);
      return list.whereType<Map>().map((m) => {
            'note_id': m['NOTE_ID']?.toString() ?? '',
            'doctor_id': m['DOCTOR_ID']?.toString() ?? '',
            'doctor_name': m['DOCTOR_NAME']?.toString() ?? '',
            'note_text': m['NOTE_TEXT']?.toString() ?? '',
            'created_at': m['CREATED_AT']?.toString() ?? '',
            'updated_at': m['UPDATED_AT']?.toString() ?? '',
          }).toList();
    } catch (_) {
      return [];
    }
  }

  // ─────────────────────────────────────────
  // VALUE HELPERS
  // ─────────────────────────────────────────

  String _getFullName(Map<String, dynamic> p) =>
      '${p['firstName'] ?? p['FIRSTNAME'] ?? ''} '
      '${p['fatherName'] ?? p['FATHERNAME'] ?? ''} '
      '${p['grandfatherName'] ?? p['GRANDFATHERNAME'] ?? ''} '
      '${p['familyName'] ?? p['FAMILYNAME'] ?? ''}'
          .trim()
          .replaceAll(RegExp(r'\s+'), ' ');

  String _formatDate(String? s,
      {String fmt = 'yyyy-MM-dd HH:mm', String fallback = 'Not specified'}) {
    if (s == null || s.isEmpty) return fallback;
    try {
      return DateFormat(fmt).format(DateTime.parse(s));
    } catch (_) {
      return s;
    }
  }

  String _calculateAge(dynamic birthDateValue) {
    DateTime? bd;
    if (birthDateValue is String) bd = DateTime.tryParse(birthDateValue);
    else if (birthDateValue is int)
      bd = DateTime.fromMillisecondsSinceEpoch(birthDateValue);
    if (bd == null || bd.isAfter(DateTime.now())) return _tr('age_unknown');
    final diff = DateTime.now().difference(bd);
    final y = diff.inDays ~/ 365;
    final m = (diff.inDays % 365) ~/ 30;
    final d = (diff.inDays % 365) % 30;
    if (y > 0) return '$y ${_tr('years')}';
    if (m > 0) return '$m ${_tr('months')}';
    return '$d ${_tr('days')}';
  }

  bool _isChildPatient(Map<String, dynamic> patient) {
    final bv = patient['birthDate'] ?? patient['BIRTHDATE'];
    if (bv == null) return false;
    DateTime? bd;
    if (bv is String) bd = DateTime.tryParse(bv);
    else if (bv is int) bd = DateTime.fromMillisecondsSinceEpoch(bv);
    if (bd == null) return false;
    return DateTime.now().difference(bd).inDays ~/ 365 <= 12;
  }

  bool _toBool(dynamic v) {
    if (v == null) return false;
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) {
      final n = v.trim().toLowerCase();
      return n == '1' || n == 'true' || n == 'yes' || n == 'y';
    }
    return false;
  }

  String _toYesNo(dynamic v) => _toBool(v) ? 'Yes' : 'No';

  String _safeStr(dynamic v) {
    if (v == null) return '';
    if (v is String) {
      final t = v.trim();
      return (t == '[object Object]' || t.toLowerCase() == 'null') ? '' : t;
    }
    if (v is Map) {
      for (final key in ['text', 'value', 'notes']) {
        if (v.containsKey(key) && v[key] != null)
          return v[key].toString().trim();
      }
      return '';
    }
    if (v is List) return v.isEmpty ? '' : v.join(', ').trim();
    try {
      final s = v.toString().trim();
      return (s == '[object Object]' || s == '{}' || s.toLowerCase() == 'null')
          ? ''
          : s;
    } catch (_) {
      return '';
    }
  }

  String _normalizeKey(String key) =>
      key.replaceAll(RegExp(r'[_\- ]'), '').toLowerCase();

  String _convertToYesNo(dynamic value) {
    if (value == null) return 'No';
    if (value is bool) return value ? 'Yes' : 'No';
    if (value is num) return value == 1 ? 'Yes' : 'No';
    if (value is String) {
      if (value.toLowerCase() == 'true' || value == '1') return 'Yes';
      return 'No';
    }
    return 'No';
  }

  bool _isTruthyValue(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final n = value.trim().toLowerCase();
      return n == '1' || n == 'true' || n == 'yes' || n == 'y';
    }
    return false;
  }

  bool _isValidImageUrl(dynamic v) {
    if (v == null) return false;
    final s = v.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null' || s.length < 10) return false;
    return s.startsWith('http://') || s.startsWith('https://') ||
        s.contains('res.cloudinary.com');
  }

  String _normalizeScreeningKey(String key) => key
      .replaceAll('_', '')
      .replaceAll('-', '')
      .replaceAll(' ', '')
      .toLowerCase();

  List<String> _extractList(dynamic raw) {
    if (raw == null) return [];
    if (raw is List)
      return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    if (raw is Map) {
      final result = <String>[];
      Map<String, dynamic>.from(raw).forEach((k, v) {
        if (v is List) {
          result.addAll(
              v.map((e) => e.toString().trim()).where((e) => e.isNotEmpty));
        } else if (_toBool(v)) {
          result.add(k.toString().trim());
        }
      });
      return result.where((e) => e.isNotEmpty).toList();
    }
    if (raw is String) {
      if (raw.trim().isEmpty) return [];
      try { return _extractList(json.decode(raw)); } catch (_) {}
      return raw
          .replaceAll('[', '')
          .replaceAll(']', '')
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return [];
  }

  bool _convertToBool(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is num) return value == 1;
    if (value is String)
      return value.toLowerCase() == 'true' || value == '1';
    return false;
  }

  // ─────────────────────────────────────────
  // SHARED UI BUILDERS
  // ─────────────────────────────────────────

  Widget _buildDetailSection(
      {required String title, required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold, color: textPrimary)),
        const SizedBox(height: 12),
        ...children,
      ]),
    );
  }

  Widget _buildDetailItem(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: LayoutBuilder(builder: (_, c) {
          if (c.maxWidth < 360) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(value, softWrap: true),
            ]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
                flex: 2,
                child: Text(label,
                    style: const TextStyle(fontWeight: FontWeight.bold))),
            Expanded(flex: 3, child: Text(value)),
          ]);
        }),
      );

  Widget _buildCopyableDetailItem(
      BuildContext context, String label, String value) {
    final trimmed = value.trim();
    final hasValue = trimmed.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(
            flex: 2,
            child: Text(label,
                style: const TextStyle(fontWeight: FontWeight.bold))),
        Expanded(
            flex: 3,
            child: Row(children: [
              Expanded(
                child: SelectableText(
                  hasValue ? trimmed : _tr('no_number'),
                  maxLines: 1,
                  style:
                      TextStyle(color: hasValue ? textPrimary : textSecondary),
                ),
              ),
              IconButton(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                icon: Icon(Icons.copy,
                    size: 18, color: hasValue ? primaryColor : Colors.grey),
                onPressed: hasValue
                    ? () async {
                        await Clipboard.setData(ClipboardData(text: trimmed));
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('$label ${_tr('copied_to_clipboard')}'),
                            duration: const Duration(milliseconds: 1200)));
                      }
                    : null,
              ),
            ])),
      ]),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 16, color: textSecondary),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  style: const TextStyle(color: textPrimary), softWrap: true)),
        ]),
      );

  Widget _buildSectionLabel(String title) => Text(title,
      style:
          TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: primaryColor));

  Widget _buildInfoBox(String text) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.grey[300]!)),
        child: Text(text,
            style: const TextStyle(fontSize: 13, color: Color(0xFF333333))));

  Widget _buildBulletList(List<String> items) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: items
            .map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    const Text('• ',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.bold)),
                    Expanded(
                        child: Text(item,
                            style: const TextStyle(
                                fontSize: 13, color: Color(0xFF333333)))),
                  ]),
                ))
            .toList(),
      );

  Widget _buildScrollableTable({
    required List<DataColumn> columns,
    required List<DataRow> rows,
    double maxWidthForFull = 800,
  }) {
    final table = DataTable(
        columnSpacing: 16,
        horizontalMargin: 8,
        dataRowMaxHeight: 60,
        headingRowHeight: 50,
        columns: columns,
        rows: rows);
    return LayoutBuilder(
        builder: (_, c) => c.maxWidth > maxWidthForFull
            ? table
            : SingleChildScrollView(
                scrollDirection: Axis.horizontal, child: table));
  }

  // ─────────────────────────────────────────
  // IMAGE BUILDERS
  // ─────────────────────────────────────────

  Widget _buildAllPatientImages(Map<String, dynamic> patient) {
    final images = <Map<String, String>>[];
    if (_isValidImageUrl(patient['IDIMAGE'] ?? patient['idImage'])) {
      images.add({
        'title': 'ID Card',
        'url': (patient['IDIMAGE'] ?? patient['idImage']).toString()
      });
    }
    if (_isValidImageUrl(patient['IQRAR'] ?? patient['iqrar'])) {
      images.add({
        'title': 'Iqrar Document',
        'url': (patient['IQRAR'] ?? patient['iqrar']).toString()
      });
    }
    if (images.isEmpty) {
      return Container(
        width: 200,
        height: 150,
        decoration: BoxDecoration(
            border: Border.all(color: Colors.grey),
            borderRadius: BorderRadius.circular(8),
            color: Colors.grey[100]),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.perm_identity, size: 40, color: Colors.grey[400]),
          const SizedBox(height: 8),
          Text('No documents available',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[500], fontSize: 12)),
        ]),
      );
    }
    return Column(children: [
      Text('Patient Documents',
          style: TextStyle(
              fontSize: 18, fontWeight: FontWeight.bold, color: primaryColor)),
      const SizedBox(height: 16),
      Wrap(
        spacing: 16,
        runSpacing: 16,
        children: images
            .map((img) => _buildImageThumbnail(img['title']!, img['url']!))
            .toList(),
      ),
    ]);
  }

  Widget _buildImageThumbnail(String title, String imageUrl) {
    return Column(children: [
      GestureDetector(
        onTap: () => _showImageDialog(context, imageUrl, title),
        child: Container(
          width: 120,
          height: 100,
          decoration: BoxDecoration(
              border: Border.all(color: primaryColor),
              borderRadius: BorderRadius.circular(8)),
          child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SmartImageLoader(imageUrl: imageUrl)),
        ),
      ),
      const SizedBox(height: 4),
      Text(title,
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: primaryColor)),
    ]);
  }

  Widget _buildPatientAttachments(List<Map<String, dynamic>> attachments) {
    final images = attachments.where((a) {
      final url = a['file_url'] as String?;
      return url != null && _isValidImageUrl(url);
    }).toList();

    if (images.isEmpty) return const SizedBox.shrink();

    return Column(children: [
      const SizedBox(height: 24),
      Text('Patient Attachments',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primaryColor)),
      const SizedBox(height: 16),
      Wrap(
          spacing: 16,
          runSpacing: 16,
          children: images
              .map((attachment) => GestureDetector(
                    onTap: () => _showImageDialog(
                        context,
                        attachment['file_url'] as String? ?? '',
                        ''),
                    child: Container(
                      width: 120,
                      height: 100,
                      decoration: BoxDecoration(
                          border: Border.all(color: primaryColor),
                          borderRadius: BorderRadius.circular(8)),
                      child: Stack(children: [
                        ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SmartImageLoader(
                                imageUrl:
                                    attachment['file_url'] as String? ?? '')),
                        Positioned(
                            right: 4,
                            top: 4,
                            child: Container(
                                decoration: BoxDecoration(
                                    color: primaryColor,
                                    borderRadius:
                                        BorderRadius.circular(4)),
                                padding: const EdgeInsets.all(2),
                                child: const Icon(Icons.zoom_in,
                                    color: Colors.white,
                                    size: 16)))
                      ]),
                    ),
                  ))
              .toList()),
    ]);
  }

  void _showImageDialog(BuildContext context, String imageUrl, String title) {
    if (imageUrl.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No image available')));
      return;
    }
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.black,
            child: Row(children: [
              Expanded(
                  child: Text(title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis)),
              IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context)),
            ]),
          ),
          Expanded(
            child: Container(
              width: double.infinity,
              color: Colors.grey[900],
              child: InteractiveViewer(
                panEnabled: true,
                minScale: 0.5,
                maxScale: 4.0,
                child: SmartImageLoader(
                  imageUrl: imageUrl,
                  fit: BoxFit.contain,
                  errorWidget: Center(
                      child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                        const Icon(Icons.error, size: 60, color: Colors.red),
                        const SizedBox(height: 16),
                        const Text('Failed to load image',
                            style: TextStyle(
                                color: Colors.white, fontSize: 18)),
                      ])),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            color: Colors.black,
            child: const Column(children: [
              Text('Pinch to zoom • Drag to pan',
                  style: TextStyle(color: Colors.white60, fontSize: 14)),
              SizedBox(height: 4),
              Text('Double tap to reset zoom',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }

  // ─────────────────────────────────────────
  // ASSIGNED STUDENTS
  // ─────────────────────────────────────────

  Widget _buildAssignedStudentsCard(
      Map<String, dynamic> patientExam, BuildContext context) {
    final patient = safeConvertMap(patientExam['patient']);
    final patientId =
        patient['PATIENT_UID']?.toString() ?? patient['id']?.toString();

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _getAssignedStudents(patientId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final students = snapshot.data ?? [];
        if (students.isEmpty) {
          return _buildDetailSection(
              title: _tr('assigned_students'),
              children: [
                Center(
                    child: Column(children: [
                  Icon(Icons.school, size: 48, color: Colors.grey[400]),
                  const SizedBox(height: 8),
                  Text(_tr('no_assigned_students'),
                      style: TextStyle(
                          color: textSecondary, fontStyle: FontStyle.italic)),
                ])),
              ]);
        }
        return _buildDetailSection(
          title: '${_tr('assigned_students')} (${students.length})',
          children: [
            _buildScrollableTable(
              columns: const [
                DataColumn(
                    label: Text('Student Name',
                        style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(
                    label: Text('University ID',
                        style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(
                    label: Text('Assignment Date',
                        style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: students.map((s) {
                final name =
                    (s['full_name'] ?? s['first_name'] ?? 'Unknown').toString().trim();
                return DataRow(cells: [
                  DataCell(Text(name.isNotEmpty ? name : 'Unknown Student',
                      style: TextStyle(fontSize: 12, color: primaryColor))),
                  DataCell(Text(
                      s['student_university_id']?.toString() ?? 'N/A',
                      style: const TextStyle(fontSize: 12))),
                  DataCell(Text(_formatDate(s['assigned_date']),
                      style: const TextStyle(fontSize: 12))),
                ]);
              }).toList(),
            ),
          ],
        );
      },
    );
  }

  // ─────────────────────────────────────────
  // GENERAL NOTES — READ-ONLY
  // ─────────────────────────────────────────

  Widget _buildGeneralNotesCard(
      {required String patientId, required BuildContext context}) {
    return _GeneralNotesSectionReadOnly(
      patientId: patientId,
      getNotes: _getNotes,
      primaryColor: primaryColor,
      cardColor: cardColor,
      borderColor: borderColor,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
    );
  }

  // ─────────────────────────────────────────
  // PRESCRIPTIONS — READ-ONLY
  // ─────────────────────────────────────────

  Widget _buildPrescriptionsCard(
      Map<String, dynamic> patientExam, BuildContext context) {
    final patient = safeConvertMap(patientExam['patient']);
    final patientId =
        patient['PATIENT_UID']?.toString() ?? patient['id']?.toString();

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _getPrescriptions(patientId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final rxs = snapshot.data ?? [];
        if (rxs.isEmpty) {
          return _buildDetailSection(
              title: _tr('prescriptions'),
              children: [
                Center(
                    child: Column(children: [
                  Icon(Icons.medication, size: 48, color: Colors.grey[400]),
                  const SizedBox(height: 8),
                  Text(_tr('no_prescriptions'),
                      style: TextStyle(
                          color: textSecondary, fontStyle: FontStyle.italic)),
                ])),
              ]);
        }
        return _buildDetailSection(
          title: '${_tr('prescriptions')} (${rxs.length})',
          children: [
            _buildScrollableTable(
              columns: const [
                DataColumn(
                    label: Text('Medicine Name',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(
                    label: Text('Quantity',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(
                    label: Text('Usage Time',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(
                    label: Text('Doctor',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(
                    label: Text('Prescription Date',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
              ],
              rows: rxs
                  .map((rx) => DataRow(cells: [
                        DataCell(Text(rx['medicine_name'] ?? 'N/A',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: primaryColor))),
                        DataCell(Text(rx['quantity']?.toString() ?? 'N/A',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold))),
                        DataCell(Text(rx['usage_time'] ?? 'N/A',
                            style: const TextStyle(fontSize: 12))),
                        DataCell(Text('د. ${rx['doctor_name'] ?? 'N/A'}',
                            style: const TextStyle(fontSize: 12))),
                        DataCell(Text(
                            _formatDate(rx['prescription_date'],
                                fmt: 'yyyy-MM-dd'),
                            style: const TextStyle(fontSize: 12))),
                      ]))
                  .toList(),
            ),
          ],
        );
      },
    );
  }

  // ─────────────────────────────────────────
  // CLINICAL PROCEDURES — READ-ONLY (no edit/delete)
  // ─────────────────────────────────────────

  Widget _buildClinicalProceduresCard(
      Map<String, dynamic> patientExam, BuildContext context) {
    final patient = safeConvertMap(patientExam['patient']);
    final patientId =
        patient['PATIENT_UID']?.toString() ?? patient['id']?.toString();
    final patientIdNumber =
        patient['idNumber']?.toString() ?? patient['IDNUMBER']?.toString();

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _getClinicalProcedures(patientId, patientIdNumber),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final procs = snapshot.data ?? [];
        if (procs.isEmpty) {
          return _buildDetailSection(
              title: _tr('clinical_procedures'),
              children: [
                Center(
                    child: Column(children: [
                  Icon(Icons.medical_services,
                      size: 48, color: Colors.grey[400]),
                  const SizedBox(height: 8),
                  Text(_tr('no_clinical_procedures'),
                      style: TextStyle(
                          color: textSecondary, fontStyle: FontStyle.italic)),
                ])),
              ]);
        }
        return _buildDetailSection(
          title: '${_tr('clinical_procedures')} (${procs.length})',
          children: [
            _buildScrollableTable(
              columns: const [
                DataColumn(
                    label: Text('Date',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(
                    label: Text('Next Visit',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(
                    label: Text('Procedure Type',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(
                    label: Text('Tooth No',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(
                    label: Text('Clinic',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(
                    label: Text('Student',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(
                    label: Text('Supervisor',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14))),
              ],
              rows: procs
                  .map((p) => DataRow(cells: [
                        DataCell(Text(
                            _formatDate(p['date_of_operation'],
                                fmt: 'yyyy-MM-dd'),
                            style: const TextStyle(fontSize: 12))),
                        DataCell(Text(
                            _formatDate(p['date_of_second_visit'],
                                fmt: 'yyyy-MM-dd'),
                            style: const TextStyle(fontSize: 12))),
                        DataCell(Text(p['type_of_operation'] ?? 'N/A',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: primaryColor))),
                        DataCell(Text(p['tooth_no'] ?? 'N/A',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold))),
                        DataCell(Text(p['clinic_name'] ?? 'N/A',
                            style: const TextStyle(fontSize: 12))),
                        DataCell(Text(p['student_name'] ?? 'N/A',
                            style: const TextStyle(fontSize: 12))),
                        DataCell(Text(p['supervisor_name'] ?? 'N/A',
                            style: const TextStyle(fontSize: 12))),
                      ]))
                  .toList(),
            ),
          ],
        );
      },
    );
  }

  // ─────────────────────────────────────────
  // X-RAY IMAGES
  // ─────────────────────────────────────────

  Widget _buildXrayImagesCard(
      Map<String, dynamic> patientExam, BuildContext context) {
    final patient = safeConvertMap(patientExam['patient']);
    final patientId =
        patient['PATIENT_UID']?.toString() ?? patient['id']?.toString();

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _getXrayImages(patientId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final images = snapshot.data ?? [];
        if (images.isEmpty) {
          return _buildDetailSection(
              title: _tr('xray_images'),
              children: [
                Center(
                    child: Column(children: [
                  Icon(Icons.photo_library, size: 48, color: Colors.grey[400]),
                  const SizedBox(height: 8),
                  Text(_tr('no_xray_images'),
                      style: TextStyle(
                          color: textSecondary, fontStyle: FontStyle.italic)),
                ])),
              ]);
        }
        return _buildDetailSection(
          title: '${_tr('xray_images')} (${images.length})',
          children: [
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate:
                  const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 240,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 0.85,
              ),
              itemCount: images.length,
              itemBuilder: (context, index) =>
                  _buildXrayCard(images[index], context),
            ),
          ],
        );
      },
    );
  }

  Widget _buildXrayCard(Map<String, dynamic> image, BuildContext context) {
    final imageUrl = image['image_url']?.toString() ?? '';
    final xrayType = image['xray_type']?.toString() ?? 'Unknown';
    final studentName = image['student_name']?.toString() ?? 'Unknown';
    final uploadedAt = image['uploaded_at']?.toString() ?? '';

    return Card(
      elevation: 2,
      child: InkWell(
        onTap: () => _showImageDialog(context, imageUrl, xrayType),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                color: Colors.grey[100],
                child: imageUrl.isEmpty
                    ? Center(
                        child: Icon(Icons.broken_image,
                            size: 40, color: Colors.grey[400]))
                    : SmartImageLoader(imageUrl: imageUrl, fit: BoxFit.cover),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(xrayType,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text('By: $studentName',
                      style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(_formatDate(uploadedAt),
                      style: TextStyle(fontSize: 9, color: Colors.grey[500]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────
  // SCREENING SECTIONS
  // ─────────────────────────────────────────

  Widget _buildChiefComplaintCard(Map<String, dynamic> sd) {
    final cc = _safeStr(sd['chiefComplaint'] ?? sd['chief_complaint'] ??
        sd['ChiefComplaint'] ?? sd['CHIEF_COMPLAINT']);
    if (cc.isEmpty) return const SizedBox.shrink();
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('B. Chief Complaint',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: primaryColor)),
          const SizedBox(height: 12),
          Text(cc, style: TextStyle(fontSize: 14, color: Colors.blue[700])),
        ]),
      ),
    );
  }

  Widget _buildMedicalHistoryCard(Map<String, dynamic> sd) {
    final medicalHistory = safeConvertMap(sd['medicalHistory'] ??
        sd['medical_history'] ??
        sd['MedicalHistory'] ??
        sd['MEDICAL_HISTORY'] ??
        {});
    final questions = _getMedicalHistoryQuestions(medicalHistory);
    if (questions.isEmpty) return const SizedBox.shrink();

    final positiveExplanation = _safeStr(
        sd['positiveAnswersExplanation'] ?? sd['POSITIVE_ANSWERS_EXPLANATION']);
    final healthProblems =
        _extractList(sd['healthProblems'] ?? sd['HEALTH_PROBLEMS']);
    final medications = _extractList(sd['medications'] ?? sd['MEDICATIONS']);
    final medBefore = sd['medicationRequiredBeforeDental'] ??
        sd['medicinrequiredbefore'] ??
        false;
    final smokeOrTobacco =
        sd['smokeOrTobacco'] ?? sd['smokeortobacco'] ?? false;
    final smokeKind = _safeStr(sd['smokeKind'] ?? sd['SMOKE_KIND']);
    final smokeFreq = _safeStr(sd['smokeFrequency'] ?? sd['SMOKE_FREQUENCY']);

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('C. Medical History',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: primaryColor)),
          const SizedBox(height: 12),
          _buildScrollableTable(
            columns: const [
              DataColumn(
                  label: Text('Condition',
                      style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(
                  label: Text('Status',
                      style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            rows: questions
                .map((q) => DataRow(cells: [
                      DataCell(Text(q['question']!,
                          style:
                              const TextStyle(fontWeight: FontWeight.w500))),
                      DataCell(Text(q['answer']!,
                          style: TextStyle(
                              color: q['answer'] == 'Yes'
                                  ? Colors.green
                                  : Colors.red,
                              fontWeight: FontWeight.bold))),
                    ]))
                .toList(),
          ),
          if (healthProblems.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            _buildSectionLabel('Health Problems'),
            const SizedBox(height: 8),
            Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.grey[300]!)),
                child: _buildBulletList(healthProblems)),
          ],
          if (positiveExplanation.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            _buildSectionLabel('Explanation of Positive Answers'),
            const SizedBox(height: 8),
            _buildInfoBox(positiveExplanation),
          ],
          if (medications.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            _buildSectionLabel('Current Medications'),
            const SizedBox(height: 8),
            Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.grey[300]!)),
                child: _buildBulletList(medications)),
          ],
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),
          _buildSectionLabel('Medication Required Before Dental Procedures'),
          const SizedBox(height: 8),
          _buildInfoBox(_toYesNo(medBefore)),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 12),
          _buildSectionLabel('Smoke or Use Tobacco'),
          const SizedBox(height: 8),
          _buildInfoBox(_toYesNo(smokeOrTobacco)),
          if (_toBool(smokeOrTobacco)) ...[
            if (smokeKind.isNotEmpty) ...[
              const SizedBox(height: 12),
              _buildSectionLabel('Type'),
              const SizedBox(height: 8),
              _buildInfoBox(smokeKind),
            ],
            if (smokeFreq.isNotEmpty) ...[
              const SizedBox(height: 12),
              _buildSectionLabel('Frequency'),
              const SizedBox(height: 8),
              _buildInfoBox(smokeFreq),
            ],
          ],
        ]),
      ),
    );
  }

  Widget _buildDentalHistorySection(Map<String, dynamic> sd) {
    final dh = safeConvertMap(sd['dentalHistory'] ?? {});
    if (dh.isEmpty) return const SizedBox.shrink();
    final questions = _getDentalHistoryQuestions(dh);
    if (questions.isEmpty) return const SizedBox.shrink();

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('D. Dental History',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: primaryColor)),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 20,
              horizontalMargin: 0,
              columns: const [
                DataColumn(
                    label: Text('Question',
                        style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(
                    label: Text('Answer',
                        style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: questions
                  .map((q) => DataRow(cells: [
                        DataCell(Container(
                          constraints: const BoxConstraints(minWidth: 200),
                          child: Text(q['question']!,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w500)),
                        )),
                        DataCell(Text(q['answer']!,
                            style: TextStyle(
                              color: q['answer'] == 'Yes'
                                  ? Colors.green
                                  : Colors.red,
                              fontWeight: FontWeight.bold,
                            ))),
                      ]))
                  .toList(),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _buildOralHealthAssessmentSection(Map<String, dynamic> sd) {
    final categories = sd['categories'];
    final totalScore = sd['totalScore'];
    final advice =
        sd['preventiveAdvice']?.toString().trim() ?? '';

    final cats = <Map<String, dynamic>>[];
    if (categories is List) {
      for (var item in categories) {
        if (item is Map && item['name'] != null) {
          cats.add({
            'name': item['name'].toString(),
            'score': item['score']?.toString() ?? '0'
          });
        }
      }
    }
    if (cats.isEmpty && totalScore == null && advice.isEmpty)
      return const SizedBox.shrink();

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('E. Oral Health Assessment',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: primaryColor)),
          const SizedBox(height: 12),
          ...cats.map((cat) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text(cat['name'].toString())),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4)),
                        child: Text('Score: ${cat['score']}',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                      ),
                    ]),
              )),
          if (totalScore != null) ...[
            const Divider(),
            Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Score',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: primaryColor)),
                    child: Text(totalScore.toString(),
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: primaryColor)),
                  ),
                ]),
          ],
          if (advice.isNotEmpty) ...[
            const Divider(),
            const SizedBox(height: 8),
            Text('Preventive Advice',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: primaryColor)),
            const SizedBox(height: 8),
            _buildInfoBox(advice),
          ],
        ]),
      ),
    );
  }

  Widget _buildClinicalExaminationSection(Map<String, dynamic> examData) {
    final sections = [
      (
        'Extraoral Examination',
        {
          'patientProfile': 'Patient Profile',
          'tmj': 'TMJ',
          'lymphNode': 'Lymph Node',
          'lipCompetency': 'Lip Competency',
          'facialSymmetry': 'Facial Symmetry',
        }
      ),
      (
        'Intraoral Examination',
        {
          'incisalClassification': 'Incisal Classification',
          'overjet': 'Overjet',
          'overbite': 'Overbite',
          'crossbite': 'Crossbite',
          'openBite': 'Open Bite',
        }
      ),
      (
        'Soft Tissue Examination',
        {
          'hardPalate': 'Hard Palate',
          'buccalMucosa': 'Buccal Mucosa',
          'floorOfMouth': 'Floor of Mouth',
          'edentulousRidge': 'Edentulous Ridge',
          'tongue': 'Tongue',
        }
      ),
    ];

    final hasData = sections.any((s) =>
        s.$2.keys.any((k) => examData.containsKey(k) && examData[k] != null));
    if (!hasData) return const SizedBox.shrink();

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('F. Clinical Examination',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: primaryColor)),
          const SizedBox(height: 16),
          ...sections.map((s) {
            final data = <String, dynamic>{};
            s.$2.forEach((k, v) {
              if (examData.containsKey(k) && examData[k] != null)
                data[v] = examData[k];
            });
            if (data.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.$1,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: primaryColor)),
                    const SizedBox(height: 8),
                    ...data.entries.map((e) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(children: [
                            Expanded(
                                flex: 2,
                                child: Text(e.key,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600))),
                            Expanded(
                                flex: 3,
                                child: Text(
                                    e.value?.toString() ?? 'N/A')),
                          ]),
                        )),
                  ]),
            );
          }),
        ]),
      ),
    );
  }

  Widget _buildPeriodontalChartTable(Map<String, dynamic> periodontalChart) {
    if (periodontalChart.isEmpty) return const SizedBox.shrink();
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Periodontal Chart (BPE)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 20,
              horizontalMargin: 0,
              columns: const [
                DataColumn(
                    label: Text('Area',
                        style: TextStyle(fontWeight: FontWeight.bold))),
                DataColumn(
                    label: Text('Score',
                        style: TextStyle(fontWeight: FontWeight.bold))),
              ],
              rows: [
                ...periodontalChart.entries
                    .where((e) => e.key != 'periodontalRisk')
                    .map((e) => DataRow(cells: [
                          DataCell(Text(_formatPeriodontalArea(e.key))),
                          DataCell(Text(e.value?.toString() ?? '0',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _getScoreColor(
                                      e.value?.toString() ?? '0')))),
                        ])),
                if (periodontalChart.containsKey('periodontalRisk'))
                  DataRow(cells: [
                    const DataCell(Text('Periodontal Risk',
                        style: TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(
                        periodontalChart['periodontalRisk']?.toString() ?? 'N/A',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _getPeriodontalRiskColor(
                                periodontalChart['periodontalRisk'])))),
                  ]),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  String _formatPeriodontalArea(String area) {
    const map = {
      'Upper right posterior': 'Upper Right Posterior',
      'Upper anterior': 'Upper Anterior',
      'Upper left posterior': 'Upper Left Posterior',
      'Lower right posterior': 'Lower Right Posterior',
      'Lower anterior': 'Lower Anterior',
      'Lower left posterior': 'Lower Left Posterior',
    };
    return map[area] ?? area;
  }

  Color _getScoreColor(String score) {
    switch (score) {
      case '0': return Colors.green;
      case '1': return Colors.blue;
      case '2': return Colors.orange;
      case '3': return Colors.orangeAccent;
      case '4': return Colors.red;
      default: return Colors.grey;
    }
  }

  Color _getPeriodontalRiskColor(dynamic risk) {
    if (risk == null) return Colors.grey;
    final s = risk.toString().toLowerCase();
    if (s.contains('high') || s.contains('3')) return Colors.red;
    if (s.contains('medium') || s.contains('2')) return Colors.orange;
    if (s.contains('low') || s.contains('1')) return Colors.green;
    return Colors.blue;
  }

  // ─────────────────────────────────────────
  // DENTAL FORM DATA
  // ─────────────────────────────────────────

  Widget _buildDentalFormDataTable(Map<String, dynamic> dentalFormData) {
    if (dentalFormData.isEmpty) return const SizedBox.shrink();
    final dentalFormMap = _convertToDentalFormMap(dentalFormData);
    if (dentalFormMap.isEmpty) return const SizedBox.shrink();
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Dental Form Data',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: primaryColor)),
          const SizedBox(height: 12),
          DentalFormTableReadOnly(data: dentalFormMap),
        ]),
      ),
    );
  }

  Map<String, bool> _convertToDentalFormMap(Map<String, dynamic> data) {
    const fieldMapping = {
      'asa1': 'asa1', 'asa2': 'asa2',
      'surgery4': 'surgery4', 'cons4': 'cons4', 'ortho4': 'ortho4',
      'peado4': 'peado4', 'prostho4': 'prostho4', 'endo4': 'endo4',
      'perio4': 'perio4', 'oral_medicine4': 'oral_medicine4',
      'oral_surgery4': 'oral_surgery4',
      'surgery5': 'surgery5', 'cons5': 'cons5', 'ortho5': 'ortho5',
      'peado5': 'peado5', 'prostho5': 'prostho5', 'endo5': 'endo5',
      'perio5': 'perio5', 'oral_medicine5': 'oral_medicine5',
      'oral_surgery5': 'oral_surgery5',
      'simple': 'simple', 'complex': 'complex',
    };
    final result = <String, bool>{};
    data.forEach((key, value) {
      final k = key.toString().toLowerCase();
      if (fieldMapping.containsKey(k)) {
        result[fieldMapping[k]!] = _convertToBool(value);
      }
    });
    return result;
  }

  // ─────────────────────────────────────────
  // DENTAL CHART
  // ─────────────────────────────────────────

  Widget _buildDentalChartSection(
      Map<String, dynamic> dentalChart, Map<String, dynamic> patient) {
    final teethConditions = flattenTeethConditions(dentalChart['teethConditions']);
    final notes = _safeStr(dentalChart['notes']);
    final isChild = _isChildPatient(patient);

    final upperAdult =
        List.generate(8, (i) => '1${8 - i}') + List.generate(8, (i) => '2${i + 1}');
    final lowerAdult =
        List.generate(8, (i) => '4${8 - i}') + List.generate(8, (i) => '3${i + 1}');

    return _buildDetailSection(
      title: _tr('dental_chart'),
      children: [
        _buildChartBadge(
            'Adult Dental Chart (Permanent Teeth)', Colors.green, Icons.people),
        RepaintBoundary(
          child: DentalChartWidget(
            upperTeeth: upperAdult
                .map((n) => ToothDisease(number: n, disease: teethConditions[n]))
                .toList(),
            lowerTeeth: lowerAdult
                .map((n) => ToothDisease(number: n, disease: teethConditions[n]))
                .toList(),
          ),
        ),
        if (isChild) ...[
          const SizedBox(height: 20),
          _buildChartBadge(
              'Child Dental Chart (Primary Teeth)', Colors.blue, Icons.child_care),
          RepaintBoundary(
            child: DentalChartWidget(
              upperTeeth: ['55','54','53','52','51','61','62','63','64','65']
                  .map((n) => ToothDisease(number: n, disease: teethConditions[n]))
                  .toList(),
              lowerTeeth: ['85','84','83','82','81','71','72','73','74','75']
                  .map((n) => ToothDisease(number: n, disease: teethConditions[n]))
                  .toList(),
              isChildChart: true,
            ),
          ),
        ],
        if (notes.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: Colors.amber[50],
                border: Border.all(color: Colors.amber[200]!),
                borderRadius: BorderRadius.circular(8)),
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Icon(Icons.note, color: Colors.amber[700], size: 18),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(notes,
                      style: const TextStyle(height: 1.5, fontSize: 13))),
            ]),
          ),
        ],
      ],
    );
  }

  Widget _buildChartBadge(String text, MaterialColor color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(8),
      margin: const EdgeInsets.only(bottom: 8),
      decoration:
          BoxDecoration(color: color[50], borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Icon(icon, color: color[700], size: 16),
        const SizedBox(width: 8),
        Expanded(
            child: Text(text, style: TextStyle(color: color[700], fontSize: 12))),
      ]),
    );
  }

  // ─────────────────────────────────────────
  // HISTORY HELPERS
  // ─────────────────────────────────────────

  List<Map<String, String>> _getMedicalHistoryQuestions(
      Map<String, dynamic> medicalHistory) {
    const questionMap = {
      'diabetes': 'Diabetes',
      'hypertension': 'Hypertension',
      'heartDisease': 'Heart Disease',
      'bleedingDisorders': 'Bleeding Disorders',
      'respiratoryDiseases': 'Respiratory Diseases',
      'kidneyDisease': 'Kidney Disease',
      'liverDisease': 'Liver Disease',
      'rheumaticFever': 'Rheumatic Fever',
      'allergies': 'Allergies',
      'asthma': 'Asthma',
      'pregnant': 'Pregnant',
      'breastFeeding': 'Breast Feeding',
    };
    final normalized = <String, String>{};
    questionMap.forEach(
        (k, v) => normalized[_normalizeScreeningKey(k)] = v);

    final result = <Map<String, String>>[];
    medicalHistory.forEach((key, value) {
      if (value == null) return;
      final nk = _normalizeScreeningKey(key);
      result.add({
        'question': questionMap[key] ?? normalized[nk] ?? key,
        'answer': _convertToYesNo(value),
      });
    });
    return result;
  }

  List<Map<String, String>> _getDentalHistoryQuestions(
      Map<String, dynamic> dentalHistory) {
    const questionMap = {
      'bleedingGums': 'Do you have bleeding gums?',
      'sensitiveTeeth': 'Do you have sensitive teeth?',
      'badBreath': 'Do you have bad breath?',
      'painfulTeeth': 'Do you have painful teeth?',
      'clickingSound': 'Do you have clicking sound in jaw joint?',
      'mouthUlcers': 'Do you have mouth ulcers?',
      'previousExtraction': 'Have you had previous tooth extraction?',
      'previousRCT': 'Have you had root canal treatment?',
      'dryMouth': 'Do you ever feel like you have a dry mouth?',
      'teethClenching': 'Do you clench your teeth?',
    };
    final normalized = <String, String>{};
    questionMap
        .forEach((k, v) => normalized[_normalizeScreeningKey(k)] = v);

    final result = <Map<String, String>>[];
    dentalHistory.forEach((key, value) {
      if (value == null) return;
      final nk = _normalizeScreeningKey(key);
      if (nk == 'other') return;
      result.add({
        'question': questionMap[key] ?? normalized[nk] ?? key,
        'answer': _convertToYesNo(value),
      });
    });
    return result;
  }

  // ─────────────────────────────────────────
  // PATIENT DETAILS PAGE
  // ─────────────────────────────────────────

  void _showPatientDetails(
      BuildContext context, Map<String, dynamic> patientExam) async {
    final patient = safeConvertMap(patientExam['patient']);
    final exam = safeConvertMap(patientExam['examination']);
    final doctor = safeConvertMap(patientExam['doctor']);

    // Lazy load full exam data if not already loaded
    Map<String, dynamic> fullExamData = {};
    if ((exam['examData'] == null ||
            (exam['examData'] as Map?)?.isEmpty == true) &&
        exam['EXAM_ID'] != null) {
      fullExamData = await _loadFullExam(exam['EXAM_ID'].toString());
    }

    final completeExamData = {
      ...exam,
      'examData': fullExamData['examData'] ?? exam['examData'] ?? {},
      'screening': fullExamData['screening'] ?? exam['screening'] ?? {},
      'dentalFormData':
          fullExamData['dentalFormData'] ?? exam['dentalFormData'] ?? {},
      'notes': fullExamData['notes'] ?? exam['notes'],
    };

    final examData = safeConvertMap(completeExamData['examData'] ?? {});
    final screeningData = safeConvertMap(completeExamData['screening'] ?? {});
    final dentalFormData =
        safeConvertMap(completeExamData['dentalFormData'] ?? {});

    final fullName = _getFullName(patient);
    final patientIdNumber =
        ((patient['idNumber'] ?? patient['IDNUMBER'])?.toString() ?? '').trim();
    final patientId =
        (patient['PATIENT_UID'] ?? patient['id'] ?? '').toString();
    final attachments = await _getAttachments(patientId);
    final examDate = exam['timestamp'] != null
        ? DateFormat('yyyy-MM-dd HH:mm')
            .format(DateTime.fromMillisecondsSinceEpoch(exam['timestamp']))
        : (exam['EXAM_DATE'] ?? _tr('unknown'));

    Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => Scaffold(
            appBar: AppBar(
              title: Text(_tr('examination_details')),
              backgroundColor: primaryColor,
              iconTheme: const IconThemeData(color: Colors.white),
            ),
            body: Directionality(
              textDirection: ui.TextDirection.ltr,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Read-Only Banner ──────────────────────
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                          color: Colors.orange[50],
                          border: Border.all(color: Colors.orange),
                          borderRadius: BorderRadius.circular(8)),
                      child: Row(children: [
                        Icon(Icons.visibility, color: Colors.orange[700]),
                        const SizedBox(width: 8),
                        Expanded(
                            child: Text(_tr('nurse_access'),
                                style: TextStyle(
                                    color: Colors.orange[800],
                                    fontWeight: FontWeight.bold))),
                      ]),
                    ),

                    // ── 1. Patient Information ────────────────
                    _buildDetailSection(
                        title: _tr('patient_information'),
                        children: [
                          _buildAllPatientImages(patient),
                          _buildPatientAttachments(attachments),
                          const SizedBox(height: 12),
                          _buildCopyableDetailItem(
                              context, 'ID Number', patientIdNumber),
                          _buildDetailItem(_tr('name'), fullName),
                          _buildDetailItem(_tr('age'),
                              _calculateAge(patient['birthDate'] ?? patient['BIRTHDATE'])),
                          _buildDetailItem(
                              _tr('gender'),
                              (patient['gender'] ?? patient['GENDER'] ?? _tr('unknown'))
                                  .toString()),
                          _buildDetailItem(
                              _tr('phone'),
                              (patient['phone'] ?? patient['PHONE'] ?? _tr('no_number'))
                                  .toString()),
                        ]),

                    // ── 2. Examination Information ────────────
                    _buildDetailSection(
                        title: _tr('examination_information'),
                        children: [
                          _buildDetailItem(
                              _tr('examining_doctor'),
                              (doctor['name'] ?? doctor['FULL_NAME'] ?? _tr('unknown'))
                                  .toString()),
                          _buildDetailItem(_tr('examination_date'), examDate.toString()),
                        ]),

                    // ── 3. Assigned Students ──────────────────
                    _buildAssignedStudentsCard(patientExam, context),

                    // ── 4. General Notes (Read-Only) ──────────
                    _buildGeneralNotesCard(
                      patientId: (patient['PATIENT_UID'] ?? patient['id'] ?? '')
                          .toString(),
                      context: context,
                    ),

                    // ── 5. Chief Complaint ────────────────────
                    if (screeningData.isNotEmpty)
                      _buildChiefComplaintCard(screeningData),

                    // ── 6. Medical History ────────────────────
                    if (screeningData.isNotEmpty)
                      _buildMedicalHistoryCard(screeningData),

                    // ── 7. Dental History ─────────────────────
                    if (screeningData.isNotEmpty)
                      _buildDentalHistorySection(screeningData),

                    // ── 8. Oral Health Assessment ─────────────
                    if (screeningData.isNotEmpty)
                      _buildOralHealthAssessmentSection(screeningData),

                    // ── 9. Clinical Examination ───────────────
                    if (examData.isNotEmpty)
                      _buildClinicalExaminationSection(examData),

                    // ── 10. Periodontal Chart ─────────────────
                    if (examData['periodontalChart'] is Map)
                      _buildPeriodontalChartTable(
                          examData['periodontalChart'] as Map<String, dynamic>),

                    // ── 11. Dental Form Data ──────────────────
                    if (dentalFormData.isNotEmpty)
                      _buildDentalFormDataTable(dentalFormData),

                    // ── 12. Dental Chart ──────────────────────
                    if (examData['dentalChart'] != null)
                      _buildDentalChartSection(
                          examData['dentalChart'], patient),

                    // ── 13. Prescriptions ─────────────────────
                    _buildPrescriptionsCard(patientExam, context),

                    // ── 14. Clinical Procedures ───────────────
                    _buildClinicalProceduresCard(patientExam, context),

                    // ── 15. X-ray Images ──────────────────────
                    _buildXrayImagesCard(patientExam, context),

                    // ── Fallback if no data at all ────────────
                    if (examData.isEmpty &&
                        screeningData.isEmpty &&
                        dentalFormData.isEmpty)
                      _buildDetailSection(
                          title: 'Examination Data',
                          children: [
                            Center(
                                child: Column(children: [
                              Icon(Icons.info_outline,
                                  size: 48, color: Colors.grey[400]),
                              const SizedBox(height: 8),
                              Text('No detailed examination data available',
                                  style: TextStyle(
                                      color: textSecondary,
                                      fontStyle: FontStyle.italic)),
                            ])),
                          ]),
                  ],
                ),
              ),
            ),
          ),
        ));
  }

  // ─────────────────────────────────────────
  // PAGINATION
  // ─────────────────────────────────────────

  Widget _buildPaginationControls() {
    if (_totalPages <= 1) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: borderColor))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.first_page),
            color: primaryColor,
            tooltip: 'First page',
            onPressed: _currentPage > 1 ? () => _goToPage(1) : null,
          ),
          IconButton(
            icon: const Icon(Icons.chevron_left),
            color: primaryColor,
            tooltip: 'Previous',
            onPressed:
                _currentPage > 1 ? () => _goToPage(_currentPage - 1) : null,
          ),
          ..._buildPageNumbers(),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            color: primaryColor,
            tooltip: 'Next',
            onPressed: _currentPage < _totalPages
                ? () => _goToPage(_currentPage + 1)
                : null,
          ),
          IconButton(
            icon: const Icon(Icons.last_page),
            color: primaryColor,
            tooltip: 'Last page',
            onPressed: _currentPage < _totalPages
                ? () => _goToPage(_totalPages)
                : null,
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPageNumbers() {
    final pages = <Widget>[];
    int start = (_currentPage - 2).clamp(1, _totalPages);
    int end = (start + 4).clamp(1, _totalPages);
    start = (end - 4).clamp(1, _totalPages);

    if (start > 1) {
      pages.add(_pageButton(1));
      if (start > 2) {
        pages.add(const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text('…', style: TextStyle(color: Colors.grey))));
      }
    }
    for (int i = start; i <= end; i++) {
      pages.add(_pageButton(i));
    }
    if (end < _totalPages) {
      if (end < _totalPages - 1) {
        pages.add(const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text('…', style: TextStyle(color: Colors.grey))));
      }
      pages.add(_pageButton(_totalPages));
    }
    return pages;
  }

  Widget _pageButton(int page) {
    final isActive = page == _currentPage;
    return GestureDetector(
      onTap: () => _goToPage(page),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: isActive ? primaryColor : Colors.transparent,
            border: Border.all(
                color: isActive ? primaryColor : Colors.grey.shade300),
            borderRadius: BorderRadius.circular(6)),
        child: Text('$page',
            style: TextStyle(
                color: isActive ? Colors.white : textPrimary,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                fontSize: 13)),
      ),
    );
  }

  Widget _buildResultsInfo() {
    if (_isLoading || _totalCount == 0) return const SizedBox.shrink();
    final isSearchMode = _allSearchResults != null;
    final start = ((_currentPage - 1) * _pageSize) + 1;
    final end =
        (start + _filteredExaminations.length - 1).clamp(0, _totalCount);
    final label = isSearchMode
        ? 'Found $_totalCount result(s) — showing $start–$end'
        : 'Showing $start–$end of $_totalCount examinations';
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(label,
          style: const TextStyle(fontSize: 12, color: textSecondary)),
    );
  }

  // ─────────────────────────────────────────
  // PATIENT LIST CARD
  // ─────────────────────────────────────────

  Widget _buildPatientCard(
      Map<String, dynamic> patientExam, BuildContext context) {
    final patient = safeConvertMap(patientExam['patient']);
    final exam = safeConvertMap(patientExam['examination']);
    final doctor = safeConvertMap(patientExam['doctor']);
    final fullName = _getFullName(patient);
    final phone = patient['phone'] ?? patient['PHONE'] ?? _tr('no_number');
    final age = _calculateAge(patient['birthDate'] ?? patient['BIRTHDATE']);
    final examDate = exam['timestamp'] != null
        ? DateFormat('yyyy-MM-dd HH:mm')
            .format(DateTime.fromMillisecondsSinceEpoch(exam['timestamp']))
        : _tr('unknown');

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 2,
      color: cardColor,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: borderColor)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showPatientDetails(context, patientExam),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(
                fullName.isNotEmpty ? fullName : _tr('unknown'),
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textPrimary),
              )),
              const Icon(Icons.arrow_forward_ios,
                  size: 16, color: textSecondary),
            ]),
            const SizedBox(height: 12),
            _buildInfoRow(Icons.person, '${_tr('age')}: $age'),
            _buildInfoRow(Icons.phone, '${_tr('phone')}: $phone'),
            _buildInfoRow(Icons.calendar_today,
                '${_tr('examination_date')}: $examDate'),
            _buildInfoRow(
                Icons.medical_services,
                '${_tr('examining_doctor')}: '
                '${doctor['name'] ?? doctor['FULL_NAME'] ?? _tr('unknown')}'),
          ]),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────
  // BODY
  // ─────────────────────────────────────────

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_hasError) {
      return Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(_tr('error_loading')),
        const SizedBox(height: 16),
        ElevatedButton(
            onPressed: () => _loadAllExaminationsDirect(page: 1),
            child: Text(_tr('retry'))),
      ]));
    }
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                textInputAction: TextInputAction.search,
                keyboardType: TextInputType.text,
                autocorrect: false,
                enableSuggestions: false,
                onSubmitted: (_) => _triggerSearch(),
                decoration: InputDecoration(
                  hintText: _tr('search_hint'),
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  suffixIcon: AnimatedBuilder(
                    animation: _searchController,
                    builder: (_, __) => _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              _triggerSearch();
                            })
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _triggerSearch,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('بحث', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildResultsInfo(),
            if (_totalPages > 1)
              Text('Page $_currentPage of $_totalPages',
                  style: const TextStyle(
                      fontSize: 12, color: textSecondary)),
          ],
        ),
      ),
      Expanded(
        child: _filteredExaminations.isEmpty
            ? Center(child: Text(_tr('no_patients')))
            : RefreshIndicator(
                onRefresh: () =>
                    _loadAllExaminationsDirect(page: _currentPage),
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _filteredExaminations.length,
                  itemBuilder: (context, index) =>
                      _buildPatientCard(_filteredExaminations[index], context),
                ),
              ),
      ),
      _buildPaginationControls(),
    ]);
  }

  // ─────────────────────────────────────────
  // MAIN BUILD
  // ─────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: ui.TextDirection.ltr,
      child: Localizations(
        locale: const Locale('en', 'US'),
        delegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          _EnglishOnlyDelegate(),
        ],
        child: Scaffold(
          appBar: AppBar(
            title: Text(_tr('examined_patients')),
            backgroundColor: primaryColor,
            iconTheme: const IconThemeData(color: Colors.white),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white),
                onPressed: () => _loadAllExaminationsDirect(page: 1),
              ),
            ],
          ),
          drawer: NurseSidebar(
            primaryColor: primaryColor,
            accentColor: const Color(0xFF4AB8D8),
            userName: _nurseName ?? 'Nurse',
            userImageUrl: _nurseImageUrl ?? '',
            onLogout: () async => logoutAndNavigateToLogin(context),
            parentContext: context,
            userRole: 'nurse',
            allowedFeatures: [],
          ),
          body: _buildBody(),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// GENERAL NOTES — READ-ONLY WIDGET
// (النيرس يشوف النوتات بس — ما يضيف ولا يعدل ولا يحذف)
// ─────────────────────────────────────────────

class _GeneralNotesSectionReadOnly extends StatefulWidget {
  final String patientId;
  final Future<List<Map<String, dynamic>>> Function(String) getNotes;
  final Color primaryColor;
  final Color cardColor;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;

  const _GeneralNotesSectionReadOnly({
    required this.patientId,
    required this.getNotes,
    required this.primaryColor,
    required this.cardColor,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
  });

  @override
  State<_GeneralNotesSectionReadOnly> createState() =>
      _GeneralNotesSectionReadOnlyState();
}

class _GeneralNotesSectionReadOnlyState
    extends State<_GeneralNotesSectionReadOnly> {
  List<Map<String, dynamic>> _notes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  Future<void> _loadNotes() async {
    setState(() => _isLoading = true);
    final notes = await widget.getNotes(widget.patientId);
    if (mounted) {
      setState(() {
        _notes = notes;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: widget.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: widget.borderColor)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header — no "Add Note" button for nurse
        Row(children: [
          Icon(Icons.sticky_note_2_outlined,
              color: widget.primaryColor, size: 22),
          const SizedBox(width: 8),
          Text('General Notes',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: widget.textPrimary)),
          if (_notes.isNotEmpty) ...[
            const SizedBox(width: 8),
            Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: widget.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12)),
                child: Text('${_notes.length}',
                    style: TextStyle(
                        fontSize: 12,
                        color: widget.primaryColor,
                        fontWeight: FontWeight.bold))),
          ],
          // Read-only badge
          const Spacer(),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
                color: Colors.orange[50],
                border: Border.all(color: Colors.orange.shade300),
                borderRadius: BorderRadius.circular(8)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.lock_outline, size: 13, color: Colors.orange[700]),
              const SizedBox(width: 4),
              Text('Read Only',
                  style: TextStyle(
                      fontSize: 11,
                      color: Colors.orange[700],
                      fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),

        if (_isLoading)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator()))
        else if (_notes.isEmpty)
          Center(
              child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Icon(Icons.notes, size: 48, color: Colors.grey[400]),
              const SizedBox(height: 8),
              Text('No notes yet',
                  style: TextStyle(
                      color: widget.textSecondary,
                      fontStyle: FontStyle.italic)),
            ]),
          ))
        else
          LayoutBuilder(builder: (_, constraints) {
            final w = constraints.maxWidth;
            final isSmall = w < 360;
            final isPhone = w < 600;

            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
                border: TableBorder.all(
                    color: widget.borderColor,
                    borderRadius: BorderRadius.circular(8)),
                columnWidths: isSmall
                    ? const {
                        0: FlexColumnWidth(1),
                        1: FlexColumnWidth(1.8),
                        2: FlexColumnWidth(0.7)
                      }
                    : isPhone
                        ? const {
                            0: FlexColumnWidth(0.9),
                            1: FlexColumnWidth(2),
                            2: FlexColumnWidth(0.8)
                          }
                        : const {
                            0: FlexColumnWidth(1),
                            1: FlexColumnWidth(2.5),
                            2: FlexColumnWidth(1)
                          },
                children: [
                  // Table header
                  TableRow(
                    decoration: BoxDecoration(
                        color: widget.primaryColor.withOpacity(0.08),
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(8))),
                    children: [
                      _headerCell('Doctor', isSmall ? 9 : isPhone ? 10 : 11),
                      _headerCell('Note', isSmall ? 9 : isPhone ? 10 : 11),
                      if (!isPhone) _headerCell('Date', 10),
                    ],
                  ),
                  // Table rows — no action column
                  ..._notes.map((note) {
                    return TableRow(children: [
                      _dataCell(Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text(
                              'د. ${note['doctor_name'] ?? ''}',
                              style: TextStyle(
                                  fontSize: isSmall ? 8 : isPhone ? 9 : 10,
                                  fontWeight: FontWeight.w600,
                                  color: widget.primaryColor),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis))),
                      _dataCell(Padding(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(note['note_text'] ?? '',
                                  style: TextStyle(
                                      fontSize:
                                          isSmall ? 8 : isPhone ? 9 : 10,
                                      color: widget.textPrimary,
                                      height: 1.2),
                                  maxLines: isSmall ? 2 : isPhone ? 2 : 3,
                                  overflow: TextOverflow.ellipsis),
                              if (isPhone &&
                                  (note['updated_at'] ?? '').isNotEmpty) ...[
                                const SizedBox(height: 1),
                                Text(note['updated_at'] ?? '',
                                    style: TextStyle(
                                        fontSize: 7,
                                        color: widget.textSecondary)),
                              ]
                            ]),
                      )),
                      if (!isPhone)
                        _dataCell(Padding(
                            padding: const EdgeInsets.all(6),
                            child: Text(note['updated_at'] ?? '',
                                style: TextStyle(
                                    fontSize: 9,
                                    color: widget.textSecondary),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis))),
                    ]);
                  }),
                ],
              ),
            );
          }),
      ]),
    );
  }

  Widget _headerCell(String text, [double fontSize = 12]) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Text(text,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: fontSize)));

  Widget _dataCell(Widget child) => TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle, child: child);
}