// ignore_for_file: deprecated_member_use, use_build_context_synchronously, avoid_types_as_parameter_names, duplicate_ignore, unused_field, unused_element, empty_catches

import '../doctor/dental_form_table_readonly.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:dcs/services/image_processing_service.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'dart:ui' as ui;
import '../utils/name_utils.dart';
import '../Student/student_sidebar.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:dcs/config/api_config.dart';
import '../auth_service.dart';
import 'package:dcs/utils/dental_helpers.dart';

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
    } catch (_) { return {}; }
  }
  return {};
}

Map<String, dynamic> _parseJsonField(dynamic raw) {
  if (raw == null) return {};
  if (raw is String && raw.isNotEmpty) {
    try { return safeConvertMap(json.decode(raw)); } catch (_) { return safeConvertMap(raw); }
  }
  if (raw is Map) return safeConvertMap(raw);
  return {};
}

class _EnglishOnlyDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _EnglishOnlyDelegate();
  @override bool isSupported(Locale locale) => locale.languageCode == 'en';
  @override Future<MaterialLocalizations> load(Locale locale) => DefaultMaterialLocalizations.load(const Locale('en', 'US'));
  @override bool shouldReload(_EnglishOnlyDelegate old) => false;
}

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

  Widget _buildToothBox(ToothDisease tooth, double boxSize, double fontSize) {
    final hasDisease = tooth.disease != null && tooth.disease!.trim().isNotEmpty;
    return SizedBox(width: boxSize, height: boxSize,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: hasDisease ? StudentExaminedPatientsPage.primaryColor : Colors.grey[200]!,
          border: Border.all(color: Colors.black12),
          borderRadius: BorderRadius.circular(6)),
        child: Text(tooth.number,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: fontSize),
            textAlign: TextAlign.center)));
  }

  Widget _buildDiseaseCell(String? disease, double boxSize, double fontSize) {
    return Padding(padding: const EdgeInsets.all(2.0),
      child: Container(
        width: boxSize, height: boxSize + 32,
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.0),
            border: Border.all(color: Colors.black26), borderRadius: BorderRadius.circular(6)),
        child: Center(child: (disease != null && disease.trim().isNotEmpty)
            ? Text(disease, style: TextStyle(color: Colors.red, fontSize: fontSize * 0.5, fontWeight: FontWeight.bold), textAlign: TextAlign.center)
            : null)));
  }

  Widget _buildRow(List<ToothDisease> teeth, bool isDiseaseRow, double boxSize, double fontSize) {
    final dividerIndex = isChildChart ? 5 : 8;
    return Row(mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(teeth.length + 1, (i) {
        if (i == dividerIndex) {
          return isDiseaseRow
              ? Container(width: 8, height: boxSize, margin: const EdgeInsets.symmetric(horizontal: 2), color: Colors.transparent)
              : Container(width: lineSpacing, height: 32, margin: const EdgeInsets.symmetric(horizontal: 2), color: Colors.black);
        }
        final idx = i > dividerIndex ? i - 1 : i;
        if (i > dividerIndex && i > teeth.length) return const SizedBox.shrink();
        if (i < dividerIndex || (i > dividerIndex && i <= teeth.length)) {
          return isDiseaseRow
              ? _buildDiseaseCell(teeth[idx].disease, boxSize, fontSize)
              : Padding(padding: const EdgeInsets.all(2.0), child: _buildToothBox(teeth[idx], boxSize, fontSize));
        }
        return const SizedBox.shrink();
      }));
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final boxSize = w < 350 ? 24.0 : w < 420 ? 28.0 : w < 500 ? 34.0 : w < 700 ? 48.0 : 80.0;
    final fontSize = w < 350 ? 12.0 : w < 420 ? 14.0 : w < 500 ? 16.0 : w < 700 ? 18.0 : 20.0;

    return Directionality(textDirection: ui.TextDirection.ltr,
      child: GestureDetector(onHorizontalDragStart: (_) {}, behavior: HitTestBehavior.opaque,
        child: SingleChildScrollView(scrollDirection: Axis.horizontal,
          child: Column(children: [
            _buildRow(upperTeeth, true, boxSize, fontSize),
            _buildRow(upperTeeth, false, boxSize, fontSize),
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              width: (boxSize * (isChildChart ? 5 : 8)) + (4.0 * (isChildChart ? 5 : 8)) + lineSpacing,
              height: 4, color: Colors.black26),
            _buildRow(lowerTeeth, false, boxSize, fontSize),
            _buildRow(lowerTeeth, true, boxSize, fontSize),
          ]))));
  }
}

// ─────────────────────────────────────────────
// PAGE WIDGET
// ─────────────────────────────────────────────

class StudentExaminedPatientsPage extends StatefulWidget {
  final String? studentName;
  final String? studentImageUrl;
  final String? currentUserId;
  final List<String>? userAllowedFeatures;

  static const Color primaryColor = Color(0xFF2A7A94);

  const StudentExaminedPatientsPage({
    super.key,
    this.studentName,
    this.studentImageUrl,
    this.currentUserId,
    this.userAllowedFeatures,
  });

  @override
  State<StudentExaminedPatientsPage> createState() => _StudentExaminedPatientsPageState();
}

class _StudentExaminedPatientsPageState extends State<StudentExaminedPatientsPage> {

  // ── API URLs ──────────────────────────────
  final String _baseApiUrl = ApiConfig.baseUrl;
  final String _studentExaminationsApi = '${ApiConfig.baseUrl}/API/student-examinations';
  final String _xrayImagesApi = '${ApiConfig.baseUrl}/API/xray-images/patient';
  final String _patientAssignmentsApi = '${ApiConfig.baseUrl}/API/patient_assignments';
  late final String _patientNotesApi;

  // ── Colors ────────────────────────────────
  static const Color primaryColor   = Color(0xFF2A7A94);
  static const Color cardColor      = Colors.white;
  static const Color textPrimary    = Color(0xFF333333);
  static const Color textSecondary  = Color(0xFF666666);
  static const Color borderColor    = Color(0xFFEEEEEE);

  // ── State ─────────────────────────────────
  List<Map<String, dynamic>> _examinedPatients = [];
  List<Map<String, dynamic>> _filteredExaminations = [];
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';

  String? _studentName;
  String? _studentImageUrl;
  String? _currentUserId;
  List<String>? _allowedFeatures;

  final TextEditingController _searchController = TextEditingController();

  // ── Translations ──────────────────────────
  static const Map<String, String> _t = {
    'examined_patients': 'My Assigned Patients',
    'name': 'Name', 'phone': 'Phone', 'age': 'Age',
    'no_patients': 'No assigned patients found',
    'error_loading': 'Error loading data', 'retry': 'Retry',
    'examination_date': 'Examination Date',
    'examining_doctor': 'Examining Doctor',
    'examination_details': 'Examination Details',
    'gender': 'Gender',
    'patient_information': 'Patient Information',
    'examination_information': 'Examination Information',
    'dental_chart': 'Dental Chart',
    'search_hint': 'Search by name or phone...',
    'years': 'years', 'months': 'months', 'days': 'days',
    'age_unknown': 'Age unknown', 'unknown': 'Unknown',
    'no_number': 'No number',
    'prescriptions': 'Prescriptions',
    'clinical_procedures': 'Clinical Procedures',
    'no_prescriptions': 'No prescriptions available',
    'no_clinical_procedures': 'No clinical procedures available',
    'xray_images': 'X-ray Images',
    'no_xray_images': 'No X-ray images available',
    'assigned_students': 'Assigned Students',
    'no_assigned_students': 'No students assigned',
    'copied_to_clipboard': 'Copied to Clipboard',
    'id_number': 'ID Number',
  };

  String _tr(String key) => _t[key] ?? key;

  // ─────────────────────────────────────────
  // LIFECYCLE
  // ─────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _initializeStudentInfo();
    _loadStudentExaminations();
    _searchController.addListener(_filterExaminations);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _initializeStudentInfo() {
    setState(() {
      _studentName    = widget.studentName;
      _studentImageUrl = widget.studentImageUrl;
      _currentUserId  = widget.currentUserId;
      _allowedFeatures = widget.userAllowedFeatures ?? ['examined_patients', 'add_patient', 'upload_xray'];
      _errorMessage   = '';
    });
    _patientNotesApi = '$_baseApiUrl/API/patient-notes';

    if (_currentUserId == null || _currentUserId!.isEmpty) {
      AuthService.getUserId().then((id) {
        if (id != null && id.isNotEmpty) {
          setState(() => _currentUserId = id);
          _loadStudentExaminations();
        }
      });
    }
  }

  // ─────────────────────────────────────────
  // DATA LOADING
  // ─────────────────────────────────────────

  Future<void> _loadStudentExaminations() async {
    setState(() { _isLoading = true; _hasError = false; _examinedPatients = []; });
    try {
      final userId = _currentUserId ?? await AuthService.getUserId();
      if (userId == null || userId.isEmpty) throw Exception('Student ID not available');

      final response = await http.get(
        Uri.parse('$_studentExaminationsApi/$userId'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        if (data.isEmpty) {
          setState(() { _isLoading = false; _examinedPatients = []; _filteredExaminations = []; });
          return;
        }
        final exams = data.map((e) => _processExam(e)).whereType<Map<String, dynamic>>().toList();
        setState(() { _examinedPatients = exams; _filteredExaminations = List.from(exams); _isLoading = false; });
      } else {
        throw Exception('Status ${response.statusCode}');
      }
    } catch (e) {
      setState(() { _isLoading = false; _hasError = true; _errorMessage = e.toString(); });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load data: $e'), backgroundColor: Colors.red));
    }
  }

  Map<String, dynamic>? _processExam(Map<String, dynamic> raw) {
    try {
      DateTime examDate;
      try { examDate = raw['EXAM_DATE'] is String ? DateTime.parse(raw['EXAM_DATE']) : DateTime.now(); }
      catch (_) { examDate = DateTime.now(); }

      final patient = safeConvertMap(raw['PATIENT_DATA'] ?? {});
      final doctor  = safeConvertMap(raw['DOCTOR_DATA']  ?? {});

      return {
        'exam_id': raw['EXAM_ID'],
        'patient': {
          ...patient,
          'id': patient['PATIENT_UID'] ?? raw['PATIENT_UID'],
          'firstName':       patient['FIRSTNAME']       ?? '',
          'fatherName':      patient['FATHERNAME']      ?? '',
          'grandfatherName': patient['GRANDFATHERNAME']  ?? '',
          'familyName':      patient['FAMILYNAME']       ?? '',
          'idNumber':        patient['IDNUMBER']         ?? '',
          'birthDate':       patient['BIRTHDATE']        ?? '',
          'gender':          patient['GENDER']           ?? '',
          'phone':           patient['PHONE']            ?? '',
          'idImage':  patient['IDIMAGE']?.toString(),
          'iqrar':    patient['IQRAR']?.toString(),
          'image':    patient['IMAGE']?.toString(),
          'IDIMAGE':  patient['IDIMAGE']?.toString(),
          'IQRAR':    patient['IQRAR']?.toString(),
          'IMAGE':    patient['IMAGE']?.toString(),
        },
        'examination': {
          'timestamp':      examDate.millisecondsSinceEpoch,
          'examData':       _parseJsonField(raw['EXAM_DATA']),
          'screening':      _parseJsonField(raw['SCREENING_DATA']),
          'dentalFormData': _parseJsonField(raw['DENTAL_FORM_DATA']),
          'notes':          raw['NOTES'],
          'DOCTOR_ID': raw['DOCTOR_ID'],
          'EXAM_ID':   raw['EXAM_ID'],
          'EXAM_DATE': raw['EXAM_DATE'],
          'STUDENT_ID': raw['STUDENT_ID'] ?? _currentUserId,
        },
        'doctor': {...doctor, 'name': doctor['FULL_NAME'] ?? doctor['name']},
      };
    } catch (_) { return null; }
  }

  Future<Map<String, dynamic>> _loadFullExam(String examId) async {
    try {
      final response = await http.get(Uri.parse('$_baseApiUrl/API/examination-full/$examId'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return {};
      final fullData = json.decode(response.body);
      return {
        'examData':       _parseJsonField(fullData['EXAM_DATA']       ?? fullData['exam_data']       ?? fullData['examData']),
        'screening':      _parseJsonField(fullData['SCREENING_DATA']  ?? fullData['screening_data']  ?? fullData['screening']),
        'dentalFormData': _parseJsonField(fullData['DENTAL_FORM_DATA'] ?? fullData['dental_form_data'] ?? fullData['dentalFormData']),
        'notes': fullData['NOTES'] ?? fullData['notes'],
      };
    } catch (_) { return {}; }
  }

  // ── API calls ─────────────────────────────

  Future<List<Map<String, dynamic>>> _getAssignedStudents(String? patientId) async {
    if (patientId == null || patientId.isEmpty) return [];
    try {
      final r = await http.get(Uri.parse('$_patientAssignmentsApi/$patientId'))
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return [];
      final data = json.decode(r.body);
      if (data is! List) return [];
      return data.whereType<Map>().map((m) => {
        'full_name':             extractFullName(Map<String, dynamic>.from(m)),
        'student_university_id': m['STUDENT_UNIVERSITY_ID']?.toString() ?? '',
        'assigned_date':         m['ASSIGNED_DATE']?.toString() ?? '',
      }).toList();
    } catch (_) { return []; }
  }

  Future<List<Map<String, dynamic>>> _getPrescriptions(String? patientId) async {
    if (patientId == null || patientId.isEmpty) return [];
    try {
      final r = await http.get(Uri.parse('$_baseApiUrl/API/prescriptions/patient/$patientId'))
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return [];
      final data = json.decode(r.body);
      if (data is! List) return [];
      return data.whereType<Map>().map((m) => {
        'medicine_name':     m['MEDICINE_NAME']    ?? '',
        'quantity':          m['QUANTITY']          ?? '',
        'usage_time':        m['USAGE_TIME']        ?? '',
        'doctor_name':       m['DOCTOR_NAME']       ?? '',
        'prescription_date': m['PRESCRIPTION_DATE'] ?? '',
      }).toList();
    } catch (_) { return []; }
  }

  Future<List<Map<String, dynamic>>> _getClinicalProcedures(String? patientId, String? idNumber) async {
    final id = patientId?.isNotEmpty == true ? patientId : idNumber;
    if (id == null || id.isEmpty) return [];
    try {
      final r = await http.get(Uri.parse('$_baseApiUrl/API/clinical_procedures/patient/$id'))
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return [];
      final data = json.decode(r.body);
      if (data is! List) return [];
      return data.whereType<Map>().map((m) => {
        'date_of_operation':    m['DATE_OF_OPERATION']    ?? '',
        'date_of_second_visit': m['DATE_OF_SECOND_VISIT'] ?? '',
        'type_of_operation':    m['TYPE_OF_OPERATION']    ?? '',
        'tooth_no':             m['TOOTH_NO']             ?? '',
        'clinic_name':          m['CLINIC_NAME']          ?? '',
        'student_name':         m['STUDENT_NAME']         ?? '',
        'supervisor_name':      m['SUPERVISOR_NAME']       ?? '',
      }).toList();
    } catch (_) { return []; }
  }

  Future<List<Map<String, dynamic>>> _getXrayImages(List<String> identifiers) async {
    for (final id in identifiers) {
      try {
        final r = await http.get(Uri.parse('$_xrayImagesApi/$id')).timeout(const Duration(seconds: 10));
        if (r.statusCode != 200) continue;
        final data = json.decode(r.body);
        final list = data is List ? data : (data is Map && data['data'] is List ? data['data'] as List : null);
        if (list == null) continue;

        dynamic pick(Map<String, dynamic> m, List<String> keys) {
          for (final k in keys) { if (m.containsKey(k)) return m[k]; }
          return null;
        }

        final images = list.whereType<Map>().map((item) {
          final m = Map<String, dynamic>.from(item);
          final url = (pick(m, ['IMAGE_URL', 'image_url']) ?? pick(m, ['CLOUDINARY_URL', 'cloudinary_url', 'url']))?.toString() ?? '';
          return {
            'image_url':   url,
            'student_name': (pick(m, ['STUDENT_NAME', 'student_name']) ?? 'Unknown').toString(),
            'xray_type':   (pick(m, ['XRAY_TYPE', 'xray_type']) ?? 'Unknown').toString(),
            'uploaded_at': (pick(m, ['UPLOADED_AT', 'uploaded_at', 'created_at']) ?? '').toString(),
          };
        }).where((img) => img['image_url']!.isNotEmpty && img['image_url']!.toLowerCase() != 'null').toList();
        if (images.isNotEmpty) return images;
      } catch (_) {}
    }
    return [];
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
      final r = await http.get(Uri.parse('$_patientNotesApi/$patientId')).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return [];
      final body = json.decode(r.body);
      final list = body is List ? body : (body['data'] is List ? body['data'] as List : []);
      return list.whereType<Map>().map((m) => {
        'note_id':     m['NOTE_ID']?.toString()     ?? '',
        'doctor_id':   m['DOCTOR_ID']?.toString()   ?? '',
        'doctor_name': m['DOCTOR_NAME']?.toString()  ?? '',
        'note_text':   m['NOTE_TEXT']?.toString()    ?? '',
        'created_at':  m['CREATED_AT']?.toString()   ?? '',
        'updated_at':  m['UPDATED_AT']?.toString()   ?? '',
      }).toList();
    } catch (_) { return []; }
  }

  // ─────────────────────────────────────────
  // HELPERS
  // ─────────────────────────────────────────

  String _getFullName(Map<String, dynamic> p) =>
      '${p['firstName'] ?? p['FIRSTNAME'] ?? ''} '
      '${p['fatherName'] ?? p['FATHERNAME'] ?? ''} '
      '${p['grandfatherName'] ?? p['GRANDFATHERNAME'] ?? ''} '
      '${p['familyName'] ?? p['FAMILYNAME'] ?? ''}'
          .trim().replaceAll(RegExp(r'\s+'), ' ');

  String _formatDate(String? s, {String fmt = 'yyyy-MM-dd HH:mm', String fallback = 'Not specified'}) {
    if (s == null || s.isEmpty) return fallback;
    try { return DateFormat(fmt).format(DateTime.parse(s)); } catch (_) { return s; }
  }

  String _calculateAge(dynamic bv) {
    DateTime? bd;
    if (bv is String)   bd = DateTime.tryParse(bv);
    else if (bv is int) bd = DateTime.fromMillisecondsSinceEpoch(bv);
    if (bd == null || bd.isAfter(DateTime.now())) return _tr('age_unknown');
    final diff = DateTime.now().difference(bd);
    final y = diff.inDays ~/ 365, m = (diff.inDays % 365) ~/ 30, d = (diff.inDays % 365) % 30;
    if (y > 0) return '$y ${_tr('years')}';
    if (m > 0) return '$m ${_tr('months')}';
    return '$d ${_tr('days')}';
  }

  bool _isChildPatient(Map<String, dynamic> patient) {
    final bv = patient['birthDate'] ?? patient['BIRTHDATE'];
    if (bv == null) return false;
    DateTime? bd;
    if (bv is String)   bd = DateTime.tryParse(bv);
    else if (bv is int) bd = DateTime.fromMillisecondsSinceEpoch(bv);
    if (bd == null) return false;
    return DateTime.now().difference(bd).inDays ~/ 365 <= 12;
  }

  bool _isTruthyValue(dynamic v) {
    if (v == null) return false;
    if (v is bool) return v;
    if (v is num) return v != 0;
    if (v is String) { final n = v.trim().toLowerCase(); return n == '1' || n == 'true' || n == 'yes'; }
    return false;
  }

  String _convertToYesNo(dynamic v) {
    if (v == null) return 'No';
    if (v is bool) return v ? 'Yes' : 'No';
    if (v is num) return v == 1 ? 'Yes' : 'No';
    if (v is String) {
      if (v.toLowerCase() == 'true' || v == '1') return 'Yes';
      if (v.toLowerCase() == 'false' || v == '0') return 'No';
      return v.isNotEmpty ? v : 'No';
    }
    return 'No';
  }

  String _safeToString(dynamic v) {
    if (v == null) return '';
    if (v is String) {
      final t = v.trim();
      if (t == '[object Object]' || t.toLowerCase() == 'null') return '';
      return t;
    }
    if (v is Map) {
      for (final key in ['text', 'value', 'notes']) {
        if (v.containsKey(key) && v[key] != null) return v[key].toString().trim();
      }
      return '';
    }
    if (v is List) return v.isEmpty ? '' : v.join(', ').trim();
    try {
      final s = v.toString().trim();
      if (s == '[object Object]' || s == '{}' || s.toLowerCase() == 'null') return '';
      return s;
    } catch (_) { return ''; }
  }

  String _safeString(dynamic v, {String defaultValue = ''}) {
    if (v == null) return defaultValue;
    final s = v.toString().trim();
    return s.isEmpty ? defaultValue : s;
  }

  String _normalizeKey(String key) => key.replaceAll(RegExp(r'[_\- ]'), '').toLowerCase();

  String _formatFieldName(String key) {
    final s = key.replaceAll('_', ' ').replaceAllMapped(
        RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .replaceAll(RegExp(r'\s+'), ' ').trim();
    return s.split(' ').map((w) {
      if (w.isEmpty || w == w.toUpperCase()) return w;
      return '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}';
    }).where((w) => w.isNotEmpty).join(' ');
  }

  bool _isValidImageUrl(dynamic v) {
    if (v == null) return false;
    final s = v.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null' || s.length < 10) return false;
    return s.startsWith('http://') || s.startsWith('https://') || s.contains('res.cloudinary.com');
  }

  List<String> _collectPatientIdentifiers(Map<String, dynamic> patient) {
    final ids = <String>{};
    void add(dynamic v) {
      if (v == null) return;
      final s = v.toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null') ids.add(s);
    }
    add(patient['PATIENT_UID'] ?? patient['id']); add(patient['patient_uid']);
    add(patient['idNumber'] ?? patient['IDNUMBER']); add(patient['PATIENT_ID_NUMBER']);
    add(patient['medicalRecordNo'] ?? patient['MEDICAL_RECORD_NO']);
    return ids.toList();
  }

  void _filterExaminations() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredExaminations = _examinedPatients.where((exam) {
        final p = exam['patient'] as Map<String, dynamic>;
        return _getFullName(p).toLowerCase().contains(query) ||
               (p['phone'] ?? p['PHONE'] ?? '').toString().toLowerCase().contains(query);
      }).toList();
    });
  }

  // ─────────────────────────────────────────
  // SHARED UI BUILDERS
  // ─────────────────────────────────────────

  Widget _buildDetailSection({required String title, required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor, borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textPrimary)),
        const SizedBox(height: 12),
        ...children,
      ]));
  }

  Widget _buildDetailItem(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: LayoutBuilder(builder: (_, c) {
      if (c.maxWidth < 360) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4), Text(value, softWrap: true)]);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 2, child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold))),
        Expanded(flex: 3, child: Text(value))]);
    }));

  Widget _buildCopyableDetailItem(BuildContext context, String label, String value) {
    final trimmed = value.trim();
    final hasValue = trimmed.isNotEmpty;
    return Padding(padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(flex: 2, child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold))),
        Expanded(flex: 3, child: Row(children: [
          Expanded(child: SelectableText(hasValue ? trimmed : _tr('no_number'), maxLines: 1,
              style: TextStyle(color: hasValue ? textPrimary : textSecondary))),
          IconButton(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            icon: Icon(Icons.copy, size: 18, color: hasValue ? primaryColor : Colors.grey),
            onPressed: hasValue ? () async {
              await Clipboard.setData(ClipboardData(text: trimmed));
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('$label ${_tr('copied_to_clipboard')}'),
                duration: const Duration(milliseconds: 1200)));
            } : null),
        ])),
      ]));
  }

  Widget _buildInfoRow(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [
      Icon(icon, size: 16, color: textSecondary), const SizedBox(width: 8),
      Expanded(child: Text(text, style: const TextStyle(color: textPrimary), softWrap: true))
    ]));

  Widget _buildEmptyState(IconData icon, String message) => Center(child: Column(children: [
    Icon(icon, size: 48, color: Colors.grey[400]), const SizedBox(height: 8),
    Text(message, style: TextStyle(color: textSecondary, fontStyle: FontStyle.italic))]));

  Widget _buildErrorSection(String message) => _buildDetailSection(title: 'Error', children: [
    Center(child: Column(children: [
      const Icon(Icons.error_outline, size: 48, color: Colors.red), const SizedBox(height: 8),
      Text(message, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
      const SizedBox(height: 16),
      ElevatedButton(onPressed: _loadStudentExaminations, child: Text(_tr('retry'))),
    ]))]);

  Widget _buildInfoBox(String text) => Container(
    width: double.infinity, padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.grey[300]!)),
    child: Text(text, style: const TextStyle(fontSize: 13, color: Color(0xFF333333))));

  Widget _buildBulletList(List<String> items) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: items.map((item) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        const Text('• ', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        Expanded(child: Text(item, style: const TextStyle(fontSize: 13, color: Color(0xFF333333)))),
      ]))).toList());

  Widget _buildSectionLabel(String title) => Text(title,
      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: primaryColor));

  // ─────────────────────────────────────────
  // NETWORK IMAGE
  // ─────────────────────────────────────────

  Widget _buildNetworkImage(String url) => Image.network(url,
    fit: BoxFit.cover, width: double.infinity, height: double.infinity,
    headers: const {'Accept': 'image/*'},
    loadingBuilder: (_, child, p) => p == null ? child : Center(child: CircularProgressIndicator(
      value: p.expectedTotalBytes != null ? p.cumulativeBytesLoaded / p.expectedTotalBytes! : null)),
    errorBuilder: (_, __, ___) => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.error_outline, size: 30, color: Colors.red[300]), const SizedBox(height: 4),
      Text('Load Failed', style: TextStyle(fontSize: 10, color: Colors.red[400]))])));

  /// عرض صورة من السيرفر مع تحويل HEIC إلى JPG إذا لزم الأمر
  /// يستخدم ImageProcessingService لتحويل الصور القديمة المرفوعة بصيغة HEIC
  Widget _buildConvertedNetworkImage(String url) {
    return FutureBuilder<Uint8List>(
      future: _loadAndConvertImage(url),
      builder: (context, snapshot) {
        // قيد التحميل
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
            ),
          );
        }

        // خطأ في التحميل
        if (snapshot.hasError) {
          debugPrint('❌ خطأ في تحميل الصورة: ${snapshot.error}');
          // عاد للطريقة الأصلية إذا فشل التحويل
          return _buildNetworkImage(url);
        }

        // الصورة جاهزة
        if (snapshot.hasData) {
          return Image.memory(
            snapshot.data!,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          );
        }

        return Center(
          child: Icon(Icons.image_not_supported, color: Colors.grey),
        );
      },
    );
  }

  /// تحميل وتحويل الصورة من السيرفر
  Future<Uint8List> _loadAndConvertImage(String imageUrl) async {
    try {
      if (imageUrl.isEmpty) {
        throw ImageProcessingException('رابط الصورة فارغ');
      }

      debugPrint('🔄 تحميل الصورة من: $imageUrl');

      // تحميل الصورة من السيرفر
      final response = await http.get(Uri.parse(imageUrl)).timeout(
        const Duration(seconds: 20),
        onTimeout: () => throw Exception('انتهت مهلة تحميل الصورة'),
      );

      if (response.statusCode != 200) {
        throw Exception('فشل تحميل الصورة (${response.statusCode})');
      }

      debugPrint('✅ تم تحميل الصورة: ${response.bodyBytes.length} bytes');

      // معالجة الصورة (تحويل HEIC إذا لزم)
      final convertedBytes = await ImageProcessingService.processRawImageBytes(
        response.bodyBytes,
        quality: 'high',
        imageName: imageUrl.split('/').last, // استخرج الاسم من URL
      );

      debugPrint('✅ تم تحويل الصورة: ${convertedBytes.length} bytes');
      return convertedBytes;
    } catch (e) {
      debugPrint('❌ خطأ في معالجة الصورة: $e');
      rethrow;
    }
  }

  void _showImageDialog(BuildContext context, String url, String title) {
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No image available')));
      return;
    }
    Navigator.push(
      context,
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black87,
        pageBuilder: (_, __, ___) =>
            _ImageViewerPage(imageUrl: url, title: title),
      ),
    );
  }

  // ─────────────────────────────────────────
  // PATIENT IMAGES
  // ─────────────────────────────────────────

  Widget _buildAllPatientImages(Map<String, dynamic> patient) {
    final images = <Map<String, String>>[];
    for (final entry in [['IDIMAGE', 'idImage', 'ID Card'], ['IQRAR', 'iqrar', 'Iqrar Document']]) {
      final url = patient[entry[0]] ?? patient[entry[1]];
      if (_isValidImageUrl(url)) images.add({'title': entry[2], 'url': url.toString()});
    }
    if (images.isEmpty) return const SizedBox();

    return Column(children: [
      Text('Patient Documents', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryColor)),
      const SizedBox(height: 16),
      Wrap(spacing: 16, runSpacing: 16, children: images.map((img) => Column(children: [
        GestureDetector(
          onTap: () => _showImageDialog(context, img['url']!, img['title']!),
          child: Container(width: 120, height: 100,
            decoration: BoxDecoration(border: Border.all(color: primaryColor), borderRadius: BorderRadius.circular(8)),
            // استخدام الدالة الجديدة لتحويل HEIC
            child: ClipRRect(borderRadius: BorderRadius.circular(8), child: _buildConvertedNetworkImage(img['url']!)))),
        const SizedBox(height: 4),
        Text(img['title']!, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: primaryColor)),
      ])).toList()),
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
                            child: _buildConvertedNetworkImage(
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

  // ─────────────────────────────────────────
  // CARDS (FutureBuilder sections)
  // ─────────────────────────────────────────

  Widget _buildAssignedStudentsCard(Map<String, dynamic> patientExam, BuildContext context) {
    final patientId = safeConvertMap(patientExam['patient'])['PATIENT_UID']?.toString() ??
                      safeConvertMap(patientExam['patient'])['id']?.toString();
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _getAssignedStudents(patientId),
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final students = snap.data ?? [];
        if (students.isEmpty) return _buildDetailSection(
          title: _tr('assigned_students'),
          children: [_buildEmptyState(Icons.school, _tr('no_assigned_students'))]);

        return _buildDetailSection(title: '${_tr('assigned_students')} (${students.length})', children: [
          LayoutBuilder(builder: (_, c) {
            final table = DataTable(columnSpacing: 16, horizontalMargin: 8, dataRowMaxHeight: 60, headingRowHeight: 50,
              columns: const [
                DataColumn(label: Text('Student Name',    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('University ID',   style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('Assignment Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
              ],
              rows: students.map((s) {
                final name = _safeString(s['full_name'] ?? '');
                return DataRow(cells: [
                  DataCell(Text(name.isNotEmpty ? name : 'Unknown',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: primaryColor))),
                  DataCell(Text(_safeString(s['student_university_id'] ?? '', defaultValue: 'N/A'),
                      style: const TextStyle(fontSize: 12))),
                  DataCell(Text(_formatDate(s['assigned_date']), style: const TextStyle(fontSize: 12))),
                ]);
              }).toList());
            return table;
          })]);
      });
  }

  Widget _buildXrayImagesCard(Map<String, dynamic> patientExam, BuildContext context) {
    final identifiers = _collectPatientIdentifiers(safeConvertMap(patientExam['patient']));
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _getXrayImages(identifiers),
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final images = snap.data ?? [];
        if (images.isEmpty) return _buildDetailSection(
          title: _tr('xray_images'),
          children: [_buildEmptyState(Icons.photo_library, _tr('no_xray_images'))]);

        return _buildDetailSection(title: '${_tr('xray_images')} (${images.length})', children: [
          LayoutBuilder(builder: (_, c) {
            final w = c.maxWidth;
            final maxCard = w < 600 ? w : w >= 1200 ? 260.0 : w >= 900 ? 240.0 : 220.0;
            return GridView.builder(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: maxCard.clamp(180.0, 320.0),
                crossAxisSpacing: 8, mainAxisSpacing: 8, childAspectRatio: w < 600 ? 0.7 : 0.85),
              itemCount: images.length,
              itemBuilder: (_, i) {
                final img = images[i];
                final url = img['image_url'] ?? '';
                return Card(elevation: 2, child: InkWell(
                  onTap: () => _showImageDialog(context, url, img['xray_type'] ?? ''),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: Container(
                      decoration: BoxDecoration(color: Colors.grey[100],
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
                      child: url.isEmpty ? Center(child: Icon(Icons.broken_image, size: 40, color: Colors.grey[400]))
                          : _buildNetworkImage(url))),
                    Padding(padding: const EdgeInsets.all(8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(img['xray_type'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Text(_formatDate(img['uploaded_at']),
                          style: TextStyle(fontSize: 10, color: Colors.teal[700], fontWeight: FontWeight.w600),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ])),
                  ])));
              });
          })]);
      });
  }

  Widget _buildPrescriptionsCard(Map<String, dynamic> patientExam, BuildContext context) {
    final patientId = safeConvertMap(patientExam['patient'])['PATIENT_UID']?.toString() ??
                      safeConvertMap(patientExam['patient'])['id']?.toString();
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _getPrescriptions(patientId),
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final rxs = snap.data ?? [];
        if (rxs.isEmpty) return _buildDetailSection(
          title: _tr('prescriptions'),
          children: [_buildEmptyState(Icons.medication, _tr('no_prescriptions'))]);

        return _buildDetailSection(title: '${_tr('prescriptions')} (${rxs.length})', children: [
          LayoutBuilder(builder: (_, c) {
            final table = DataTable(columnSpacing: 16, horizontalMargin: 8, dataRowMaxHeight: 60, headingRowHeight: 50,
              columns: const [
                DataColumn(label: Text('Medicine',  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('Quantity',  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('Usage',     style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('Doctor',    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('Date',      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
              ],
              rows: rxs.map((rx) => DataRow(cells: [
                DataCell(Text(rx['medicine_name'] ?? '', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: primaryColor))),
                DataCell(Text(rx['quantity']?.toString() ?? '', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
                DataCell(Text(rx['usage_time'] ?? '', style: const TextStyle(fontSize: 12))),
                DataCell(Text('د. ${rx['doctor_name'] ?? ''}', style: const TextStyle(fontSize: 12))),
                DataCell(Text(_formatDate(rx['prescription_date'], fmt: 'yyyy-MM-dd'), style: const TextStyle(fontSize: 12))),
              ])).toList());
            return table;
          })]);
      });
  }

  Widget _buildClinicalProceduresCard(Map<String, dynamic> patientExam, BuildContext context) {
    final patient = safeConvertMap(patientExam['patient']);
    final patientId  = patient['PATIENT_UID']?.toString() ?? patient['id']?.toString();
    final idNumber   = patient['idNumber']?.toString() ?? patient['IDNUMBER']?.toString();
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _getClinicalProcedures(patientId, idNumber),
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final procs = snap.data ?? [];
        if (procs.isEmpty) return _buildDetailSection(
          title: _tr('clinical_procedures'),
          children: [_buildEmptyState(Icons.medical_services, _tr('no_clinical_procedures'))]);

        return _buildDetailSection(title: '${_tr('clinical_procedures')} (${procs.length})', children: [
          LayoutBuilder(builder: (_, c) {
            final table = DataTable(columnSpacing: 16, horizontalMargin: 8, dataRowMaxHeight: 60, headingRowHeight: 50,
              columns: const [
                DataColumn(label: Text('Date',       style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('Next Visit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('Procedure',  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('Tooth',      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('Clinic',     style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('Student',    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                DataColumn(label: Text('Supervisor', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
              ],
              rows: procs.map((p) => DataRow(cells: [
                DataCell(Text(_formatDate(p['date_of_operation'],    fmt: 'yyyy-MM-dd'), style: const TextStyle(fontSize: 12))),
                DataCell(Text(_formatDate(p['date_of_second_visit'], fmt: 'yyyy-MM-dd'), style: const TextStyle(fontSize: 12))),
                DataCell(Text(p['type_of_operation'] ?? '', style: TextStyle(fontSize: 12, color: primaryColor, fontWeight: FontWeight.w500))),
                DataCell(Text(p['tooth_no']    ?? '', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
                DataCell(Text(p['clinic_name'] ?? '', style: const TextStyle(fontSize: 12))),
                DataCell(Text(p['student_name']    ?? '', style: const TextStyle(fontSize: 12))),
                DataCell(Text(p['supervisor_name'] ?? '', style: const TextStyle(fontSize: 12))),
              ])).toList());
            return table;
          })]);
      });
  }

  Widget _buildGeneralNotesCard({required String patientId, required BuildContext context}) {
    return _GeneralNotesSectionReadOnly(
      patientId: patientId, currentUserId: _currentUserId ?? '',
      getNotes: _getNotes, primaryColor: primaryColor, cardColor: cardColor,
      borderColor: borderColor, textPrimary: textPrimary, textSecondary: textSecondary);
  }

  // ─────────────────────────────────────────
  // SCREENING SECTIONS
  // ─────────────────────────────────────────

  Widget _buildChiefComplaintCard(Map<String, dynamic> sd) {
    final cc = sd['chiefComplaint']?.toString();
    if (cc == null || cc.isEmpty) return const SizedBox();
    return Card(elevation: 2, margin: const EdgeInsets.only(bottom: 16), child: Padding(
      padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('B. Chief Complaint', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor)),
        const SizedBox(height: 12),
        Text(cc, style: TextStyle(fontSize: 14, color: Colors.blue[700])),
      ])));
  }

  Widget _buildMedicalHistoryTable(Map<String, dynamic> sd) {
    final mh = safeConvertMap(sd['medicalHistory'] ?? {});
    final questions = _getMedicalHistoryQuestions(mh);
    if (questions.isEmpty) return const SizedBox();

    final healthProblems = _extractList(sd['healthProblems'] ?? sd['HEALTH_PROBLEMS']);
    final medications    = _extractList(sd['medications']    ?? sd['MEDICATIONS']);
    final posExp  = (sd['positiveAnswersExplanation'] ?? '').toString().trim();
    final medBefore = sd['medicationRequiredBeforeDental'] ?? sd['medicinrequiredbefore'] ?? false;
    final smoke   = sd['smokeOrTobacco'] ?? sd['smokeortobacco'] ?? false;
    final skind   = (sd['smokeKind']      ?? '').toString().trim();
    final sfreq   = (sd['smokeFrequency'] ?? '').toString().trim();

    return Card(elevation: 2, margin: const EdgeInsets.only(bottom: 16), child: Padding(
      padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('C. Medical History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor)),
        const SizedBox(height: 12),
        DataTable(
          columnSpacing: 20, horizontalMargin: 0,
          columns: const [
            DataColumn(label: Text('Condition', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Status',    style: TextStyle(fontWeight: FontWeight.bold))),
          ],
          rows: questions.map((q) => DataRow(cells: [
            DataCell(Text(q['question']!, style: const TextStyle(fontWeight: FontWeight.w500))),
            DataCell(Text(q['answer']!, style: TextStyle(
              color: q['answer'] == 'Yes' ? Colors.green : Colors.red, fontWeight: FontWeight.bold))),
          ])).toList()),
        if (healthProblems.isNotEmpty) ...[const SizedBox(height: 16), const Divider(), const SizedBox(height: 12),
          _buildSectionLabel('Health Problems'), const SizedBox(height: 8),
          Container(width: double.infinity, padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(4), border: Border.all(color: Colors.grey[300]!)),
            child: _buildBulletList(healthProblems))],
        if (posExp.isNotEmpty) ...[const SizedBox(height: 16), const Divider(), const SizedBox(height: 12),
          _buildSectionLabel('Explanation of Positive Answers'), const SizedBox(height: 8), _buildInfoBox(posExp)],
        if (medications.isNotEmpty) ...[const SizedBox(height: 16), const Divider(), const SizedBox(height: 12),
          _buildSectionLabel('Current Medications'), const SizedBox(height: 8),
          Container(width: double.infinity, padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(4), border: Border.all(color: Colors.grey[300]!)),
            child: _buildBulletList(medications))],
        const SizedBox(height: 16), const Divider(), const SizedBox(height: 12),
        _buildSectionLabel('Medication Before Dental'), const SizedBox(height: 8), _buildInfoBox(_convertToYesNo(medBefore)),
        const SizedBox(height: 16), const Divider(), const SizedBox(height: 12),
        _buildSectionLabel('Smoke or Tobacco'), const SizedBox(height: 8), _buildInfoBox(_convertToYesNo(smoke)),
        if (_isTruthyValue(smoke)) ...[
          const SizedBox(height: 16), const Divider(), const SizedBox(height: 12),
          if (skind.isNotEmpty) ...[_buildSectionLabel('Type'), const SizedBox(height: 6), _buildInfoBox(skind), const SizedBox(height: 12)],
          if (sfreq.isNotEmpty) ...[_buildSectionLabel('Frequency'), const SizedBox(height: 6), _buildInfoBox(sfreq)],
        ],
      ])));
  }

  Widget _buildDentalHistorySection(Map<String, dynamic> sd) {
    final dh = safeConvertMap(sd['dentalHistory'] ?? {});
    final questions = _getDentalHistoryQuestions(dh);
    if (questions.isEmpty) return const SizedBox();
    return Card(elevation: 2, margin: const EdgeInsets.only(bottom: 16), child: Padding(
      padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('D. Dental History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor)),
        const SizedBox(height: 12),
        DataTable(
          columnSpacing: 20, horizontalMargin: 0,
          columns: const [
            DataColumn(label: Text('Question', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Answer',   style: TextStyle(fontWeight: FontWeight.bold))),
          ],
          rows: questions.map((q) => DataRow(cells: [
            DataCell(Text(q['question']!, style: const TextStyle(fontWeight: FontWeight.w500))),
            DataCell(Text(q['answer']!, style: TextStyle(
              color: q['answer'] == 'Yes' ? Colors.green : Colors.red, fontWeight: FontWeight.bold))),
          ])).toList()),
      ])));
  }

  Widget _buildOralHealthAssessmentSection(Map<String, dynamic> sd) {
    final categories = _parseCategoriesList(sd['categories']);
    final totalScore = sd['totalScore'];
    final advice = (sd['preventiveAdvice'] ?? '').toString().trim();
    if (categories.isEmpty && totalScore == null && advice.isEmpty) return const SizedBox();

    return Card(elevation: 2, margin: const EdgeInsets.only(bottom: 16), child: Padding(
      padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('E. Oral Health Assessment', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor)),
        const SizedBox(height: 12),
        ...categories.map((cat) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(child: Text(cat['name']!, style: const TextStyle(fontSize: 13))),
            Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: primaryColor.withOpacity(0.3))),
              child: Text('Score: ${cat['score']}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
          ]))),
        if (totalScore != null) ...[const SizedBox(height: 12), const Divider(), const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Total Score', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(color: primaryColor.withOpacity(0.15), borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: primaryColor, width: 1.5)),
              child: Text(totalScore.toString(),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF2A7A94)))),
          ])],
        if (advice.isNotEmpty) ...[const SizedBox(height: 12), const Divider(), const SizedBox(height: 8),
          _buildSectionLabel('Preventive Advice'), const SizedBox(height: 8), _buildInfoBox(advice)],
      ])));
  }

  // Unified clinical examination
  static const Map<String, Map<String, String>> _examSections = {
    'extraoral':  {'patientProfile': 'Patient Profile', 'tmj': 'TMJ', 'lymphNode': 'Lymph Node', 'lipCompetency': 'Lip Competency', 'facialSymmetry': 'Facial Symmetry'},
    'intraoral':  {'incisalClassification': 'Incisal Classification', 'overjet': 'Overjet', 'overbite': 'Overbite', 'crossbite': 'Crossbite', 'openBite': 'Open Bite'},
    'softTissue': {'hardPalate': 'Hard Palate', 'buccalMucosa': 'Buccal Mucosa', 'floorOfMouth': 'Floor of Mouth', 'edentulousRidge': 'Edentulous Ridge', 'tongue': 'Tongue'},
  };
  static const Map<String, String> _examSectionTitles = {
    'extraoral': 'Extraoral Examination', 'intraoral': 'Intraoral Examination', 'softTissue': 'Soft Tissue Examination',
  };

  Widget _buildClinicalExaminationSection(Map<String, dynamic> examData) {
    final sections = <Widget>[];
    _examSections.forEach((key, fields) {
      final data = <String, dynamic>{};
      fields.forEach((fk, label) { if (examData[fk] != null) data[label] = examData[fk]; });
      if (data.isEmpty) return;
      if (sections.isNotEmpty) sections.add(const SizedBox(height: 16));
      sections.add(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_examSectionTitles[key]!, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: primaryColor)),
        const SizedBox(height: 12),
        ...data.entries.map((e) => Padding(padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(flex: 2, child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600))),
            Expanded(flex: 3, child: Text(e.value?.toString() ?? 'N/A')),
          ]))),
      ]));
    });
    if (sections.isEmpty) return const SizedBox();
    return Card(elevation: 2, margin: const EdgeInsets.only(bottom: 16), child: Padding(
      padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('F. Clinical Examination', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor)),
        const SizedBox(height: 16), ...sections,
      ])));
  }

  Widget _buildPeriodontalChartTable(Map<String, dynamic> pc) {
    if (pc.isEmpty) return const SizedBox();
    final risk = pc['periodontalRisk'];
    final entries = pc.entries.where((e) => e.key != 'periodontalRisk').toList();
    return Card(elevation: 2, margin: const EdgeInsets.only(bottom: 16), child: Padding(
      padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Periodontal Chart (BPE)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        DataTable(
          columnSpacing: 20, horizontalMargin: 0,
          columns: const [
            DataColumn(label: Text('Area',  style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Score', style: TextStyle(fontWeight: FontWeight.bold))),
          ],
          rows: [
            ...entries.map((e) {
              final score = e.value?.toString() ?? '0';
              final color = {'0': Colors.green, '1': Colors.blue, '2': Colors.orange, '3': Colors.orangeAccent, '4': Colors.red}[score] ?? Colors.grey;
              return DataRow(cells: [DataCell(Text(e.key)), DataCell(Text(score, style: TextStyle(fontWeight: FontWeight.bold, color: color)))]);
            }),
            if (risk != null) DataRow(cells: [
              const DataCell(Text('Periodontal Risk', style: TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(risk.toString(), style: const TextStyle(fontWeight: FontWeight.bold))),
            ]),
          ]),
      ])));
  }

  Widget _buildDentalFormDataTable(Map<String, dynamic> dfd) {
    if (dfd.isEmpty) return const SizedBox();
    final fieldMap = <String, String>{
      'asa1': 'asa1', 'asa2': 'asa2', 'surgery4': 'surgery4', 'cons4': 'cons4',
      'ortho4': 'ortho4', 'peado4': 'peado4', 'prostho4': 'prostho4', 'endo4': 'endo4',
      'perio4': 'perio4', 'surgery5': 'surgery5', 'cons5': 'cons5', 'ortho5': 'ortho5',
      'peado5': 'peado5', 'prostho5': 'prostho5', 'endo5': 'endo5', 'perio5': 'perio5',
      'simple': 'simple', 'complex': 'complex',
    };
    final result = <String, bool>{};
    dfd.forEach((k, v) {
      final lower = k.toLowerCase();
      if (fieldMap.containsKey(lower)) result[fieldMap[lower]!] = _convertToBool(v);
    });
    if (result.isEmpty) return const SizedBox();
    return Card(elevation: 2, margin: const EdgeInsets.only(bottom: 16), child: Padding(
      padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Dental Form Data', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryColor)),
        const SizedBox(height: 12), DentalFormTableReadOnly(data: result),
      ])));
  }

  bool _convertToBool(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v == 1;
    if (v is String) return v.toLowerCase() == 'true' || v == '1';
    return false;
  }

  Widget _buildDentalChartSection(Map<String, dynamic> dc, Map<String, dynamic> patient) {
    final conditions = flattenTeethConditions(dc['teethConditions']);
    final notes = _safeToString(dc['notes']);
    final isChild = _isChildPatient(patient);

    final upperAdult = [...List.generate(8, (i) => '1${8 - i}'), ...List.generate(8, (i) => '2${i + 1}')];
    final lowerAdult = [...List.generate(8, (i) => '4${8 - i}'), ...List.generate(8, (i) => '3${i + 1}')];
    final upperChild = ['55','54','53','52','51','61','62','63','64','65'];
    final lowerChild = ['85','84','83','82','81','71','72','73','74','75'];

    ToothDisease td(String n) => ToothDisease(number: n, disease: conditions[n]);

    return _buildDetailSection(title: _tr('dental_chart'), children: [
      Container(padding: const EdgeInsets.all(8), margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(color: Colors.green[50], borderRadius: BorderRadius.circular(8)),
        child: Row(children: [Icon(Icons.people, color: Colors.green[700], size: 16), const SizedBox(width: 8),
          Expanded(child: Text('Adult Dental Chart (Permanent Teeth)',
              style: TextStyle(color: Colors.green[700], fontSize: 12)))])),
      RepaintBoundary(child: DentalChartWidget(upperTeeth: upperAdult.map(td).toList(), lowerTeeth: lowerAdult.map(td).toList())),
      if (isChild) ...[
        const SizedBox(height: 20),
        Container(padding: const EdgeInsets.all(8), margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(8)),
          child: Row(children: [Icon(Icons.child_care, color: Colors.blue[700], size: 16), const SizedBox(width: 8),
            Expanded(child: Text('Child Dental Chart (Primary Teeth)',
                style: TextStyle(color: Colors.blue[700], fontSize: 12)))])),
        RepaintBoundary(child: DentalChartWidget(upperTeeth: upperChild.map(td).toList(), lowerTeeth: lowerChild.map(td).toList(), isChildChart: true)),
      ],
      if (notes.isNotEmpty) ...[
        const SizedBox(height: 16),
        Container(padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.amber[50], border: Border.all(color: Colors.amber[200]!), borderRadius: BorderRadius.circular(8)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Icon(Icons.note, color: Colors.amber[700], size: 18), const SizedBox(width: 8),
              Text('Dental Chart Notes:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber[900], fontSize: 13))]),
            const SizedBox(height: 8),
            Text(notes, style: const TextStyle(height: 1.5, fontSize: 13)),
          ])),
      ],
    ]);
  }

  // ─────────────────────────────────────────
  // DATA HELPERS
  // ─────────────────────────────────────────

  List<String> _extractList(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    if (raw is Map) {
      final result = <String>[];
      Map<String, dynamic>.from(raw).forEach((k, v) {
        if (v is List) result.addAll(v.map((e) => e.toString().trim()).where((e) => e.isNotEmpty));
        else if (v is Map) { Map<String, dynamic>.from(v).forEach((dk, dv) { if (_isTruthyValue(dv)) result.add(dk.toString().trim()); }); }
        else if (_isTruthyValue(v)) result.add(k.toString().trim());
      });
      return result.where((e) => e.isNotEmpty).toList();
    }
    if (raw is String) {
      if (raw.trim().isEmpty) return [];
      try { return _extractList(json.decode(raw)); } catch (_) {}
      return raw.replaceAll('[', '').replaceAll(']', '').split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    }
    return [];
  }

  List<Map<String, String>> _parseCategoriesList(dynamic raw) {
    List items = [];
    if (raw is List) items = raw;
    else if (raw is String) { try { final p = json.decode(raw); if (p is List) items = p; } catch (_) {} }
    return items.whereType<Map>().where((m) => m['name'] != null)
        .map((m) => {'name': m['name'].toString(), 'score': m['score']?.toString() ?? '0'}).toList();
  }

  List<Map<String, String>> _getDentalHistoryQuestions(Map<String, dynamic> dh) {
    final qMap = <String, String>{
      'bleedingGums': 'Do you have bleeding gums?', 'sensitiveTeeth': 'Do you have sensitive teeth?',
      'badBreath': 'Do you have bad breath?', 'painfulTeeth': 'Do you have painful teeth?',
      'clickingSound': 'Do you have clicking sound in jaw joint?', 'mouthUlcers': 'Do you have mouth ulcers?',
      'previousExtraction': 'Have you had previous tooth extraction?', 'previousRCT': 'Have you had root canal treatment?',
      'previousDentures': 'Do you have dentures?', 'previousCrowns': 'Do you have crowns?',
      'previousFillings': 'Do you have fillings?', 'orthodonticTreatment': 'Have you had orthodontic treatment?',
      'dryMouth': 'Do you ever feel like you have a dry mouth?',
      'localAnestheticReaction': 'Have you ever had an unusual reaction to local anesthetic?',
      'teethClenching': 'Do you clench your teeth?', 'other': 'Other dental issues?',
    };
    final normalizedQ = <String, String>{};
    qMap.forEach((k, v) { normalizedQ[_normalizeKey(k)] = v; });

    final result = <Map<String, String>>[];
    dh.forEach((key, value) {
      if (value == null) return;
      final nk = _normalizeKey(key);
      final question = qMap[key] ?? normalizedQ[nk] ?? key;
      final isOther = nk == 'other' || nk.contains('other');
      if (isOther) {
        final t = value.toString().trim().toLowerCase();
        if (t.isNotEmpty && t != '0' && t != 'false' && t != 'no')
          result.add({'question': question, 'answer': value.toString().trim()});
      } else {
        result.add({'question': question, 'answer': _convertToYesNo(value)});
      }
    });
    return result;
  }

  List<Map<String, String>> _getMedicalHistoryQuestions(Map<String, dynamic> mh) {
    final threeQTemplates = [
      {'question': 'Have there been any changes in your health in the past year?',
        'keys': ['havetherebeenanychangesinyourhealthinthepastyear', 'changesinyourhealthinthepastyear']},
      {'question': 'Are you under the care of a physician?',
        'keys': ['areyouunderthecareofaphysician', 'underthecareofaphysician', 'careofaphysician']},
      {'question': 'Have you had any serious illnesses or operations?',
        'keys': ['haveyouhadanyseriousillnessesoroperations', 'seriousillnessesoroperations']},
    ];
    final qMap = <String, String>{
      'diabetes': 'Diabetes', 'hypertension': 'Hypertension', 'heartDisease': 'Heart Disease',
      'bleedingDisorders': 'Bleeding Disorders', 'respiratoryDiseases': 'Respiratory Diseases',
      'kidneyDisease': 'Kidney Disease', 'liverDisease': 'Liver Disease', 'rheumaticFever': 'Rheumatic Fever',
      'allergies': 'Allergies', 'asthma': 'Asthma', 'pregnant': 'Pregnant', 'breastFeeding': 'Breast Feeding',
    };
    final normalizedQ = <String, String>{};
    qMap.forEach((k, v) { normalizedQ[_normalizeKey(k)] = v; });

    final normalizedMH = <String, dynamic>{};
    mh.forEach((k, v) { normalizedMH[_normalizeKey(k)] = v; });

    final isThreeQ = threeQTemplates.every((t) => (t['keys'] as List<String>).any(normalizedMH.containsKey));
    if (isThreeQ) {
      return threeQTemplates.map((t) {
        dynamic val;
        for (final k in t['keys'] as List<String>) { if (normalizedMH.containsKey(k)) { val = normalizedMH[k]; break; } }
        return {'question': t['question'] as String, 'answer': _convertToYesNo(val)};
      }).toList();
    }

    return mh.entries.where((e) => e.value != null).map((e) {
      final nk = _normalizeKey(e.key);
      if (nk == 'other' || nk.contains('other')) return null;
      return {'question': qMap[e.key] ?? normalizedQ[nk] ?? e.key, 'answer': _convertToYesNo(e.value)};
    }).whereType<Map<String, String>>().toList();
  }

  // ─────────────────────────────────────────
  // PATIENT DETAILS PAGE
  // ─────────────────────────────────────────

  void _showPatientDetails(BuildContext context, Map<String, dynamic> patientExam) async {
    final patient = safeConvertMap(patientExam['patient']);
    final exam    = safeConvertMap(patientExam['examination']);
    final doctor  = safeConvertMap(patientExam['doctor']);

    // ✅ تحقق من IQRAR
    final iqrarUrl = patient['iqrar']?.toString() ?? patient['IQRAR']?.toString();
    if (!_isValidImageUrl(iqrarUrl)) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
        appBar: AppBar(title: Text(_tr('examination_details')), backgroundColor: primaryColor,
            iconTheme: const IconThemeData(color: Colors.white)),
        body: Center(child: Padding(padding: const EdgeInsets.all(24),
          child: Container(padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Colors.red[50], border: Border.all(color: Colors.red, width: 2),
                borderRadius: BorderRadius.circular(12)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.warning_amber_rounded, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              const Text('Access Restricted', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.red)),
              const SizedBox(height: 12),
              const Text('The patient\'s Iqrar document has not been uploaded yet. Access to examination details is restricted until the Iqrar document is available.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: Colors.red)),
            ])))),
      )));
      return;
    }

    final resolvedExamId = (exam['EXAM_ID'] ?? exam['exam_id'])?.toString();
    Map<String, dynamic> fullData = {};
    if ((exam['examData'] == null || (exam['examData'] as Map?)?.isEmpty == true) && resolvedExamId != null) {
      fullData = await _loadFullExam(resolvedExamId);
    }

    final complete = {
      ...exam,
      'examData':       fullData['examData']       ?? exam['examData']       ?? {},
      'screening':      fullData['screening']      ?? exam['screening']      ?? {},
      'dentalFormData': fullData['dentalFormData'] ?? exam['dentalFormData'] ?? {},
      'notes':          fullData['notes']          ?? exam['notes'],
    };

    var examData      = safeConvertMap(complete['examData']      ?? {});
    var screeningData = safeConvertMap(complete['screening']     ?? {});
    var dentalFormData = safeConvertMap(complete['dentalFormData'] ?? {});

    if (examData.isEmpty) {
      const skip = {'examData', 'screening', 'dentalFormData', 'timestamp', 'notes', 'EXAM_ID', 'EXAM_DATE', 'DOCTOR_ID'};
      exam.forEach((k, v) { if (!skip.contains(k)) examData[k] = v; });
    }

    final patientIdNumber = (patient['idNumber'] ?? patient['IDNUMBER'] ?? '').toString().trim();
    final fullName = _getFullName(patient);
    final patientId = (patient['PATIENT_UID'] ?? patient['id'] ?? '').toString();
    final attachments = await _getAttachments(patientId);
    final examDate = exam['timestamp'] != null
        ? DateFormat('yyyy-MM-dd HH:mm').format(DateTime.fromMillisecondsSinceEpoch(exam['timestamp']))
        : (exam['EXAM_DATE'] ?? _tr('unknown')).toString();

    Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
      appBar: AppBar(title: Text(_tr('examination_details')), backgroundColor: primaryColor,
          iconTheme: const IconThemeData(color: Colors.white)),
      body: Directionality(textDirection: ui.TextDirection.ltr, child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _buildDetailSection(title: _tr('patient_information'), children: [
            _buildAllPatientImages(patient),
            _buildPatientAttachments(attachments),
            _buildCopyableDetailItem(context, _tr('id_number'), patientIdNumber),
            _buildDetailItem(_tr('name'), fullName),
            _buildDetailItem(_tr('age'), _calculateAge(patient['birthDate'] ?? patient['BIRTHDATE'])),
            _buildDetailItem(_tr('gender'), (patient['gender'] ?? patient['GENDER'] ?? _tr('unknown')).toString()),
            _buildDetailItem(_tr('phone'), (patient['phone'] ?? patient['PHONE'] ?? _tr('no_number')).toString()),
          ]),
          _buildDetailSection(title: _tr('examination_information'), children: [
            _buildDetailItem(_tr('examining_doctor'), 'د. ${doctor['name'] ?? doctor['FULL_NAME'] ?? _tr('unknown')}'),
            _buildDetailItem(_tr('examination_date'), examDate),
          ]),
          _buildAssignedStudentsCard(patientExam, context),
          // ✅ General Notes – Read Only
          _buildGeneralNotesCard(
            patientId: (patient['PATIENT_UID'] ?? patient['id'] ?? '').toString(),
            context: context),
          if (screeningData.isNotEmpty) _buildChiefComplaintCard(screeningData),
          if (screeningData.isNotEmpty) _buildMedicalHistoryTable(screeningData),
          if (screeningData.isNotEmpty) _buildDentalHistorySection(screeningData),
          if (screeningData.isNotEmpty) _buildOralHealthAssessmentSection(screeningData),
          if (examData.isNotEmpty) _buildClinicalExaminationSection(examData),
          if (examData['periodontalChart'] is Map)
            _buildPeriodontalChartTable(examData['periodontalChart'] as Map<String, dynamic>),
          if (dentalFormData.isNotEmpty) _buildDentalFormDataTable(dentalFormData),
          // ✅ إصلاح: تمرير الـ notes من completeExamData إذا ما كانت في dentalChart
          if (examData['dentalChart'] != null)
            _buildDentalChartSection({
              ...Map<String, dynamic>.from(examData['dentalChart'] as Map),
              'notes': (examData['dentalChart'] as Map)['notes'] ?? complete['notes'] ?? '',
            }, patient),
          _buildPrescriptionsCard(patientExam, context),
          _buildClinicalProceduresCard(patientExam, context),
          _buildXrayImagesCard(patientExam, context),
        ]),
      )),
    )));
  }

  // ─────────────────────────────────────────
  // MAIN BUILD
  // ─────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Directionality(textDirection: ui.TextDirection.ltr,
      child: Localizations(locale: const Locale('en', 'US'),
        delegates: const [
          GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate, _EnglishOnlyDelegate(),
        ],
        child: Scaffold(
          appBar: AppBar(
            title: Text(_tr('examined_patients')),
            backgroundColor: primaryColor,
            iconTheme: const IconThemeData(color: Colors.white),
            actions: [IconButton(icon: const Icon(Icons.refresh, color: Colors.white), onPressed: _loadStudentExaminations)],
          ),
          drawer: StudentSidebar(
            studentName: _studentName, studentImageUrl: _studentImageUrl,
            studentId: _currentUserId,
            allowedFeatures: _allowedFeatures ?? ['examined_patients', 'add_patient', 'upload_xray'],
          ),
          body: _buildBody(),
        )));
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_hasError) return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.error_outline, size: 64, color: Colors.red[300]), const SizedBox(height: 16),
      Text(_tr('error_loading'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(_errorMessage.replaceAll('Exception: ', ''), textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Colors.grey))),
      const SizedBox(height: 16),
      ElevatedButton(onPressed: _loadStudentExaminations, child: Text(_tr('retry'))),
    ]));

    return Padding(padding: const EdgeInsets.all(16), child: Column(children: [
      TextField(controller: _searchController, decoration: InputDecoration(
        hintText: _tr('search_hint'), prefixIcon: const Icon(Icons.search),
        border: const OutlineInputBorder())),
      const SizedBox(height: 16),
      Expanded(child: _filteredExaminations.isEmpty
          ? Center(child: Text(_tr('no_patients')))
          : RefreshIndicator(onRefresh: _loadStudentExaminations, child: ListView.builder(
              itemCount: _filteredExaminations.length,
              itemBuilder: (_, i) => _buildPatientCard(_filteredExaminations[i], context)))),
    ]));
  }

  Widget _buildPatientCard(Map<String, dynamic> patientExam, BuildContext context) {
    final patient  = safeConvertMap(patientExam['patient']);
    final exam     = safeConvertMap(patientExam['examination']);
    final doctor   = safeConvertMap(patientExam['doctor']);
    final fullName = _getFullName(patient);
    final phone    = patient['phone'] ?? patient['PHONE'] ?? _tr('no_number');
    final age      = _calculateAge(patient['birthDate'] ?? patient['BIRTHDATE']);
    final examDate = exam['timestamp'] != null
        ? DateFormat('yyyy-MM-dd HH:mm').format(DateTime.fromMillisecondsSinceEpoch(exam['timestamp']))
        : _tr('unknown');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 8), elevation: 2, color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: borderColor)),
      child: InkWell(borderRadius: BorderRadius.circular(12),
        onTap: () => _showPatientDetails(context, patientExam),
        child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(child: Text(fullName.isNotEmpty ? fullName : _tr('unknown'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textPrimary))),
            const Icon(Icons.arrow_forward_ios, size: 16, color: textSecondary),
          ]),
          const SizedBox(height: 12),
          _buildInfoRow(Icons.person,          '${_tr('age')}: $age'),
          _buildInfoRow(Icons.phone,            '${_tr('phone')}: $phone'),
          _buildInfoRow(Icons.calendar_today,   '${_tr('examination_date')}: $examDate'),
          _buildInfoRow(Icons.medical_services, '${_tr('examining_doctor')}: ${doctor['name'] ?? doctor['FULL_NAME'] ?? _tr('unknown')}'),
        ]))));
  }
}

// ─────────────────────────────────────────────
// GENERAL NOTES – READ-ONLY WIDGET
// ─────────────────────────────────────────────

class _GeneralNotesSectionReadOnly extends StatefulWidget {
  final String patientId;
  final String currentUserId;
  final Future<List<Map<String, dynamic>>> Function(String) getNotes;
  final Color primaryColor, cardColor, borderColor, textPrimary, textSecondary;

  const _GeneralNotesSectionReadOnly({
    required this.patientId, required this.currentUserId, required this.getNotes,
    required this.primaryColor, required this.cardColor, required this.borderColor,
    required this.textPrimary, required this.textSecondary,
  });

  @override
  State<_GeneralNotesSectionReadOnly> createState() => _GeneralNotesSectionReadOnlyState();
}

class _GeneralNotesSectionReadOnlyState extends State<_GeneralNotesSectionReadOnly> {
  List<Map<String, dynamic>> _notes = [];
  bool _isLoading = true;

  @override
  void initState() { super.initState(); _loadNotes(); }

  Future<void> _loadNotes() async {
    setState(() => _isLoading = true);
    final notes = await widget.getNotes(widget.patientId);
    if (mounted) setState(() { _notes = notes; _isLoading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: widget.cardColor, borderRadius: BorderRadius.circular(12),
          border: Border.all(color: widget.borderColor)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.sticky_note_2_outlined, color: widget.primaryColor, size: 22),
          const SizedBox(width: 8),
          Text('General Notes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: widget.textPrimary)),
          if (_notes.isNotEmpty) ...[const SizedBox(width: 8),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: widget.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
              child: Text('${_notes.length}', style: TextStyle(fontSize: 12, color: widget.primaryColor, fontWeight: FontWeight.bold)))],
        ]),
        const SizedBox(height: 12),
        if (_isLoading)
          const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
        else if (_notes.isEmpty)
          Center(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
            Icon(Icons.notes, size: 48, color: Colors.grey[400]), const SizedBox(height: 8),
            Text('No notes yet', style: TextStyle(color: widget.textSecondary, fontStyle: FontStyle.italic)),
          ])))
        else
          LayoutBuilder(builder: (_, c) {
            final screenWidth = c.maxWidth;
            final isSmallPhone = screenWidth < 350;
            final isPhone = screenWidth < 600;
            
            final table = Table(
              border: TableBorder.all(color: widget.borderColor, borderRadius: BorderRadius.circular(8)),
              columnWidths: isSmallPhone
                  ? const {0: FlexColumnWidth(1), 1: FlexColumnWidth(1.8), 2: FlexColumnWidth(0.7)}
                  : isPhone
                      ? const {0: FlexColumnWidth(0.9), 1: FlexColumnWidth(2), 2: FlexColumnWidth(0.8)}
                      : const {0: FlexColumnWidth(1), 1: FlexColumnWidth(2.5), 2: FlexColumnWidth(1)},
              children: [
                TableRow(
                  decoration: BoxDecoration(color: widget.primaryColor.withOpacity(0.08),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(8))),
                  children: [
                    _hCell('Doctor', isSmallPhone ? 9 : isPhone ? 10 : 11),
                    _hCell('Note', isSmallPhone ? 9 : isPhone ? 10 : 11),
                    if (!isPhone) _hCell('Date', 10),
                  ]),
                ..._notes.map((note) => TableRow(children: [
                  _dCell(Padding(padding: const EdgeInsets.all(6),
                    child: Text('د. ${note['doctor_name'] ?? ''}',
                        style: TextStyle(fontSize: isSmallPhone ? 8 : isPhone ? 9 : 10, fontWeight: FontWeight.w600, color: widget.primaryColor),
                        maxLines: 2, overflow: TextOverflow.ellipsis))),
                  _dCell(Padding(padding: const EdgeInsets.all(6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(note['note_text'] ?? '',
                          style: TextStyle(fontSize: isSmallPhone ? 8 : isPhone ? 9 : 10, color: widget.textPrimary, height: 1.2),
                          maxLines: isSmallPhone ? 2 : isPhone ? 2 : 3, overflow: TextOverflow.ellipsis),
                      if (isPhone && (note['updated_at'] ?? '').isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(note['updated_at'] ?? '', style: TextStyle(fontSize: 7, color: widget.textSecondary)),
                      ]
                    ]))),
                  if (!isPhone)
                    _dCell(Padding(padding: const EdgeInsets.all(6),
                      child: Text(note['updated_at'] ?? '', style: TextStyle(fontSize: 9, color: widget.textSecondary), maxLines: 2, overflow: TextOverflow.ellipsis))),
                ])),
              ]);
            return table;
          }),
      ]));
  }

  Widget _hCell(String t, [double fontSize = 12]) => Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Text(t, style: TextStyle(fontWeight: FontWeight.bold, fontSize: fontSize)));

  Widget _dCell(Widget child) => TableCell(verticalAlignment: TableCellVerticalAlignment.middle, child: child);
}

// ─────────────────────────────────────────────
// ★ ADVANCED IMAGE VIEWER — Zoom + Pan + Rotate
// ─────────────────────────────────────────────

class _ImageViewerPage extends StatefulWidget {
  final String imageUrl;
  final String title;

  const _ImageViewerPage({
    required this.imageUrl,
    required this.title,
  });

  @override
  State<_ImageViewerPage> createState() => _ImageViewerPageState();
}

class _ImageViewerPageState extends State<_ImageViewerPage>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformController =
      TransformationController();
  late AnimationController _animController;
  Animation<Matrix4>? _animation;

  double _rotation = 0.0;
  double _currentScale = 1.0;

  static const double _minScale = 0.5;
  static const double _maxScale = 5.0;
  static const Color _primary = Color(0xFF2A7A94);

  bool get _isXray {
    final t = widget.title.toLowerCase();
    return t.contains('xray') ||
        t.contains('x-ray') ||
        t.contains('x ray') ||
        t.contains('راديو') ||
        t.contains('أشعة') ||
        t.contains('اشعة');
  }

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..addListener(() {
        if (_animation != null) {
          _transformController.value = _animation!.value;
        }
      });
  }

  @override
  void dispose() {
    _transformController.dispose();
    _animController.dispose();
    super.dispose();
  }

  void _resetView() {
    final begin = _transformController.value.clone();
    _animation = Matrix4Tween(
      begin: begin,
      end: Matrix4.identity(),
    ).animate(CurvedAnimation(
        parent: _animController, curve: Curves.easeOutCubic));
    _animController.forward(from: 0);
    setState(() {
      _rotation = 0;
      _currentScale = 1.0;
    });
  }

  void _rotate(double degrees) {
    setState(() => _rotation = (_rotation + degrees) % 360);
  }

  void _zoomIn() {
    final current = _transformController.value.getMaxScaleOnAxis();
    final next = (current * 1.5).clamp(_minScale, _maxScale);
    _zoomToCenter(next);
  }

  void _zoomOut() {
    final current = _transformController.value.getMaxScaleOnAxis();
    final next = (current / 1.5).clamp(_minScale, _maxScale);
    _zoomToCenter(next);
  }

  void _zoomToCenter(double newScale) {
    final size = MediaQuery.of(context).size;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final tx = cx - cx * newScale;
    final ty = cy - cy * newScale;
    final m = Matrix4.identity()
      ..translate(tx, ty)
      ..scale(newScale);
    _animateTo(m);
    setState(() => _currentScale = newScale);
  }

  void _animateTo(Matrix4 end) {
    _animation = Matrix4Tween(
      begin: _transformController.value.clone(),
      end: end,
    ).animate(CurvedAnimation(
        parent: _animController, curve: Curves.easeOutCubic));
    _animController.forward(from: 0);
  }

  void _handleDoubleTap(TapDownDetails details) {
    final current =
        _transformController.value.getMaxScaleOnAxis();
    if (current > 1.05) {
      _resetView();
      return;
    }
    const scale = 2.5;
    final pos = details.localPosition;
    final x = -pos.dx * (scale - 1);
    final y = -pos.dy * (scale - 1);
    _animateTo(Matrix4.identity()
      ..translate(x, y)
      ..scale(scale));
    setState(() => _currentScale = scale.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            onDoubleTapDown: _handleDoubleTap,
            onDoubleTap: () {},
            child: InteractiveViewer(
              transformationController: _transformController,
              minScale: _minScale,
              maxScale: _maxScale,
              panEnabled: true,
              scaleEnabled: true,
              onInteractionUpdate: (details) {
                setState(() {
                  _currentScale = _transformController.value
                      .getMaxScaleOnAxis();
                });
              },
              child: Center(
                child: AnimatedRotation(
                  turns: _rotation / 360,
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  child: Image.network(
                    widget.imageUrl,
                    fit: BoxFit.contain,
                    headers: const {'Accept': 'image/*'},
                    loadingBuilder: (_, child, progress) {
                      if (progress == null) return child;
                      return SizedBox(
                        width: 200,
                        height: 200,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(
                                value: progress
                                            .expectedTotalBytes !=
                                        null
                                    ? progress
                                            .cumulativeBytesLoaded /
                                        progress
                                            .expectedTotalBytes!
                                    : null,
                                color: _primary,
                              ),
                              const SizedBox(height: 12),
                              const Text('Loading image...',
                                  style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13)),
                            ],
                          ),
                        ),
                      );
                    },
                    errorBuilder: (_, __, ___) => Column(
                      mainAxisAlignment:
                          MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.broken_image,
                            size: 64, color: Colors.red),
                        const SizedBox(height: 12),
                        const Text('Failed to load image',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 16)),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 32),
                          child: Text(
                            widget.imageUrl.length > 60
                                ? '${widget.imageUrl.substring(0, 60)}…'
                                : widget.imageUrl,
                            style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 11),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),

        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.85),
                  Colors.transparent
                ],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 4, vertical: 4),
                child: Row(children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back,
                        color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Back',
                  ),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (_isXray)
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.amber.withOpacity(0.85),
                        borderRadius:
                            BorderRadius.circular(20),
                      ),
                      child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.radio_button_checked,
                                color: Colors.black,
                                size: 13),
                            SizedBox(width: 4),
                            Text('X-RAY',
                                style: TextStyle(
                                    color: Colors.black,
                                    fontSize: 11,
                                    fontWeight:
                                        FontWeight.bold)),
                          ]),
                    ),
                  if (_rotation != 0)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _primary.withOpacity(0.85),
                        borderRadius:
                            BorderRadius.circular(20),
                      ),
                      child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.rotate_right,
                                color: Colors.white, size: 13),
                            const SizedBox(width: 4),
                            Text('${_rotation.toInt()}°',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight:
                                        FontWeight.bold)),
                          ]),
                    ),
                ]),
              ),
            ),
          ),
        ),

        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Colors.black.withOpacity(0.92),
                  Colors.transparent
                ],
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding:
                    const EdgeInsets.fromLTRB(12, 12, 12, 16),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Pinch to zoom  •  Drag to pan  •  Double-tap to zoom in/reset',
                        style: TextStyle(
                            color: Colors.white54,
                            fontSize: 11),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),

                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceEvenly,
                        children: [
                          _ViewerButton(
                            icon: Icons.zoom_out_rounded,
                            label: 'Zoom\nOut',
                            onTap: _zoomOut,
                            color: Colors.white,
                          ),
                          _ViewerButton(
                            icon: Icons.zoom_in_rounded,
                            label: 'Zoom\nIn',
                            onTap: _zoomIn,
                            color: Colors.white,
                          ),
                          _ViewerButton(
                            icon: Icons.rotate_left_rounded,
                            label: 'Rotate\nLeft',
                            onTap: () => _rotate(-90),
                            color: _isXray
                                ? Colors.amber
                                : Colors.lightBlueAccent,
                          ),
                          _ViewerButton(
                            icon: Icons.rotate_right_rounded,
                            label: 'Rotate\nRight',
                            onTap: () => _rotate(90),
                            color: _isXray
                                ? Colors.amber
                                : Colors.lightBlueAccent,
                          ),
                          _ViewerButton(
                            icon: Icons.restart_alt_rounded,
                            label: 'Reset',
                            onTap: _resetView,
                            color: Colors.redAccent,
                          ),
                        ],
                      ),

                      const SizedBox(height: 6),
                      AnimatedOpacity(
                        opacity: (_currentScale - 1.0).abs() > 0.05
                            ? 1.0
                            : 0.0,
                        duration: const Duration(milliseconds: 300),
                        child: Text(
                          '${(_currentScale * 100).toInt()}%',
                          style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 11),
                        ),
                      ),
                    ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _ViewerButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  const _ViewerButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
          border:
              Border.all(color: Colors.white.withOpacity(0.18)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    color: color,
                    fontSize: 10,
                    height: 1.2),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}