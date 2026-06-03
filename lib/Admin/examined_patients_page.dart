// ignore_for_file: deprecated_member_use, use_build_context_synchronously

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:dcs/config/api_config.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:dcs/utils/dental_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';

import '../admin/admin_sidebar.dart';
import '../doctor/dental_form_table_readonly.dart';
import '../utils/logout_manager.dart';
import '../utils/name_utils.dart';
import 'edit_examination_admin_page.dart' as edit;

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
    } catch (_) {
      return {};
    }
  }
  return {};
}

Map<String, dynamic> _parseJsonField(dynamic raw) {
  if (raw == null) return {};
  if (raw is String && raw.isNotEmpty) {
    try {
      return safeConvertMap(json.decode(raw));
    } catch (_) {}
  }
  if (raw is Map) return safeConvertMap(raw);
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
// CONSTANTS (outside class — compiled once)
// ─────────────────────────────────────────────

const Map<String, String> _kTranslations = {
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
  'edit_examination': 'Edit Examination',
  'xray_images': 'X-ray Images',
  'no_xray_images': 'No X-ray images available',
  'assigned_students': 'Assigned Students',
  'no_assigned_students': 'No students assigned',
  'id_number': 'ID Number',
};

const Map<String, Map<String, String>> _kExamSections = {
  'extraoral': {
    'patientProfile': 'Patient Profile',
    'tmj': 'TMJ',
    'lymphNode': 'Lymph Node',
    'lipCompetency': 'Lip Competency',
    'facialSymmetry': 'Facial Symmetry',
  },
  'intraoral': {
    'incisalClassification': 'Incisal Classification',
    'overjet': 'Overjet',
    'overbite': 'Overbite',
    'crossbite': 'Crossbite',
    'openBite': 'Open Bite',
  },
  'softTissue': {
    'hardPalate': 'Hard Palate',
    'buccalMucosa': 'Buccal Mucosa',
    'floorOfMouth': 'Floor of Mouth',
    'edentulousRidge': 'Edentulous Ridge',
    'tongue': 'Tongue',
  },
};

const Map<String, String> _kExamSectionTitles = {
  'extraoral': 'Extraoral Examination',
  'intraoral': 'Intraoral Examination',
  'softTissue': 'Soft Tissue Examination',
};

const Map<String, String> _kMedicalHistoryQuestions = {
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

const Map<String, String> _kDentalHistoryQuestions = {
  'bleedingGums': 'Do you have bleeding gums?',
  'sensitiveTeeth': 'Do you have sensitive teeth?',
  'badBreath': 'Do you have bad breath?',
  'painfulTeeth': 'Do you have painful teeth?',
  'clickingSound': 'Do you have clicking sound in jaw joint?',
  'mouthUlcers': 'Do you have mouth ulcers?',
  'previousExtraction': 'Have you had previous tooth extraction?',
  'previousRCT': 'Have you had root canal treatment?',
  'previousDentures': 'Do you have dentures?',
  'previousCrowns': 'Do you have crowns?',
  'previousFillings': 'Do you have fillings?',
  'orthodonticTreatment': 'Have you had orthodontic treatment?',
  'dryMouth': 'Do you ever feel like you have a dry mouth?',
  'localAnestheticReaction':
      'Have you ever had an unusual reaction to local anesthetic?',
  'teethClenching': 'Do you clench your teeth?',
  'other': 'Other dental issues?',
};

const List<Map<String, Object>> _kThreeQTemplates = [
  {
    'question': 'Have there been any changes in your health in the past year?',
    'keys': [
      'havetherebeenanychangesinyourhealthinthepastyear',
      'changesinyourhealthinthepastyear',
      'healthchangespastyear'
    ],
  },
  {
    'question': 'Are you under the care of a physician?',
    'keys': [
      'areyouunderthecareofaphysician',
      'underthecareofaphysician',
      'careofaphysician'
    ],
  },
  {
    'question': 'Have you had any serious illnesses or operations?',
    'keys': [
      'haveyouhadanyseriousillnessesoroperations',
      'seriousillnessesoroperations'
    ],
  },
];

const Map<String, String> _kPeriodontalAreaLabels = {
  'Upper right posterior': 'Upper Right Posterior',
  'Upper anterior': 'Upper Anterior',
  'Upper left posterior': 'Upper Left Posterior',
  'Lower right posterior': 'Lower Right Posterior',
  'Lower anterior': 'Lower Anterior',
  'Lower left posterior': 'Lower Left Posterior',
};

const Map<String, String> _kDentalFormFields = {
  'asa1': 'asa1',
  'asa2': 'asa2',
  'surgery4': 'surgery4',
  'cons4': 'cons4',
  'ortho4': 'ortho4',
  'peado4': 'peado4',
  'prostho4': 'prostho4',
  'endo4': 'endo4',
  'perio4': 'perio4',
  'oral_medicine4': 'oral_medicine4',
  'oral_surgery4': 'oral_surgery4',
  'surgery5': 'surgery5',
  'cons5': 'cons5',
  'ortho5': 'ortho5',
  'peado5': 'peado5',
  'prostho5': 'prostho5',
  'endo5': 'endo5',
  'perio5': 'perio5',
  'oral_medicine5': 'oral_medicine5',
  'oral_surgery5': 'oral_surgery5',
  'simple': 'simple',
  'complex': 'complex',
};

// Dental Form Filter Fields (Admin only)
const List<Map<String, String>> kDentalFormFilterFields = [
  {
    'key': 'asa1',
    'label': 'ASA I',
    'group': 'ASA Classification'
  },
  {
    'key': 'asa2',
    'label': 'ASA II',
    'group': 'ASA Classification'
  },
  {
    'key': 'surgery4',
    'label': 'Surgery (4th)',
    'group': '4th Year Clinics'
  },
  {'key': 'cons4', 'label': 'Cons (4th)', 'group': '4th Year Clinics'},
  {
    'key': 'ortho4',
    'label': 'Ortho (4th)',
    'group': '4th Year Clinics'
  },
  {
    'key': 'peado4',
    'label': 'Peado (4th)',
    'group': '4th Year Clinics'
  },
  {
    'key': 'prostho4',
    'label': 'Prostho (4th)',
    'group': '4th Year Clinics'
  },
  {'key': 'endo4', 'label': 'Endo (4th)', 'group': '4th Year Clinics'},
  {
    'key': 'perio4',
    'label': 'Perio (4th)',
    'group': '4th Year Clinics'
  },
  {
    'key': 'oral_medicine4',
    'label': 'Oral Medicine (4th)',
    'group': '4th Year Clinics'
  },
  {
    'key': 'oral_surgery4',
    'label': 'Oral Surgery (4th)',
    'group': '4th Year Clinics'
  },
  {
    'key': 'surgery5',
    'label': 'Surgery (5th)',
    'group': '5th Year Clinics'
  },
  {'key': 'cons5', 'label': 'Cons (5th)', 'group': '5th Year Clinics'},
  {
    'key': 'ortho5',
    'label': 'Ortho (5th)',
    'group': '5th Year Clinics'
  },
  {
    'key': 'peado5',
    'label': 'Peado (5th)',
    'group': '5th Year Clinics'
  },
  {
    'key': 'prostho5',
    'label': 'Prostho (5th)',
    'group': '5th Year Clinics'
  },
  {'key': 'endo5', 'label': 'Endo (5th)', 'group': '5th Year Clinics'},
  {
    'key': 'perio5',
    'label': 'Perio (5th)',
    'group': '5th Year Clinics'
  },
  {
    'key': 'oral_medicine5',
    'label': 'Oral Medicine (5th)',
    'group': '5th Year Clinics'
  },
  {
    'key': 'oral_surgery5',
    'label': 'Oral Surgery (5th)',
    'group': '5th Year Clinics'
  },
  {
    'key': 'simple',
    'label': 'Simple Case',
    'group': 'Case Complexity'
  },
  {
    'key': 'complex',
    'label': 'Complex Case',
    'group': 'Case Complexity'
  },
];

// ─────────────────────────────────────────────
// TOOTH DISEASE MODEL
// ─────────────────────────────────────────────

class ToothDisease {
  final String number;
  final String? disease;
  const ToothDisease({required this.number, this.disease});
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

  static const Color _primaryColor = Color(0xFF2A7A94);

  Widget _buildToothBox(ToothDisease tooth, double boxSize, double fontSize) {
    final hasDisease =
        tooth.disease != null && tooth.disease!.trim().isNotEmpty;
    return SizedBox(
      width: boxSize,
      height: boxSize,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: hasDisease ? _primaryColor : Colors.grey[200]!,
          border: Border.all(color: Colors.black12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(tooth.number,
            style:
                TextStyle(fontWeight: FontWeight.bold, fontSize: fontSize),
            textAlign: TextAlign.center),
      ),
    );
  }

  Widget _buildDiseaseCell(
      String? disease, double boxSize, double fontSize) {
    return Padding(
      padding: const EdgeInsets.all(2.0),
      child: Container(
        width: boxSize,
        height: boxSize + 32,
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border.all(color: Colors.black26),
          borderRadius: BorderRadius.circular(6),
        ),
        child: (disease != null && disease.trim().isNotEmpty)
            ? Center(
                child: Text(disease,
                    style: TextStyle(
                        color: Colors.red,
                        fontSize: fontSize * 0.5,
                        fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center))
            : null,
      ),
    );
  }

  Widget _buildRow(List<ToothDisease> teeth, bool isDiseaseRow,
      double boxSize, double fontSize) {
    final dividerIndex = isChildChart ? 5 : 8;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(teeth.length + 1, (i) {
        if (i == dividerIndex) {
          return isDiseaseRow
              ? Container(
                  width: 8,
                  height: boxSize,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  color: Colors.transparent)
              : Container(
                  width: lineSpacing,
                  height: 32,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  color: Colors.black);
        }
        final idx = i > dividerIndex ? i - 1 : i;
        if (i > dividerIndex && i > teeth.length) {
          return const SizedBox.shrink();
        }
        if (i < dividerIndex ||
            (i > dividerIndex && i <= teeth.length)) {
          return isDiseaseRow
              ? _buildDiseaseCell(teeth[idx].disease, boxSize, fontSize)
              : Padding(
                  padding: const EdgeInsets.all(2.0),
                  child:
                      _buildToothBox(teeth[idx], boxSize, fontSize));
        }
        return const SizedBox.shrink();
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final boxSize = w < 350
        ? 24.0
        : w < 420
            ? 28.0
            : w < 500
                ? 34.0
                : w < 700
                    ? 48.0
                    : 80.0;
    final fontSize = w < 350
        ? 12.0
        : w < 420
            ? 14.0
            : w < 500
                ? 16.0
                : w < 700
                    ? 18.0
                    : 20.0;
    final dividerWidth =
        (boxSize * (isChildChart ? 5 : 8)) +
            (4.0 * (isChildChart ? 5 : 8)) +
            lineSpacing;

    return Directionality(
      textDirection: ui.TextDirection.ltr,
      child: GestureDetector(
        onHorizontalDragStart: (_) {},
        behavior: HitTestBehavior.opaque,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(children: [
            _buildRow(upperTeeth, true, boxSize, fontSize),
            _buildRow(upperTeeth, false, boxSize, fontSize),
            Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                width: dividerWidth,
                height: 4,
                color: Colors.black26),
            _buildRow(lowerTeeth, false, boxSize, fontSize),
            _buildRow(lowerTeeth, true, boxSize, fontSize),
          ]),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// PAGE WIDGET
// ─────────────────────────────────────────────

class AdminExaminedPatientsPage extends StatefulWidget {
  final String? adminName;
  final String? adminImageUrl;
  final String? currentUserId;
  final List<String>? userAllowedFeatures;

  const AdminExaminedPatientsPage({
    super.key,
    this.adminName,
    this.adminImageUrl,
    this.currentUserId,
    this.userAllowedFeatures,
  });

  @override
  State<AdminExaminedPatientsPage> createState() =>
      _AdminExaminedPatientsPageState();
}

class _AdminExaminedPatientsPageState
    extends State<AdminExaminedPatientsPage> with WidgetsBindingObserver {
  // ── API URLs ──────────────────────────────
  final String _baseApiUrl = ApiConfig.baseUrl;
  final String _allExaminationsApi =
      '${ApiConfig.baseUrl}/API/examinations/advanced-search';
  final String _prescriptionsApi =
      '${ApiConfig.baseUrl}/API/prescriptions';
  final String _xrayImagesApi =
      '${ApiConfig.baseUrl}/API/xray-images/patient';
  final String _patientNotesApi =
      '${ApiConfig.baseUrl}/API/patient-notes';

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

  // ── Search ────────────────────────────────
  Timer? _searchDebounceTimer;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  // ── Advanced filter (Admin only) ──────────
  final Set<String> _activeFilters = {};
  bool _filterPanelOpen = false;

  // ── User Info ─────────────────────────────
  String? _adminName;
  String? _adminImageUrl;
  String? _currentUserId;

  String _tr(String key) => _kTranslations[key] ?? key;

  // ─────────────────────────────────────────
  // LIFECYCLE
  // ─────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeUserInfo();
    _loadAllExaminations();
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
          () => _loadAllExaminations(page: _currentPage));
    }
  }

  void _initializeUserInfo() {
    _currentUserId = widget.currentUserId;
    setState(() {
      _adminName =
          widget.adminName != null ? 'د. ${widget.adminName}' : 'Admin';
      _adminImageUrl = widget.adminImageUrl;
    });
  }

  void _triggerSearch() {
    _searchDebounceTimer?.cancel();
    _searchFocusNode.unfocus();
    if (mounted) _loadAllExaminations(page: 1);
  }

  // ─────────────────────────────────────────
  // DATA LOADING
  // ─────────────────────────────────────────

  Future<void> _loadAllExaminations({int page = 1}) async {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _filteredExaminations = [];
    });

    try {
      final searchQuery = _searchController.text.trim();

      final params = <String, String>{
        'limit': _pageSize.toString(),
        'offset': ((page - 1) * _pageSize).toString(),
        't': DateTime.now().millisecondsSinceEpoch.toString(),
        if (searchQuery.isNotEmpty) 'search': searchQuery,
        if (_activeFilters.isNotEmpty)
          'filters': _activeFilters.join(','),
      };

      final uri = Uri.parse(_allExaminationsApi)
          .replace(queryParameters: params);

      final response = await http.get(uri, headers: {
        'Content-Type': 'application/json',
        'Cache-Control': 'no-cache, no-store, must-revalidate, max-age=0',
        'Pragma': 'no-cache',
        'Expires': '0',
      }).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        final rawData =
            body['data'] ?? (body is List ? body : []);
        final exams = (rawData as List)
            .whereType<Map>()
            .map((e) =>
                _processExam(Map<String, dynamic>.from(e)))
            .whereType<Map<String, dynamic>>()
            .toList();

        setState(() {
          _filteredExaminations = exams;
          _currentPage = page;
          _totalPages = body['totalPages'] ?? 1;
          _totalCount = body['total'] ?? rawData.length;
          _isLoading = false;
        });
      } else {
        throw Exception('Status ${response.statusCode}');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _hasError = true;
        _filteredExaminations = [];
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Failed to load data: $e'),
            backgroundColor: Colors.red));
      }
    }
  }

  void _goToPage(int page) {
    if (page < 1 || page > _totalPages || page == _currentPage) return;
    _loadAllExaminations(page: page);
  }

  // ─────────────────────────────────────────
  // PROCESS EXAM ROW
  // ─────────────────────────────────────────

  Map<String, dynamic>? _processExam(Map<String, dynamic> raw) {
    try {
      String nk(String key) =>
          key.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toLowerCase();
      dynamic pick(List<String> keys) {
        for (final k in keys) {
          if (raw.containsKey(k)) return raw[k];
        }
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
      final patientUid = pick(const [
        'PATIENT_UID',
        'patient_uid',
        'patientUid',
        'patientId'
      ])?.toString();
      final doctorId =
          pick(const ['DOCTOR_ID', 'doctor_id', 'doctorId'])?.toString();

      return {
        'exam_id': examId,
        'patient': {
          ...patient,
          'id': patient['PATIENT_UID'] ??
              patient['patient_uid'] ??
              patientUid,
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
          'image': patient['IMAGE']?.toString(),
          'IDIMAGE': patient['IDIMAGE']?.toString(),
          'IQRAR': patient['IQRAR']?.toString(),
          'IMAGE': patient['IMAGE']?.toString(),
        },
        'examination': {
          'timestamp': examDate.millisecondsSinceEpoch,
          'examData': _parseJsonField(pick(const [
            'EXAM_DATA',
            'exam_data',
            'examData'
          ])),
          'screening': _parseJsonField(pick(const [
            'SCREENING_DATA',
            'screening_data',
            'screening'
          ])),
          'dentalFormData': _parseJsonField(pick(const [
            'DENTAL_FORM_DATA',
            'dental_form_data',
            'dentalFormData'
          ])),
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
        for (final k in keys) {
          if (map.containsKey(k)) return map[k];
        }
        final nKeys = keys.map(nk).toSet();
        for (final e in map.entries) {
          if (nKeys.contains(nk(e.key.toString()))) return e.value;
        }
        return null;
      }

      return {
        'examData': _parseJsonField(pick(const [
          'EXAM_DATA',
          'exam_data',
          'examData',
          'EXAMDATA'
        ])),
        'screening': _parseJsonField(pick(const [
          'SCREENING_DATA',
          'screening_data',
          'screening',
          'SCREENING',
          'screeningData'
        ])),
        'dentalFormData': _parseJsonField(pick(const [
          'DENTAL_FORM_DATA',
          'dental_form_data',
          'dentalFormData',
          'DENTALFORMDATA'
        ])),
        'notes': fullData['NOTES'] ?? fullData['notes'],
      };
    } catch (_) {
      return {};
    }
  }

  // ─────────────────────────────────────────
  // ADVANCED FILTER (Admin only)
  // ─────────────────────────────────────────

  Map<String, bool> _getDentalFormBools(
      Map<String, dynamic> patientExam) {
    final exam =
        safeConvertMap(patientExam['examination'] ?? {});
    final raw = safeConvertMap(exam['dentalFormData'] ?? {});
    final result = <String, bool>{};
    _kDentalFormFields.forEach((key, mappedKey) {
      result[mappedKey] = _toBool(raw[key] ?? raw[mappedKey]);
    });
    return result;
  }

  List<Map<String, dynamic>> get _displayedExaminations =>
      _filteredExaminations;

  void _toggleFilter(String key) {
    setState(() {
      _activeFilters.contains(key)
          ? _activeFilters.remove(key)
          : _activeFilters.add(key);
    });
    _loadAllExaminations(page: 1);
  }

  void _clearAllFilters() {
    setState(() => _activeFilters.clear());
    _loadAllExaminations(page: 1);
  }

  // ─────────────────────────────────────────
  // API HELPERS
  // ─────────────────────────────────────────

  Future<List<Map<String, dynamic>>> _getAssignedStudents(
      String? patientId) async {
    if (patientId == null || patientId.isEmpty) return [];
    try {
      final response = await http
          .get(Uri.parse(
              '$_baseApiUrl/API/patient_assignments/$patientId'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = json.decode(response.body);
      if (data is! List) return [];
      final students = data.whereType<Map>().map((item) {
        final m = Map<String, dynamic>.from(item);
        return {
          'student_id':
              item['STUDENT_ID']?.toString() ?? '',
          'full_name': extractFullName(m),
          'first_name': extractFirstName(m),
          'student_university_id':
              item['STUDENT_UNIVERSITY_ID']?.toString() ?? '',
          'assigned_date':
              item['ASSIGNED_DATE']?.toString() ?? '',
        };
      }).toList();

      // ترتيب حسب تاريخ الإضافة من الأقدم للأحدث
      students.sort((a, b) {
        final dateA = a['assigned_date'] ?? '';
        final dateB = b['assigned_date'] ?? '';
        if (dateA.isEmpty && dateB.isEmpty) return 0;
        if (dateA.isEmpty) return 1;
        if (dateB.isEmpty) return -1;
        return dateA.compareTo(dateB);
      });

      return students;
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
    final id = patientId?.isNotEmpty == true ? patientId : patientIdNumber;
    if (id == null || id.isEmpty) return [];
    try {
      final response = await http
          .get(Uri.parse(
              '$_baseApiUrl/API/clinical_procedures/patient/$id'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return [];
      final data = json.decode(response.body);
      if (data is! List) return [];
      return data.whereType<Map>().map((item) => {
            'procedure_id': item['PROCEDURE_ID'] ?? '',
            'clinic_name': item['CLINIC_NAME'] ?? '',
            'date_of_operation': item['DATE_OF_OPERATION'] ?? '',
            'date_of_second_visit':
                item['DATE_OF_SECOND_VISIT'] ?? '',
            'patient_id': item['PATIENT_ID'] ?? '',
            'patient_name': item['PATIENT_NAME'] ?? '',
            'student_name': item['STUDENT_NAME'] ?? '',
            'supervisor_name': item['SUPERVISOR_NAME'] ?? '',
            'tooth_no': item['TOOTH_NO'] ?? '',
            'type_of_operation': item['TYPE_OF_OPERATION'] ?? '',
            'doctor_uid': item['DOCTOR_UID']?.toString() ??
                item['CREATED_BY']?.toString() ??
                '',
          }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _getXrayImages(
      List<String> identifiers) async {
    for (final id in identifiers) {
      try {
        final response = await http
            .get(Uri.parse('$_xrayImagesApi/$id'))
            .timeout(const Duration(seconds: 10));
        if (response.statusCode != 200) continue;
        final data = json.decode(response.body);
        final list = data is List
            ? data
            : (data is Map && data['data'] is List)
                ? data['data'] as List
                : (data is Map && data['images'] is List)
                    ? data['images'] as List
                    : null;
        if (list == null) continue;

        dynamic pick(Map<String, dynamic> m, List<String> keys) {
          for (final k in keys) {
            if (m.containsKey(k)) return m[k];
          }
          return null;
        }

        final images = list.whereType<Map>().map((item) {
          final m = Map<String, dynamic>.from(item);
          final url = (pick(m, ['IMAGE_URL', 'image_url']) ??
                  pick(m, [
                    'CLOUDINARY_URL',
                    'cloudinary_url',
                    'url'
                  ]))
              ?.toString() ??
              '';
          return {
            'image_url': url,
            'student_name':
                (pick(m, ['STUDENT_NAME', 'student_name']) ??
                        'Unknown')
                    .toString(),
            'xray_type':
                (pick(m, ['XRAY_TYPE', 'xray_type']) ?? 'Unknown')
                    .toString(),
            'uploaded_at': (pick(m, [
                      'UPLOADED_AT',
                      'uploaded_at',
                      'created_at'
                    ]) ??
                    '')
                .toString(),
          };
        }).where((img) =>
            img['image_url']!.isNotEmpty &&
            img['image_url']!.toLowerCase() != 'null').toList();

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

  Future<List<Map<String, dynamic>>> _getNotes(
      String patientId) async {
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

  Future<bool> _addNote(String patientId, String noteText) async {
    try {
      final r = await http
          .post(
            Uri.parse(_patientNotesApi),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'PATIENT_UID': patientId,
              'DOCTOR_ID': _currentUserId ?? '',
              'DOCTOR_NAME':
                  _adminName?.replaceAll('د. ', '').trim() ?? '',
              'NOTE_TEXT': noteText.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));
      return r.statusCode == 200 || r.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _updateNote(String noteId, String noteText) async {
    try {
      final r = await http
          .put(
            Uri.parse('$_patientNotesApi/$noteId'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'NOTE_TEXT': noteText.trim()}),
          )
          .timeout(const Duration(seconds: 15));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _deleteNote(String noteId) async {
    try {
      final r = await http
          .delete(Uri.parse('$_patientNotesApi/$noteId'))
          .timeout(const Duration(seconds: 15));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _updateProcedure(
      String id, Map<String, String> data) async {
    try {
      final r = await http
          .put(
            Uri.parse('$_baseApiUrl/API/clinical_procedures/$id'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 30));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<void> _deleteProcedure(
      String id, BuildContext context) async {
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('❌ Error: Invalid procedure ID'),
          backgroundColor: Colors.red));
      return;
    }
    try {
      final r = await http
          .delete(
              Uri.parse('$_baseApiUrl/API/clinical_procedures/$id'))
          .timeout(const Duration(seconds: 30));
      final ok = r.statusCode == 200;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ok
              ? '✅ Procedure deleted successfully'
              : '❌ Failed to delete: ${r.statusCode}'),
          backgroundColor: ok ? Colors.green : Colors.red));
      if (ok) _loadAllExaminations(page: _currentPage);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('❌ Error: $e'),
          backgroundColor: Colors.red));
    }
  }

  // ─────────────────────────────────────────
  // PERMISSIONS
  // ─────────────────────────────────────────

  bool _canEditExamination(Map<String, dynamic> exam) => true;
  bool _canEditProcedure(Map<String, dynamic> procedure) => true;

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
      {String fmt = 'yyyy-MM-dd HH:mm',
      String fallback = 'Not specified'}) {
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
    if (bd == null || bd.isAfter(DateTime.now()))
      return _tr('age_unknown');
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
    else if (bv is int)
      bd = DateTime.fromMillisecondsSinceEpoch(bv);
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
      return (t == '[object Object]' || t.toLowerCase() == 'null')
          ? ''
          : t;
    }
    if (v is Map) {
      for (final key in ['text', 'value', 'notes']) {
        if (v.containsKey(key) && v[key] != null)
          return v[key].toString().trim();
      }
      return '';
    }
    if (v is List)
      return v.isEmpty
          ? ''
          : v.join(', ').trim();
    try {
      final s = v.toString().trim();
      return (s == '[object Object]' ||
              s == '{}' ||
              s.toLowerCase() == 'null')
          ? ''
          : s;
    } catch (_) {
      return '';
    }
  }

  String _normalizeKey(String key) =>
      key.replaceAll(RegExp(r'[_\- ]'), '').toLowerCase();

  String _formatFieldName(String key) {
    final s = key
        .replaceAll('_', ' ')
        .replaceAll(RegExp(r'(?<=[a-z0-9])(?=[A-Z])'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return s.split(' ').map((w) {
      if (w.isEmpty || w == w.toUpperCase()) return w;
      return '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}';
    }).where((s) => s.isNotEmpty).join(' ');
  }

  bool _isValidImageUrl(dynamic v) {
    if (v == null) return false;
    final s = v.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null' || s.length < 10)
      return false;
    return s.startsWith('http://') ||
        s.startsWith('https://') ||
        s.contains('res.cloudinary.com');
  }

  List<String> _collectPatientIdentifiers(
      Map<String, dynamic> patient) {
    final ids = <String>{};
    void add(dynamic v) {
      if (v == null) return;
      final s = v.toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null') ids.add(s);
    }

    add(patient['PATIENT_UID'] ?? patient['id']);
    add(patient['patient_uid']);
    add(patient['PATIENT_ID']);
    add(patient['patient_id']);
    add(patient['idNumber'] ?? patient['IDNUMBER']);
    add(patient['PATIENT_ID_NUMBER']);
    add(patient['medicalRecordNo'] ?? patient['MEDICAL_RECORD_NO']);
    return ids.toList();
  }

  List<String> _extractList(dynamic raw) {
    if (raw == null) return [];
    if (raw is List)
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    if (raw is Map) {
      final result = <String>[];
      Map<String, dynamic>.from(raw).forEach((k, v) {
        if (v is List) {
          result.addAll(v
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty));
        } else if (v is Map) {
          Map<String, dynamic>.from(v).forEach((dk, dv) {
            if (_toBool(dv)) result.add(dk.toString().trim());
          });
        } else if (_toBool(v) &&
            !['Heart disease', 'Blood Disease', 'Respiratory disease',
              'Gastrointestinal disease', 'Neurological disease',
              'Renal system', 'Allergy', 'Others'].contains(k)) {
          result.add(k.toString().trim());
        }
      });
      return result.where((e) => e.isNotEmpty).toList();
    }
    if (raw is String) {
      if (raw.trim().isEmpty) return [];
      try {
        return _extractList(json.decode(raw));
      } catch (_) {}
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

  List<Map<String, String>> _parseCategoriesList(dynamic raw) {
    List items = [];
    if (raw is List) {
      items = raw;
    } else if (raw is String) {
      try {
        final p = json.decode(raw);
        if (p is List) items = p;
      } catch (_) {}
    }
    return items
        .whereType<Map>()
        .where((m) => m['name'] != null)
        .map((m) => {
              'name': m['name'].toString(),
              'score': m['score']?.toString() ?? '0',
            })
        .toList();
  }

  Future<List<String>> _getAvailableSupervisors() async {
    final sups = <String>{};
    for (final exam in _filteredExaminations) {
      final procs = exam['clinical_procedures'] as List? ?? [];
      for (final p in procs) {
        if (p is Map && p['supervisor_name'] != null)
          sups.add(p['supervisor_name'].toString().trim());
      }
    }
    return sups.where((s) => s.isNotEmpty).toList()..sort();
  }

  // ─────────────────────────────────────────
  // NAVIGATION
  // ─────────────────────────────────────────

  void _navigateToEditExamination(Map<String, dynamic> patientExam) {
    final patient =
        safeConvertMap(patientExam['patient'] ?? {});
    final examInfo =
        safeConvertMap(patientExam['examination'] ?? {});
    final examId = (patientExam['exam_id'] ??
            examInfo['EXAM_ID'] ??
            examInfo['exam_id'] ??
            '')
        .toString();
    final uid = (patient['PATIENT_UID'] ??
            patient['patient_uid'] ??
            patient['id'] ??
            '')
        .toString();

    if (examId.isEmpty || uid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Error: Missing data - ExamID: $examId, PatientUID: $uid'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4)));
      return;
    }

    Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => edit.EditExaminationAdminPage(
            examId: examId,
            examinationData: examInfo,
            patientData: patient,
            patientUid: uid,
            doctorId: _currentUserId ?? '',
          ),
        )).then(_handleEditReturn);
  }

  Future<void> _handleEditReturn(dynamic result) async {
    await Future.delayed(const Duration(seconds: 3));
    if (!mounted) return;
    await _loadAllExaminations(page: _currentPage);
    if (!mounted) return;
    if (result is Map && result['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Row(children: [
          Icon(Icons.check_circle, color: Colors.white),
          SizedBox(width: 12),
          Text('Examination updated - All data refreshed!'),
        ]),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 3),
      ));
    }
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
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textPrimary)),
            const SizedBox(height: 12),
            ...children,
          ]),
    );
  }

  Widget _buildDetailItem(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: LayoutBuilder(builder: (_, c) {
          if (c.maxWidth < 360) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style:
                          const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(value, softWrap: true),
                ]);
          }
          return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    flex: 2,
                    child: Text(label,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold))),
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
                style:
                    const TextStyle(fontWeight: FontWeight.bold))),
        Expanded(
            flex: 3,
            child: Row(children: [
              Expanded(
                  child: SelectableText(
                      hasValue ? trimmed : _tr('no_number'),
                      maxLines: 1,
                      style: TextStyle(
                          color:
                              hasValue ? textPrimary : textSecondary))),
              IconButton(
                padding:
                    const EdgeInsets.symmetric(horizontal: 4),
                icon: Icon(Icons.copy,
                    size: 18,
                    color: hasValue ? primaryColor : Colors.grey),
                onPressed: hasValue
                    ? () async {
                        await Clipboard.setData(
                            ClipboardData(text: trimmed));
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(
                                content: Text(
                                    '$label ${_tr('copied_to_clipboard')}'),
                                duration:
                                    const Duration(milliseconds: 1200)));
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
                  style: const TextStyle(color: textPrimary),
                  softWrap: true)),
        ]),
      );

  Widget _buildEmptyState(IconData icon, String message) => Center(
        child: Column(children: [
          Icon(icon, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 8),
          Text(message,
              style: TextStyle(
                  color: textSecondary,
                  fontStyle: FontStyle.italic)),
        ]),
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

  Widget _buildKeyValueGrid(Map<String, dynamic> data) {
    return LayoutBuilder(builder: (_, c) {
      Widget col(List<MapEntry<String, dynamic>> entries) =>
          Column(
            children: entries
                .map((e) => Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 12, horizontal: 8),
                      child: Row(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Expanded(
                                flex: 2,
                                child: Text(e.key,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 16))),
                            Expanded(
                                flex: 3,
                                child: Text(
                                    e.value?.toString() ??
                                        'Not specified',
                                    style: TextStyle(
                                        fontSize: 16,
                                        color: Colors.blue[800],
                                        fontWeight:
                                            FontWeight.w500))),
                          ]),
                    ))
                .toList(),
          );

      final entries = data.entries.toList();
      final half = (entries.length / 2).ceil();
      if (c.maxWidth < 600) return col(entries);
      return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: col(entries.sublist(0, half))),
            SizedBox(
                width: c.maxWidth > 1000 ? 24.0 : 16.0),
            Expanded(child: col(entries.sublist(half))),
          ]);
    });
  }

  Widget _buildInfoBox(String text) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.grey[300]!)),
      child: Text(text,
          style: const TextStyle(
              fontSize: 13, color: Color(0xFF333333))));

  Widget _buildBulletList(List<String> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: items
          .map((item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  const Text('• ',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold)),
                  Expanded(
                      child: Text(item,
                          style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF333333)))),
                ]),
              ))
          .toList());

  Widget _buildSectionLabel(String title) => Text(title,
      style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: primaryColor));

  // ─────────────────────────────────────────
  // NETWORK IMAGE BUILDERS
  // ─────────────────────────────────────────

  Widget _buildNetworkImage(String url, {bool showErrorUrl = false}) {
    return Image.network(url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        headers: const {'Accept': 'image/*'},
        loadingBuilder: (_, child, p) => p == null
            ? child
            : Center(
                child: CircularProgressIndicator(
                    value: p.expectedTotalBytes != null
                        ? p.cumulativeBytesLoaded /
                            p.expectedTotalBytes!
                        : null)),
        errorBuilder: (_, __, ___) => Center(
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                  Icon(Icons.error_outline,
                      size: 30, color: Colors.red[300]),
                  const SizedBox(height: 4),
                  Text('Load Failed',
                      style: TextStyle(
                          fontSize: 10, color: Colors.red[400])),
                  if (showErrorUrl) ...[
                    const SizedBox(height: 4),
                    Text(
                        url.length > 40
                            ? '${url.substring(0, 40)}…'
                            : url,
                        style: const TextStyle(
                            fontSize: 8,
                            color: Colors.white70),
                        textAlign: TextAlign.center),
                  ],
                ])));
  }

  // ─────────────────────────────────────────
  // ★ IMPROVED IMAGE VIEWER — Zoom + Pan + Rotate
  // ─────────────────────────────────────────

  void _showImageDialog(BuildContext context, String imageUrl, String title) {
    if (imageUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No image available')));
      return;
    }
    Navigator.push(
      context,
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.black87,
        pageBuilder: (_, __, ___) =>
            _ImageViewerPage(imageUrl: imageUrl, title: title),
      ),
    );
  }

  // ─────────────────────────────────────────
  // PATIENT IMAGES
  // ─────────────────────────────────────────

  Widget _buildAllPatientImages(Map<String, dynamic> patient) {
    final images = <Map<String, String>>[];
    for (final entry in [
      ['IDIMAGE', 'idImage', 'ID Card'],
      ['IQRAR', 'iqrar', 'Iqrar Document'],
    ]) {
      final url = patient[entry[0]] ?? patient[entry[1]];
      if (_isValidImageUrl(url))
        images
            .add({'title': entry[2], 'url': url.toString()});
    }

    if (images.isEmpty)
      return _buildIdImagePlaceholder('No images available',
          showHelp: true);

    return Column(children: [
      Text('Patient Documents & Images',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primaryColor)),
      const SizedBox(height: 16),
      Wrap(
          spacing: 16,
          runSpacing: 16,
          children: images
              .map((img) => Column(children: [
                    GestureDetector(
                      onTap: () => _showImageDialog(
                          context, img['url']!, img['title']!),
                      child: Container(
                        width: 120,
                        height: 100,
                        decoration: BoxDecoration(
                            border:
                                Border.all(color: primaryColor),
                            borderRadius:
                                BorderRadius.circular(8)),
                        child: ClipRRect(
                            borderRadius:
                                BorderRadius.circular(8),
                            child: _buildNetworkImage(
                                img['url']!)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(img['title']!,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: primaryColor)),
                  ]))
              .toList()),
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
                            child: _buildNetworkImage(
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

  Widget _buildIdImagePlaceholder(String message,
      {bool showHelp = false}) =>
      Column(children: [
        const Text('ID Image',
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: showHelp
              ? () => _showIdImageHelpDialog(context)
              : null,
          child: Container(
            width: 200,
            height: 150,
            decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
                color: Colors.grey[100]),
            child: Center(
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                  const Icon(Icons.perm_identity,
                      size: 40, color: Colors.grey),
                  const SizedBox(height: 8),
                  const Text('ID Image\nNot Available',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.grey, fontSize: 12)),
                  if (showHelp) ...[
                    const SizedBox(height: 4),
                    const Text('Tap for info',
                        style: TextStyle(
                            color: Colors.blue,
                            fontSize: 10)),
                  ],
                  const SizedBox(height: 4),
                  Text(message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.orange, fontSize: 8)),
                ])),
          ),
        ),
      ]);

  void _showIdImageHelpDialog(BuildContext context) =>
      showDialog(
          context: context,
          builder: (_) => AlertDialog(
                title: const Text('ID Image Information'),
                content: const Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Why is the ID image not showing?'),
                      SizedBox(height: 12),
                      Text('• No image uploaded for this patient'),
                      Text('• Image path not stored in database'),
                      Text('• Network connection issue'),
                      Text('• Invalid image URL format'),
                      SizedBox(height: 12),
                      Text(
                          'Contact administrator if this is unexpected.'),
                    ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('OK'))
                ],
              ));

  // ─────────────────────────────────────────
  // ASYNC CARDS (FutureBuilder wrappers)
  // ─────────────────────────────────────────

  Widget _buildFutureCard<T>({
    required Future<List<T>> future,
    required String title,
    required IconData emptyIcon,
    required String emptyMessage,
    required Widget Function(List<T>) builder,
  }) {
    return FutureBuilder<List<T>>(
      future: future,
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snap.data ?? [];
        if (items.isEmpty) {
          return _buildDetailSection(
              title: title,
              children: [_buildEmptyState(emptyIcon, emptyMessage)]);
        }
        return _buildDetailSection(
            title: '$title (${items.length})',
            children: [builder(items)]);
      },
    );
  }

  Widget _buildAssignedStudentsCard(
      Map<String, dynamic> patientExam, BuildContext context) {
    final patientId =
        safeConvertMap(patientExam['patient'])['PATIENT_UID']
                ?.toString() ??
            safeConvertMap(patientExam['patient'])['id']?.toString();
    return _buildFutureCard<Map<String, dynamic>>(
      future: _getAssignedStudents(patientId),
      title: _tr('assigned_students'),
      emptyIcon: Icons.school,
      emptyMessage: _tr('no_assigned_students'),
      builder: (students) => _buildScrollableTable(
        columns: const [
          DataColumn(
              label: Text('Student Name',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14))),
          DataColumn(
              label: Text('Assignment Date',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14))),
        ],
        rows: students.map((s) {
          final name =
              (s['full_name'] ?? s['first_name'] ?? '').toString().trim();
          return DataRow(cells: [
            DataCell(Text(
                name.isNotEmpty ? name : 'Unknown Student',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: primaryColor))),
            DataCell(Text(_formatDate(s['assigned_date']),
                style: const TextStyle(fontSize: 12))),
          ]);
        }).toList(),
      ),
    );
  }

  Widget _buildXrayImagesCard(
      Map<String, dynamic> patientExam, BuildContext context) {
    final identifiers = _collectPatientIdentifiers(
        safeConvertMap(patientExam['patient']));
    return _buildFutureCard<Map<String, dynamic>>(
      future: _getXrayImages(identifiers),
      title: _tr('xray_images'),
      emptyIcon: Icons.photo_library,
      emptyMessage: _tr('no_xray_images'),
      builder: (images) => LayoutBuilder(builder: (_, c) {
        final w = c.maxWidth;
        final maxCard = (w < 600
                ? w
                : w >= 1200
                    ? 260.0
                    : w >= 900
                        ? 240.0
                        : 220.0)
            .clamp(180.0, 320.0);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: maxCard,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: w < 600 ? 0.7 : 0.85),
          itemCount: images.length,
          itemBuilder: (_, i) {
            final img = images[i];
            final url = img['image_url'] ?? '';
            final type = img['xray_type'] ?? 'Unknown';
            final student = img['student_name'] ?? '';
            return Card(
              elevation: 2,
              child: InkWell(
                onTap: () => _showImageDialog(context, url, type),
                child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                          child: Container(
                        decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius:
                                const BorderRadius.vertical(
                                    top: Radius.circular(4))),
                        child: url.isEmpty
                            ? Center(
                                child: Icon(Icons.broken_image,
                                    size: 40,
                                    color: Colors.grey[400]))
                            : _buildNetworkImage(url),
                      )),
                      Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(type,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12),
                                  maxLines: 1,
                                  overflow:
                                      TextOverflow.ellipsis),
                              if (student.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text('الطالب: $student',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: primaryColor,
                                        fontWeight:
                                            FontWeight.w600),
                                    maxLines: 1,
                                    overflow:
                                        TextOverflow.ellipsis),
                              ],
                              const SizedBox(height: 2),
                              Text(
                                  _formatDate(
                                      img['uploaded_at']),
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.teal[700],
                                      fontWeight:
                                          FontWeight.w600),
                                  maxLines: 1,
                                  overflow:
                                      TextOverflow.ellipsis),
                            ],
                          )),
                    ]),
              ),
            );
          },
        );
      }),
    );
  }

  Widget _buildPrescriptionsCard(
      Map<String, dynamic> patientExam, BuildContext context) {
    final patientId =
        safeConvertMap(patientExam['patient'])['PATIENT_UID']
                ?.toString() ??
            safeConvertMap(patientExam['patient'])['id']?.toString();
    return _buildFutureCard<Map<String, dynamic>>(
      future: _getPrescriptions(patientId),
      title: _tr('prescriptions'),
      emptyIcon: Icons.medication,
      emptyMessage: _tr('no_prescriptions'),
      builder: (rxs) => _buildScrollableTable(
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
              label: Text('Prescribing Doctor',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14))),
          DataColumn(
              label: Text('Prescription Date',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14))),
        ],
        rows: rxs
            .map((rx) => DataRow(cells: [
                  DataCell(Text(
                      rx['medicine_name'] ?? 'Not specified',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: primaryColor))),
                  DataCell(Text(
                      rx['quantity']?.toString() ??
                          'Not specified',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold))),
                  DataCell(Text(
                      rx['usage_time'] ?? 'Not specified',
                      style: const TextStyle(fontSize: 12))),
                  DataCell(Text(
                      'د. ${rx['doctor_name'] ?? 'Not specified'}',
                      style: const TextStyle(fontSize: 12))),
                  DataCell(Text(
                      _formatDate(rx['prescription_date'],
                          fmt: 'yyyy-MM-dd'),
                      style: const TextStyle(fontSize: 12))),
                ]))
            .toList(),
      ),
    );
  }

  Widget _buildClinicalProceduresCard(
      Map<String, dynamic> patientExam, BuildContext context) {
    final patient =
        safeConvertMap(patientExam['patient']);
    final patientId =
        patient['PATIENT_UID']?.toString() ??
            patient['id']?.toString();
    final patientIdNum =
        patient['idNumber']?.toString() ??
            patient['IDNUMBER']?.toString();
    return _buildFutureCard<Map<String, dynamic>>(
      future: _getClinicalProcedures(patientId, patientIdNum),
      title: _tr('clinical_procedures'),
      emptyIcon: Icons.medical_services,
      emptyMessage: _tr('no_clinical_procedures'),
      builder: (procs) => _buildScrollableTable(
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
              label: Text('Clinic Name',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14))),
          DataColumn(
              label: Text('Student Name',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14))),
          DataColumn(
              label: Text('Supervisor Name',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14))),
          DataColumn(
              label: Text('Actions',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14))),
        ],
        rows: procs.map((p) {
          final canEdit = _canEditProcedure(p);
          return DataRow(cells: [
            DataCell(Text(
                _formatDate(p['date_of_operation'],
                    fmt: 'yyyy-MM-dd'),
                style: const TextStyle(fontSize: 12))),
            DataCell(Text(
                _formatDate(p['date_of_second_visit'],
                    fmt: 'yyyy-MM-dd'),
                style: const TextStyle(fontSize: 12))),
            DataCell(Text(
                p['type_of_operation'] ?? 'Not specified',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: primaryColor))),
            DataCell(Text(p['tooth_no'] ?? 'Not specified',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold))),
            DataCell(Text(
                p['clinic_name'] ?? 'Not specified',
                style: const TextStyle(fontSize: 12))),
            DataCell(Text(
                p['student_name'] ?? 'Not specified',
                style: const TextStyle(fontSize: 12))),
            DataCell(Text(
                p['supervisor_name'] ?? 'Not specified',
                style: const TextStyle(fontSize: 12))),
            DataCell(canEdit
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    Tooltip(
                        message: 'Edit procedure',
                        child: IconButton(
                            icon: const Icon(Icons.edit, size: 20),
                            color: Colors.blue,
                            splashRadius: 20,
                            onPressed: () =>
                                _showEditProcedureDialog(
                                    p, context))),
                    const SizedBox(width: 4),
                    Tooltip(
                        message: 'Delete procedure',
                        child: IconButton(
                            icon: const Icon(Icons.delete,
                                size: 20),
                            color: Colors.red,
                            splashRadius: 20,
                            onPressed: () =>
                                _showDeleteProcedureConfirmation(
                                    p, context))),
                  ])
                : Tooltip(
                    message:
                        'Only the doctor who created this procedure can edit/delete it',
                    child: Icon(Icons.lock_outline,
                        size: 18, color: Colors.grey[400]))),
          ]);
        }).toList(),
      ),
    );
  }

  // ─────────────────────────────────────────
  // SCREENING SECTION BUILDERS
  // ─────────────────────────────────────────

  Widget _buildChiefComplaintCard(Map<String, dynamic> sd) {
    final cc = _safeStr(sd['chiefComplaint'] ??
        sd['chief_complaint'] ??
        sd['ChiefComplaint'] ??
        sd['CHIEF_COMPLAINT']);
    if (cc.isEmpty) return const SizedBox.shrink();
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('B. Chief Complaint',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: primaryColor)),
                const SizedBox(height: 12),
                Text(cc,
                    style: TextStyle(
                        fontSize: 14, color: Colors.blue[700])),
              ])),
    );
  }

  Widget _buildMedicalHistoryTable(Map<String, dynamic> sd) {
    final medicalHistory = safeConvertMap(sd['medicalHistory'] ??
        sd['medical_history'] ??
        sd['MedicalHistory'] ??
        sd['MEDICAL_HISTORY'] ??
        {});
    final questions = _getMedicalHistoryQuestions(medicalHistory);
    if (questions.isEmpty) return const SizedBox.shrink();

    final positiveExplanation = _safeStr(
        sd['positiveAnswersExplanation'] ??
            sd['POSITIVE_ANSWERS_EXPLANATION']);
    final healthProblems =
        _extractList(sd['healthProblems'] ?? sd['HEALTH_PROBLEMS']);
    final medications =
        _extractList(sd['medications'] ?? sd['MEDICATIONS']);
    final medBefore = sd['medicationRequiredBeforeDental'] ??
        sd['medicinrequiredbefore'] ??
        false;
    final smokeOrTobacco =
        sd['smokeOrTobacco'] ?? sd['smokeortobacco'] ?? false;
    final smokeKind =
        _safeStr(sd['smokeKind'] ?? sd['SMOKE_KIND']);
    final smokeFreq =
        _safeStr(sd['smokeFrequency'] ?? sd['SMOKE_FREQUENCY']);

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                            style: TextStyle(
                                fontWeight: FontWeight.bold))),
                    DataColumn(
                        label: Text('Status',
                            style: TextStyle(
                                fontWeight: FontWeight.bold))),
                  ],
                  rows: questions
                      .map((q) => DataRow(cells: [
                            DataCell(Text(q['question']!,
                                style: const TextStyle(
                                    fontWeight:
                                        FontWeight.w500))),
                            DataCell(Text(q['answer']!,
                                style: TextStyle(
                                    color: q['answer'] == 'Yes'
                                        ? Colors.green
                                        : Colors.red,
                                    fontWeight:
                                        FontWeight.bold))),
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
                          border: Border.all(
                              color: Colors.grey[300]!)),
                      child: _buildBulletList(healthProblems)),
                ],
                if (positiveExplanation.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 12),
                  _buildSectionLabel(
                      'Explanation of Positive Answers'),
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
                          border: Border.all(
                              color: Colors.grey[300]!)),
                      child: _buildBulletList(medications)),
                ],
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),
                _buildSectionLabel(
                    'Medication Required Before Dental Procedures'),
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
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 12),
                    _buildSectionLabel('Type of Tobacco/Smoking'),
                    const SizedBox(height: 6),
                    _buildInfoBox(smokeKind),
                    const SizedBox(height: 12),
                  ],
                  if (smokeFreq.isNotEmpty) ...[
                    _buildSectionLabel('Smoking Frequency'),
                    const SizedBox(height: 6),
                    _buildInfoBox(smokeFreq),
                  ],
                ],
              ])),
    );
  }

  Widget _buildDentalHistorySection(Map<String, dynamic> sd) {
    final dh = safeConvertMap(sd['dentalHistory'] ??
        sd['dental_history'] ??
        sd['DentalHistory'] ??
        sd['DENTAL_HISTORY'] ??
        {});
    final questions = _getDentalHistoryQuestions(dh);
    if (questions.isEmpty) return const SizedBox.shrink();
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('D. Dental History',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: primaryColor)),
                const SizedBox(height: 12),
                _buildScrollableTable(
                  columns: const [
                    DataColumn(
                        label: Text('Question',
                            style: TextStyle(
                                fontWeight: FontWeight.bold))),
                    DataColumn(
                        label: Text('Answer',
                            style: TextStyle(
                                fontWeight: FontWeight.bold))),
                  ],
                  rows: questions
                      .map((q) => DataRow(cells: [
                            DataCell(Container(
                                constraints:
                                    const BoxConstraints(
                                        minWidth: 200),
                                child: Text(q['question']!,
                                    style: const TextStyle(
                                        fontWeight:
                                            FontWeight.w500)))),
                            DataCell(Text(q['answer']!,
                                style: TextStyle(
                                    color: q['answer'] == 'Yes'
                                        ? Colors.green
                                        : Colors.red,
                                    fontWeight:
                                        FontWeight.bold))),
                          ]))
                      .toList(),
                ),
              ])),
    );
  }

  Widget _buildOralHealthAssessmentSection(
      Map<String, dynamic> sd) {
    final categories = _parseCategoriesList(sd['categories']);
    final totalScore = sd['totalScore'];
    final advice = _safeStr(
        sd['preventiveAdvice'] ?? sd['PREVENTIVE_ADVICE']);
    if (categories.isEmpty &&
        totalScore == null &&
        advice.isEmpty) return const SizedBox.shrink();

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('E. Oral Health Assessment',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: primaryColor)),
                const SizedBox(height: 12),
                ...categories.map((cat) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                                child: Text(cat['name']!,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        color:
                                            Color(0xFF333333)))),
                            const SizedBox(width: 8),
                            Container(
                                padding:
                                    const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 4),
                                decoration: BoxDecoration(
                                    color: primaryColor
                                        .withOpacity(0.1),
                                    borderRadius:
                                        BorderRadius.circular(4),
                                    border: Border.all(
                                        color: primaryColor
                                            .withOpacity(0.3))),
                                child: Text(
                                    'Score: ${cat['score']}',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight:
                                            FontWeight.bold,
                                        color: Color(
                                            0xFF2A7A94)))),
                          ]),
                    )),
                if (totalScore != null) ...[
                  if (categories.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 8)
                  ],
                  Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Score',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF333333))),
                        Container(
                            padding:
                                const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 6),
                            decoration: BoxDecoration(
                                color: primaryColor
                                    .withOpacity(0.15),
                                borderRadius:
                                    BorderRadius.circular(6),
                                border: Border.all(
                                    color: primaryColor,
                                    width: 1.5)),
                            child: Text(totalScore.toString(),
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        Color(0xFF2A7A94)))),
                      ]),
                ],
                if (advice.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 8),
                  _buildSectionLabel('Preventive Advice'),
                  const SizedBox(height: 8),
                  _buildInfoBox(advice),
                ],
              ])),
    );
  }

  Widget _buildClinicalExaminationSection(
      Map<String, dynamic> examData) {
    final sectionWidgets = <Widget>[];
    _kExamSections.forEach((key, fields) {
      final data = <String, dynamic>{};
      fields.forEach((fk, label) {
        if (examData[fk] != null) data[label] = examData[fk];
      });
      if (data.isEmpty) return;
      if (sectionWidgets.isNotEmpty)
        sectionWidgets.add(const SizedBox(height: 16));
      sectionWidgets.add(Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_kExamSectionTitles[key]!,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: primaryColor)),
            const SizedBox(height: 12),
            _buildKeyValueGrid(data),
          ]));
    });
    if (sectionWidgets.isEmpty) return const SizedBox.shrink();
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('F. Clinical Examination',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: primaryColor)),
                const SizedBox(height: 16),
                ...sectionWidgets,
              ])),
    );
  }

  Widget _buildExamDataTable(Map<String, dynamic> examData) {
    final excluded = {
      ..._kExamSections.values.expand((m) => m.keys),
      'dentalChart',
      'periodontalChart',
      'dentalFormTable',
      'periodontalRisk',
    };
    final other = Map.fromEntries(examData.entries.where((e) =>
        !excluded.contains(e.key) &&
        e.value != null &&
        e.value is! Map &&
        e.value is! List));
    if (other.isEmpty) return const SizedBox.shrink();

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Other Examination Data',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columnSpacing: 20,
                    horizontalMargin: 0,
                    columns: const [
                      DataColumn(
                          label: Text('Field',
                              style: TextStyle(
                                  fontWeight:
                                      FontWeight.bold))),
                      DataColumn(
                          label: Text('Value',
                              style: TextStyle(
                                  fontWeight:
                                      FontWeight.bold))),
                    ],
                    rows: other.entries
                        .map((e) => DataRow(cells: [
                              DataCell(Text(
                                  _formatFieldName(e.key),
                                  style: const TextStyle(
                                      fontWeight:
                                          FontWeight.w500))),
                              DataCell(Text(
                                  e.value?.toString() ?? '',
                                  style: TextStyle(
                                      color:
                                          Colors.blue[700]))),
                            ]))
                        .toList(),
                  ),
                ),
              ])),
    );
  }

  Widget _buildPeriodontalChartTable(
      Map<String, dynamic> pc) {
    if (pc.isEmpty) return const SizedBox.shrink();
    final risk = pc['periodontalRisk'];
    final entries =
        pc.entries.where((e) => e.key != 'periodontalRisk').toList();

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Periodontal Chart (BPE)',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                LayoutBuilder(builder: (_, c) {
                  DataRow perioRow(
                      MapEntry<String, dynamic> e) {
                    final score = e.value?.toString() ?? '0';
                    return DataRow(cells: [
                      DataCell(Text(
                          _kPeriodontalAreaLabels[e.key] ??
                              e.key)),
                      DataCell(Text(score,
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color:
                                  _getScoreColor(score)))),
                    ]);
                  }

                  final cols = const [
                    DataColumn(
                        label: Text('Area',
                            style: TextStyle(
                                fontWeight:
                                    FontWeight.bold))),
                    DataColumn(
                        label: Text('Score',
                            style: TextStyle(
                                fontWeight:
                                    FontWeight.bold))),
                  ];
                  final riskRow = risk != null
                      ? [
                          DataRow(cells: [
                            const DataCell(Text(
                                'Periodontal Risk',
                                style: TextStyle(
                                    fontWeight:
                                        FontWeight.bold))),
                            DataCell(Text(risk.toString(),
                                style: TextStyle(
                                    fontWeight:
                                        FontWeight.bold,
                                    color:
                                        _getPeriodontalRiskColor(
                                            risk)))),
                          ])
                        ]
                      : <DataRow>[];

                  if (c.maxWidth > 800) {
                    final half =
                        (entries.length / 2).ceil();
                    return Row(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Expanded(
                              child: DataTable(
                                  columnSpacing: 20,
                                  horizontalMargin: 0,
                                  columns: cols,
                                  rows: entries
                                      .sublist(0, half)
                                      .map(perioRow)
                                      .toList())),
                          const SizedBox(width: 16),
                          Expanded(
                              child: DataTable(
                                  columnSpacing: 20,
                                  horizontalMargin: 0,
                                  columns: cols,
                                  rows: [
                                    ...entries
                                        .sublist(half)
                                        .map(perioRow),
                                    ...riskRow
                                  ])),
                        ]);
                  }
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                        columnSpacing: 20,
                        horizontalMargin: 0,
                        columns: cols,
                        rows: [
                          ...entries.map(perioRow),
                          ...riskRow
                        ]),
                  );
                }),
              ])),
    );
  }

  Color _getScoreColor(String s) =>
      {'0': Colors.green, '1': Colors.blue, '2': Colors.orange, '3': Colors.orangeAccent, '4': Colors.red}[s] ??
      Colors.grey;

  Color _getPeriodontalRiskColor(dynamic r) {
    final s = r.toString().toLowerCase();
    if (s.contains('high') || s.contains('3')) return Colors.red;
    if (s.contains('medium') || s.contains('2'))
      return Colors.orange;
    if (s.contains('low') || s.contains('1')) return Colors.green;
    return Colors.blue;
  }

  Widget _buildDentalFormDataTable(
      Map<String, dynamic> dfd) {
    if (dfd.isEmpty) return const SizedBox.shrink();
    final result = <String, bool>{};
    dfd.forEach((k, v) {
      final lower = k.toLowerCase();
      if (_kDentalFormFields.containsKey(lower))
        result[_kDentalFormFields[lower]!] = _toBool(v);
    });
    if (result.isEmpty) return const SizedBox.shrink();
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dental Form Data',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: primaryColor)),
                const SizedBox(height: 12),
                DentalFormTableReadOnly(data: result),
              ])),
    );
  }

  Widget _buildDentalChartSection(
      dynamic dentalChart, Map<String, dynamic> patient) {
    final dc = safeConvertMap(dentalChart);
    final conditions = flattenTeethConditions(dc['teethConditions']);
    final isChild = _isChildPatient(patient);
    ToothDisease td(String n) =>
        ToothDisease(number: n, disease: conditions[n]);
    final notes = _safeStr(dc['notes']);

    final upperAdult = [
      ...List.generate(8, (i) => '1${8 - i}'),
      ...List.generate(8, (i) => '2${i + 1}')
    ];
    final lowerAdult = [
      ...List.generate(8, (i) => '4${8 - i}'),
      ...List.generate(8, (i) => '3${i + 1}')
    ];
    const upperChild = [
      '55', '54', '53', '52', '51', '61', '62', '63', '64', '65'
    ];
    const lowerChild = [
      '85', '84', '83', '82', '81', '71', '72', '73', '74', '75'
    ];

    return _buildDetailSection(
        title: _tr('dental_chart'),
        children: [
          _buildChartBanner(Icons.people, Colors.green,
              'Adult Dental Chart (Permanent Teeth) - 16 upper, 16 lower teeth'),
          RepaintBoundary(
              child: DentalChartWidget(
                  upperTeeth: upperAdult.map(td).toList(),
                  lowerTeeth: lowerAdult.map(td).toList())),
          if (isChild) ...[
            const SizedBox(height: 20),
            _buildChartBanner(Icons.child_care, Colors.blue,
                'Child Dental Chart (Primary Teeth) - 10 upper, 10 lower teeth'),
            RepaintBoundary(
                child: DentalChartWidget(
                    upperTeeth: upperChild.map(td).toList(),
                    lowerTeeth: lowerChild.map(td).toList(),
                    isChildChart: true)),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: Colors.amber[50],
                  border: Border.all(color: Colors.amber[200]!),
                  borderRadius: BorderRadius.circular(8)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.note,
                          color: Colors.amber[700], size: 18),
                      const SizedBox(width: 8),
                      Text('Dental Chart Notes:',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.amber[900],
                              fontSize: 13)),
                    ]),
                    const SizedBox(height: 8),
                    Text(notes,
                        style: const TextStyle(
                            height: 1.5, fontSize: 13)),
                  ]),
            ),
          ],
        ]);
  }

  Widget _buildChartBanner(
          IconData icon, MaterialColor color, String text) =>
      Container(
          padding: const EdgeInsets.all(8),
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
              color: color[50],
              borderRadius: BorderRadius.circular(8)),
          child: Row(children: [
            Icon(icon, color: color[700], size: 16),
            const SizedBox(width: 8),
            Expanded(
                child: Text(text,
                    style: TextStyle(
                        color: color[700], fontSize: 12))),
          ]));

  // ─────────────────────────────────────────
  // DATA HELPERS
  // ─────────────────────────────────────────

  List<Map<String, String>> _getDentalHistoryQuestions(
      Map<String, dynamic> dh) {
    final normalizedQ = <String, String>{};
    _kDentalHistoryQuestions
        .forEach((k, v) { normalizedQ[_normalizeKey(k)] = v; });

    final result = <Map<String, String>>[];
    dh.forEach((key, value) {
      if (value == null) return;
      final nk = _normalizeKey(key);
      final question =
          _kDentalHistoryQuestions[key] ?? normalizedQ[nk] ?? key;
      final isOther =
          nk == 'other' || nk.contains('other');
      if (isOther) {
        final t = value.toString().trim().toLowerCase();
        if (t.isNotEmpty &&
            t != '0' &&
            t != 'false' &&
            t != 'no') {
          result.add({
            'question': question,
            'answer': value.toString().trim()
          });
        }
      } else {
        result.add(
            {'question': question, 'answer': _toYesNo(value)});
      }
    });
    return result;
  }

  List<Map<String, String>> _getMedicalHistoryQuestions(
      Map<String, dynamic> mh) {
    final normalizedQ = <String, String>{};
    _kMedicalHistoryQuestions
        .forEach((k, v) { normalizedQ[_normalizeKey(k)] = v; });
    final normalizedMH = <String, dynamic>{};
    mh.forEach((k, v) { normalizedMH[_normalizeKey(k)] = v; });

    final isThreeQ = _kThreeQTemplates.every((t) =>
        (t['keys'] as List<String>).any(normalizedMH.containsKey));
    if (isThreeQ) {
      return _kThreeQTemplates.map((t) {
        dynamic val;
        for (final k in t['keys'] as List<String>) {
          if (normalizedMH.containsKey(k)) {
            val = normalizedMH[k];
            break;
          }
        }
        return {
          'question': t['question'] as String,
          'answer': _toYesNo(val)
        };
      }).toList();
    }

    return mh.entries.where((e) => e.value != null).map((e) {
      final nk = _normalizeKey(e.key);
      if (nk == 'other' || nk.contains('other')) return null;
      return {
        'question': _kMedicalHistoryQuestions[e.key] ??
            normalizedQ[nk] ??
            e.key,
        'answer': _toYesNo(e.value),
      };
    }).whereType<Map<String, String>>().toList();
  }

  // ─────────────────────────────────────────
  // PATIENT DETAILS PAGE
  // ─────────────────────────────────────────

  void _showPatientDetails(
      BuildContext context, Map<String, dynamic> patientExam) async {
    final patient = safeConvertMap(patientExam['patient']);
    final exam = safeConvertMap(patientExam['examination']);
    final doctor = safeConvertMap(patientExam['doctor']);

    final resolvedExamId =
        (exam['EXAM_ID'] ?? exam['exam_id'] ?? exam['examId'])
            ?.toString();
    Map<String, dynamic> fullData = {};
    if ((exam['examData'] == null ||
            (exam['examData'] as Map?)?.isEmpty == true) &&
        resolvedExamId != null) {
      fullData = await _loadFullExam(resolvedExamId);
    }

    final complete = {
      ...exam,
      'examData': fullData['examData'] ?? exam['examData'] ?? {},
      'screening':
          fullData['screening'] ?? exam['screening'] ?? exam['SCREENING_DATA'] ?? {},
      'dentalFormData':
          fullData['dentalFormData'] ?? exam['dentalFormData'] ?? {},
      'notes': fullData['notes'] ?? exam['notes'],
    };

    var examData =
        safeConvertMap(complete['examData'] ?? {});
    final screeningData =
        safeConvertMap(complete['screening'] ?? {});
    final dentalFormData =
        safeConvertMap(complete['dentalFormData'] ?? {});

    if (examData.isEmpty) {
      const skip = {
        'examData', 'screening', 'dentalFormData',
        'timestamp', 'notes', 'EXAM_ID', 'EXAM_DATE', 'DOCTOR_ID'
      };
      exam.forEach((k, v) {
        if (!skip.contains(k)) examData[k] = v;
      });
    }

    final patientIdNumber =
        (patient['idNumber'] ?? patient['IDNUMBER'] ?? '')
            .toString()
            .trim();
    final fullName = _getFullName(patient);
    final patientId =
        (patient['PATIENT_UID'] ?? patient['id'] ?? '').toString();
    final attachments = await _getAttachments(patientId);
    final examDate = exam['timestamp'] != null
        ? DateFormat('yyyy-MM-dd HH:mm').format(
            DateTime.fromMillisecondsSinceEpoch(exam['timestamp']))
        : (exam['EXAM_DATE'] ?? _tr('unknown')).toString();

    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Scaffold(
                  appBar: AppBar(
                    title: Text(_tr('examination_details')),
                    backgroundColor: primaryColor,
                    iconTheme:
                        const IconThemeData(color: Colors.white),
                    actions: [
                      if (_canEditExamination(patientExam))
                        Container(
                          margin: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius:
                                  BorderRadius.circular(8)),
                          child: IconButton(
                              icon: const Icon(Icons.edit,
                                  color: Colors.white),
                              onPressed: () =>
                                  _navigateToEditExamination(
                                      patientExam),
                              tooltip: _tr('edit_examination')),
                        )
                      else
                        Tooltip(
                          message:
                              'Only the doctor who created this examination can edit it',
                          child: Container(
                            margin: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                                color:
                                    Colors.white.withOpacity(0.1),
                                borderRadius:
                                    BorderRadius.circular(8)),
                            child: const Icon(Icons.lock_outline,
                                color: Colors.white, size: 20),
                          ),
                        ),
                    ],
                  ),
                  body: Directionality(
                    textDirection: ui.TextDirection.ltr,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            _buildDetailSection(
                                title:
                                    _tr('patient_information'),
                                children: [
                                  _buildAllPatientImages(patient),
                                  _buildPatientAttachments(attachments),
                                  _buildCopyableDetailItem(
                                      context,
                                      _tr('id_number'),
                                      patientIdNumber),
                                  _buildDetailItem(
                                      _tr('name'), fullName),
                                  _buildDetailItem(
                                      _tr('age'),
                                      _calculateAge(patient[
                                              'birthDate'] ??
                                          patient['BIRTHDATE'])),
                                  _buildDetailItem(
                                      _tr('gender'),
                                      (patient['gender'] ??
                                              patient['GENDER'] ??
                                              _tr('unknown'))
                                          .toString()),
                                  _buildDetailItem(
                                      _tr('phone'),
                                      (patient['phone'] ??
                                              patient['PHONE'] ??
                                              _tr('no_number'))
                                          .toString()),
                                ]),
                            _buildDetailSection(
                                title: _tr(
                                    'examination_information'),
                                children: [
                                  _buildDetailItem(
                                      _tr('examining_doctor'),
                                      'د. ${doctor['name'] ?? doctor['FULL_NAME'] ?? _tr('unknown')}'),
                                  _buildDetailItem(
                                      _tr('examination_date'),
                                      examDate),
                                ]),
                            _buildAssignedStudentsCard(
                                patientExam, context),
                            _buildGeneralNotesCard(
                                patientId: (patient[
                                            'PATIENT_UID'] ??
                                        patient['id'] ??
                                        '')
                                    .toString(),
                                context: context),
                            if (screeningData.isNotEmpty)
                              _buildChiefComplaintCard(
                                  screeningData),
                            if (screeningData.isNotEmpty)
                              _buildMedicalHistoryTable(
                                  screeningData),
                            if (screeningData.isNotEmpty)
                              _buildDentalHistorySection(
                                  screeningData),
                            if (screeningData.isNotEmpty)
                              _buildOralHealthAssessmentSection(
                                  screeningData),
                            if (examData.isNotEmpty)
                              _buildClinicalExaminationSection(
                                  examData),
                            if (examData.isNotEmpty)
                              _buildExamDataTable(examData),
                            if (examData['periodontalChart']
                                is Map)
                              _buildPeriodontalChartTable(
                                  examData['periodontalChart']
                                      as Map<String, dynamic>),
                            if (dentalFormData.isNotEmpty)
                              _buildDentalFormDataTable(
                                  dentalFormData),
                            if (examData['dentalChart'] != null)
                              _buildDentalChartSection(
                                  examData['dentalChart'],
                                  patient),
                            _buildPrescriptionsCard(
                                patientExam, context),
                            _buildClinicalProceduresCard(
                                patientExam, context),
                            _buildXrayImagesCard(
                                patientExam, context),
                            if (examData.isEmpty &&
                                screeningData.isEmpty &&
                                dentalFormData.isEmpty)
                              _buildDetailSection(
                                  title: 'Examination Data',
                                  children: [
                                    Center(
                                        child: Column(
                                            children: [
                                          Icon(
                                              Icons.info_outline,
                                              size: 48,
                                              color: Colors
                                                  .grey[400]),
                                          const SizedBox(
                                              height: 8),
                                          Text(
                                              'No detailed examination data available',
                                              style: TextStyle(
                                                  color:
                                                      textSecondary,
                                                  fontStyle:
                                                      FontStyle
                                                          .italic)),
                                          const SizedBox(
                                              height: 8),
                                          Text(
                                              'Data might be in different format',
                                              style: TextStyle(
                                                  color: Colors
                                                      .grey[500],
                                                  fontSize: 12)),
                                        ])),
                                  ]),
                          ]),
                    ),
                  ),
                )));
  }

  // ─────────────────────────────────────────
  // GENERAL NOTES CARD
  // ─────────────────────────────────────────

  Widget _buildGeneralNotesCard(
      {required String patientId, required BuildContext context}) {
    return _GeneralNotesSection(
      patientId: patientId,
      currentUserId: _currentUserId ?? '',
      getNotes: _getNotes,
      addNote: _addNote,
      updateNote: _updateNote,
      deleteNote: _deleteNote,
      primaryColor: primaryColor,
      cardColor: cardColor,
      borderColor: borderColor,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
    );
  }

  // ─────────────────────────────────────────
  // CLINICAL PROCEDURES – EDIT / DELETE
  // ─────────────────────────────────────────

  void _showEditProcedureDialog(
      Map<String, dynamic> procedure, BuildContext context) {
    final typeCtrl =
        TextEditingController(text: procedure['type_of_operation'] ?? '');
    final toothCtrl =
        TextEditingController(text: procedure['tooth_no'] ?? '');
    final clinicCtrl =
        TextEditingController(text: procedure['clinic_name'] ?? '');
    final patientCtrl =
        TextEditingController(text: procedure['patient_name'] ?? '');
    final studentSearchCtrl = TextEditingController();

    String? selectedStudent = procedure['student_name'];
    String? selectedSupervisor = procedure['supervisor_name'];
    DateTime? opDate, nextDate;
    try {
      if (procedure['date_of_operation'] != null)
        opDate = DateTime.parse(procedure['date_of_operation']);
    } catch (_) {}
    try {
      if (procedure['date_of_second_visit'] != null)
        nextDate =
            DateTime.parse(procedure['date_of_second_visit']);
    } catch (_) {}

    List<Map<String, dynamic>> assignedStudents = [],
        filteredStudents = [];
    bool isLoadingStudents = false, isSaving = false;

    showDialog(
        context: context,
        builder: (dCtx) =>
            StatefulBuilder(builder: (ctx, setDlgState) {
              Future<void> loadStudents() async {
                if (assignedStudents.isNotEmpty) return;
                setDlgState(() => isLoadingStudents = true);
                final patId =
                    procedure['patient_id']?.toString() ?? '';
                if (patId.isEmpty) {
                  setDlgState(() => isLoadingStudents = false);
                  return;
                }
                try {
                  final r = await http
                      .get(Uri.parse(
                          '$_baseApiUrl/API/patient_assignments/$patId'))
                      .timeout(const Duration(seconds: 10));
                  if (r.statusCode == 200) {
                    final data = json.decode(r.body);
                    if (data is List) {
                      final students =
                          data.whereType<Map>().map((m) => {
                                'id': m['STUDENT_ID']
                                        ?.toString() ??
                                    '',
                                'fullName':
                                    m['FULL_NAME']?.toString() ??
                                        '',
                                'universityId': m[
                                            'STUDENT_UNIVERSITY_ID']
                                        ?.toString() ??
                                    '',
                                'assigned_date':
                                    m['ASSIGNED_DATE']
                                            ?.toString() ??
                                        '',
                              }).toList();

                      // ترتيب حسب تاريخ الإضافة من الأقدم للأحدث
                      students.sort((a, b) {
                        final dateA = a['assigned_date'] ?? '';
                        final dateB = b['assigned_date'] ?? '';
                        if (dateA.isEmpty && dateB.isEmpty)
                          return 0;
                        if (dateA.isEmpty) return 1;
                        if (dateB.isEmpty) return -1;
                        return dateA.compareTo(dateB);
                      });

                      setDlgState(() {
                        assignedStudents = students;
                        filteredStudents = students;
                      });
                    }
                  }
                } catch (_) {}
                setDlgState(() => isLoadingStudents = false);
              }

              WidgetsBinding.instance
                  .addPostFrameCallback((_) => loadStudents());

              void searchStudents(String q) {
                final low = q.toLowerCase();
                setDlgState(() => filteredStudents = q.isEmpty
                    ? assignedStudents
                    : assignedStudents
                        .where((s) =>
                            (s['fullName']?.toLowerCase() ?? '')
                                .contains(low) ||
                            (s['universityId']?.toLowerCase() ??
                                    '')
                                .contains(low))
                        .toList());
              }

              Widget datePicker(String label, DateTime? date,
                      void Function(DateTime) onPick) =>
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                          context: ctx,
                          initialDate: date ?? DateTime.now(),
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100));
                      if (picked != null) onPick(picked);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                          border:
                              Border.all(color: Colors.grey),
                          borderRadius:
                              BorderRadius.circular(8)),
                      child: Row(children: [
                        Icon(Icons.calendar_today,
                            color: primaryColor, size: 20),
                        const SizedBox(width: 12),
                        Text(
                            date != null
                                ? DateFormat('yyyy-MM-dd')
                                    .format(date)
                                : label,
                            style: TextStyle(
                                color: date != null
                                    ? Colors.black
                                    : Colors.grey[500],
                                fontSize: 14)),
                      ]),
                    ),
                  );

              Widget field(TextEditingController ctrl,
                      String label, IconData icon,
                      {bool enabled = true}) =>
                  TextField(
                    controller: ctrl,
                    enabled: enabled,
                    decoration: InputDecoration(
                        labelText: label,
                        prefixIcon: Icon(icon, color: primaryColor),
                        border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(8)),
                        contentPadding:
                            const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                        filled: !enabled,
                        fillColor: !enabled
                            ? Colors.grey[100]
                            : null),
                  );

              return AlertDialog(
                title: const Text('✏️ Edit Clinical Procedure'),
                contentPadding: const EdgeInsets.all(20),
                content: SingleChildScrollView(
                  child: SizedBox(
                    width:
                        MediaQuery.of(ctx).size.width * 0.8,
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          field(patientCtrl, 'Patient Name',
                              Icons.person_outline,
                              enabled: false),
                          const SizedBox(height: 12),
                          field(clinicCtrl, 'Clinic Name',
                              Icons.local_hospital),
                          const SizedBox(height: 12),
                          datePicker('Date of Operation',
                              opDate,
                              (d) => setDlgState(
                                  () => opDate = d)),
                          const SizedBox(height: 12),
                          datePicker('Date of Second Visit',
                              nextDate,
                              (d) => setDlgState(
                                  () => nextDate = d)),
                          const SizedBox(height: 12),
                          field(typeCtrl, 'Type of Operation',
                              Icons.medical_services),
                          const SizedBox(height: 12),
                          field(toothCtrl, 'Tooth Number',
                              Icons.favorite),
                          const SizedBox(height: 12),
                          if (isLoadingStudents)
                            const Padding(
                                padding: EdgeInsets.all(8),
                                child: Row(children: [
                                  SizedBox(
                                      width: 16,
                                      height: 16,
                                      child:
                                          CircularProgressIndicator(
                                              strokeWidth: 2)),
                                  SizedBox(width: 8),
                                  Text('Loading students...',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey)),
                                ]))
                          else ...[
                            TextField(
                              controller: studentSearchCtrl,
                              onChanged: searchStudents,
                              decoration: InputDecoration(
                                  labelText:
                                      'Search Student (Name or University ID)',
                                  prefixIcon: const Icon(
                                      Icons.school),
                                  border: OutlineInputBorder(
                                      borderRadius:
                                          BorderRadius.circular(
                                              8)),
                                  suffixIcon: studentSearchCtrl
                                          .text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(
                                              Icons.clear),
                                          onPressed: () {
                                            studentSearchCtrl
                                                .clear();
                                            searchStudents('');
                                          })
                                      : null),
                            ),
                            if (filteredStudents
                                .isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Container(
                                constraints:
                                    const BoxConstraints(
                                        maxHeight: 200),
                                decoration: BoxDecoration(
                                    border: Border.all(
                                        color:
                                            Colors.grey[300]!),
                                    borderRadius:
                                        BorderRadius.circular(
                                            8)),
                                child: ListView(
                                    shrinkWrap: true,
                                    children: filteredStudents
                                        .map((s) {
                                      final name =
                                          s['fullName'] ??
                                              'Unknown';
                                      final uid =
                                          s['universityId'] ??
                                              '';
                                      final sel =
                                          selectedStudent ==
                                              name;
                                      return ListTile(
                                        dense: true,
                                        selected: sel,
                                        selectedTileColor:
                                            Colors.blue[50],
                                        leading: Icon(
                                            sel
                                                ? Icons
                                                    .check_circle
                                                : Icons.school,
                                            color: sel
                                                ? Colors.blue
                                                : Colors.grey),
                                        title: Text(name,
                                            style: const TextStyle(
                                                fontWeight:
                                                    FontWeight
                                                        .w500)),
                                        subtitle: Text(
                                            'ID: $uid',
                                            style: const TextStyle(
                                                fontSize: 12)),
                                        onTap: () =>
                                            setDlgState(() {
                                          selectedStudent =
                                              name;
                                          studentSearchCtrl
                                              .clear();
                                          searchStudents('');
                                        }),
                                      );
                                    }).toList()),
                              ),
                            ],
                            if (selectedStudent?.isNotEmpty ==
                                true) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding:
                                    const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                    color: Colors.blue[50],
                                    border: Border.all(
                                        color: Colors.blue),
                                    borderRadius:
                                        BorderRadius.circular(
                                            8)),
                                child: Row(children: [
                                  const Icon(
                                      Icons.check_circle,
                                      color: Colors.blue,
                                      size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                      child: Text(
                                          'Selected: $selectedStudent',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight:
                                                  FontWeight
                                                      .w500))),
                                ]),
                              ),
                            ],
                          ],
                          const SizedBox(height: 12),
                          FutureBuilder<List<String>>(
                            future:
                                _getAvailableSupervisors(),
                            builder: (_, snap) {
                              final sups = snap.data ?? [];
                              return Container(
                                padding:
                                    const EdgeInsets.symmetric(
                                        horizontal: 16),
                                decoration: BoxDecoration(
                                    border: Border.all(
                                        color: Colors.grey),
                                    borderRadius:
                                        BorderRadius.circular(
                                            8)),
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  underline: const SizedBox(),
                                  hint: Row(children: [
                                    Icon(
                                        Icons
                                            .supervisor_account,
                                        color: primaryColor,
                                        size: 20),
                                    const SizedBox(width: 12),
                                    Text('Supervisor Name',
                                        style: TextStyle(
                                            color:
                                                Colors.grey[500])),
                                  ]),
                                  value: sups.contains(
                                          selectedSupervisor)
                                      ? selectedSupervisor
                                      : null,
                                  items: sups
                                      .map((s) =>
                                          DropdownMenuItem(
                                              value: s,
                                              child: Text(s)))
                                      .toList(),
                                  onChanged: (v) => setDlgState(
                                      () =>
                                          selectedSupervisor =
                                              v),
                                ),
                              );
                            },
                          ),
                        ]),
                  ),
                ),
                actions: [
                  TextButton(
                      onPressed:
                          isSaving ? null : () => Navigator.pop(ctx),
                      child: const Text('Cancel')),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor),
                    onPressed: isSaving
                        ? null
                        : () async {
                            setDlgState(
                                () => isSaving = true);
                            final ok = await _updateProcedure(
                                procedure['procedure_id'] ?? '',
                                {
                                  'PATIENT_NAME':
                                      patientCtrl.text.trim(),
                                  'CLINIC_NAME':
                                      clinicCtrl.text.trim(),
                                  'DATE_OF_OPERATION': opDate !=
                                          null
                                      ? DateFormat('yyyy-MM-dd')
                                          .format(opDate!)
                                      : '',
                                  'DATE_OF_SECOND_VISIT':
                                      nextDate != null
                                          ? DateFormat(
                                                  'yyyy-MM-dd')
                                              .format(nextDate!)
                                          : '',
                                  'TYPE_OF_OPERATION':
                                      typeCtrl.text.trim(),
                                  'TOOTH_NO':
                                      toothCtrl.text.trim(),
                                  'STUDENT_NAME':
                                      selectedStudent ?? '',
                                  'SUPERVISOR_NAME':
                                      selectedSupervisor ?? '',
                                });
                            if (mounted) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(
                                      content: Text(ok
                                          ? '✅ Procedure updated successfully'
                                          : '❌ Failed to update procedure'),
                                      backgroundColor: ok
                                          ? Colors.green
                                          : Colors.red,
                                      duration: const Duration(
                                          seconds: 2)));
                              if (ok)
                                _loadAllExaminations(
                                    page: _currentPage);
                            }
                          },
                    child: isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation(
                                        Colors.white)))
                        : const Text('Save Changes',
                            style:
                                TextStyle(color: Colors.white)),
                  ),
                ],
              );
            }));
  }

  void _showDeleteProcedureConfirmation(
      Map<String, dynamic> procedure, BuildContext context) {
    showDialog(
        context: context,
        builder: (_) => AlertDialog(
              title:
                  const Text('⚠️ Delete Clinical Procedure'),
              content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                        'Are you sure you want to delete this clinical procedure? This action cannot be undone.',
                        style: TextStyle(color: Colors.red)),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: Colors.red[50],
                          border: Border.all(
                              color: Colors.red[200]!),
                          borderRadius:
                              BorderRadius.circular(8)),
                      child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                                'Patient: ${procedure['patient_name'] ?? 'Unknown'}',
                                style: const TextStyle(
                                    fontWeight:
                                        FontWeight.w500)),
                            const SizedBox(height: 4),
                            Text(
                                'Tooth #: ${procedure['tooth_no'] ?? 'N/A'}',
                                style: const TextStyle(
                                    fontWeight:
                                        FontWeight.w500)),
                            const SizedBox(height: 4),
                            Text(
                                'Type: ${procedure['type_of_operation'] ?? 'Unknown'}',
                                style: const TextStyle(
                                    fontWeight:
                                        FontWeight.w500)),
                          ]),
                    ),
                  ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red),
                  onPressed: () async {
                    Navigator.pop(context);
                    await _deleteProcedure(
                        procedure['procedure_id'] ?? '',
                        context);
                  },
                  child: const Text('Delete',
                      style: TextStyle(color: Colors.white)),
                ),
              ],
            ));
  }

  // ─────────────────────────────────────────
  // ADVANCED FILTER PANEL
  // ─────────────────────────────────────────

  Widget _buildAdvancedFilterPanel() {
    final Map<String, List<Map<String, String>>> groups = {};
    for (final field in kDentalFormFilterFields) {
      groups.putIfAbsent(field['group']!, () => []).add(field);
    }
    final activeCount = _activeFilters.length;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () =>
            setState(() => _filterPanelOpen = !_filterPanelOpen),
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: activeCount > 0
                ? primaryColor.withOpacity(0.12)
                : Colors.white,
            border: Border.all(
                color: activeCount > 0
                    ? primaryColor
                    : Colors.grey.shade300,
                width: activeCount > 0 ? 1.5 : 1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(children: [
            Icon(Icons.filter_list_rounded,
                color: activeCount > 0
                    ? primaryColor
                    : Colors.grey.shade600,
                size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                activeCount > 0
                    ? 'Dental Form Filter ($activeCount active)'
                    : 'Dental Form Filter',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: activeCount > 0
                        ? primaryColor
                        : textSecondary),
              ),
            ),
            if (activeCount > 0) ...[
              Wrap(
                spacing: 4,
                children: _activeFilters.take(3).map((k) {
                  final label = kDentalFormFilterFields
                      .firstWhere((f) => f['key'] == k,
                          orElse: () => {'label': k})['label']!;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: primaryColor,
                        borderRadius:
                            BorderRadius.circular(20)),
                    child: Text(label,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600)),
                  );
                }).toList(),
              ),
              if (activeCount > 3)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text('+${activeCount - 3}',
                      style: TextStyle(
                          fontSize: 11,
                          color: primaryColor,
                          fontWeight: FontWeight.bold)),
                ),
              const SizedBox(width: 4),
            ],
            Icon(
                _filterPanelOpen
                    ? Icons.expand_less
                    : Icons.expand_more,
                color: activeCount > 0
                    ? primaryColor
                    : Colors.grey.shade600,
                size: 20),
          ]),
        ),
      ),
      AnimatedCrossFade(
        duration: const Duration(milliseconds: 250),
        crossFadeState: _filterPanelOpen
            ? CrossFadeState.showSecond
            : CrossFadeState.showFirst,
        firstChild: const SizedBox.shrink(),
        secondChild: Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2))
            ],
          ),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Filter by Dental Form Fields',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: textPrimary)),
                      if (activeCount > 0)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                              foregroundColor: Colors.red,
                              padding:
                                  const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize:
                                  MaterialTapTargetSize
                                      .shrinkWrap),
                          onPressed: _clearAllFilters,
                          icon: const Icon(Icons.clear_all,
                              size: 16),
                          label: const Text('Clear All',
                              style:
                                  TextStyle(fontSize: 12)),
                        ),
                    ]),
                const SizedBox(height: 4),
                Text(
                    'Show only patients that match ALL selected criteria (AND logic)',
                    style: TextStyle(
                        fontSize: 11,
                        color: textSecondary,
                        fontStyle: FontStyle.italic)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.1),
                      borderRadius:
                          BorderRadius.circular(20)),
                  child: Text(
                    '${_displayedExaminations.length} patient(s) match current filters',
                    style: TextStyle(
                        fontSize: 12,
                        color: primaryColor,
                        fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 14),
                ...groups.entries
                    .map((e) =>
                        _buildFilterGroup(e.key, e.value)),
              ]),
        ),
      ),
    ]);
  }

  Widget _buildFilterGroup(
      String groupName, List<Map<String, String>> fields) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(
                  horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6)),
              child: Text(groupName,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: primaryColor)),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: fields.map((field) {
                final key = field['key']!;
                final label = field['label']!;
                final isActive = _activeFilters.contains(key);
                final matchCount =
                    _filteredExaminations.where((exam) {
                  return _getDentalFormBools(exam)[key] == true;
                }).length;

                return GestureDetector(
                  onTap: () => _toggleFilter(key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isActive
                          ? primaryColor
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: isActive
                              ? primaryColor
                              : Colors.grey.shade300,
                          width: isActive ? 1.5 : 1),
                    ),
                    child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isActive) ...[
                            const Icon(Icons.check,
                                size: 13,
                                color: Colors.white),
                            const SizedBox(width: 4)
                          ],
                          Text(label,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isActive
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isActive
                                      ? Colors.white
                                      : textPrimary)),
                          const SizedBox(width: 5),
                          Container(
                            padding:
                                const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1),
                            decoration: BoxDecoration(
                                color: isActive
                                    ? Colors.white
                                        .withOpacity(0.25)
                                    : primaryColor
                                        .withOpacity(0.12),
                                borderRadius:
                                    BorderRadius.circular(10)),
                            child: Text('$matchCount',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isActive
                                        ? Colors.white
                                        : primaryColor)),
                          ),
                        ]),
                  ),
                );
              }).toList(),
            ),
          ]),
    );
  }

  // ─────────────────────────────────────────
  // PAGINATION
  // ─────────────────────────────────────────

  Widget _buildPaginationControls() {
    if (_totalPages <= 1) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(
          vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
          color: Colors.white,
          border:
              Border(top: BorderSide(color: borderColor))),
      child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
                icon: const Icon(Icons.first_page),
                color: primaryColor,
                tooltip: 'First page',
                onPressed:
                    _currentPage > 1 ? () => _goToPage(1) : null),
            IconButton(
                icon: const Icon(Icons.chevron_left),
                color: primaryColor,
                tooltip: 'Previous',
                onPressed: _currentPage > 1
                    ? () => _goToPage(_currentPage - 1)
                    : null),
            ..._buildPageNumbers(),
            IconButton(
                icon: const Icon(Icons.chevron_right),
                color: primaryColor,
                tooltip: 'Next',
                onPressed: _currentPage < _totalPages
                    ? () => _goToPage(_currentPage + 1)
                    : null),
            IconButton(
                icon: const Icon(Icons.last_page),
                color: primaryColor,
                tooltip: 'Last page',
                onPressed: _currentPage < _totalPages
                    ? () => _goToPage(_totalPages)
                    : null),
          ]),
    );
  }

  List<Widget> _buildPageNumbers() {
    final pages = <Widget>[];
    int start = (_currentPage - 2).clamp(1, _totalPages);
    int end = (start + 4).clamp(1, _totalPages);
    start = (end - 4).clamp(1, _totalPages);

    if (start > 1) {
      pages.add(_pageButton(1));
      if (start > 2)
        pages.add(const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text('…',
                style: TextStyle(color: Colors.grey))));
    }
    for (int i = start; i <= end; i++) pages.add(_pageButton(i));
    if (end < _totalPages) {
      if (end < _totalPages - 1)
        pages.add(const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text('…',
                style: TextStyle(color: Colors.grey))));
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
        padding: const EdgeInsets.symmetric(
            horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: isActive ? primaryColor : Colors.transparent,
            border: Border.all(
                color: isActive
                    ? primaryColor
                    : Colors.grey.shade300),
            borderRadius: BorderRadius.circular(6)),
        child: Text('$page',
            style: TextStyle(
                color:
                    isActive ? Colors.white : textPrimary,
                fontWeight: isActive
                    ? FontWeight.bold
                    : FontWeight.normal,
                fontSize: 13)),
      ),
    );
  }

  Widget _buildResultsInfo() {
    final displayed = _displayedExaminations;
    if (_isLoading ||
        _totalCount == 0 ||
        displayed.isEmpty) return const SizedBox.shrink();
    final start = ((_currentPage - 1) * _pageSize) + 1;
    final end =
        (start + displayed.length - 1).clamp(0, _totalCount);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
          'Showing $start–$end of $_totalCount examinations',
          style: const TextStyle(
              fontSize: 12, color: textSecondary)),
    );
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
                  icon: const Icon(Icons.refresh,
                      color: Colors.white),
                  onPressed: () => _loadAllExaminations(page: 1)),
            ],
          ),
          drawer: AdminSidebar(
            primaryColor: primaryColor,
            accentColor: const Color(0xFF4AB8D8),
            userName: _adminName ?? 'Admin',
            userImageUrl: _adminImageUrl,
            onLogout: () async =>
                logoutAndNavigateToLogin(context),
            parentContext: context,
            userRole: 'admin',
          ),
          body: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_hasError) {
      return Center(
          child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
            Text(_tr('error_loading')),
            const SizedBox(height: 16),
            ElevatedButton(
                onPressed: () => _loadAllExaminations(page: 1),
                child: Text(_tr('retry'))),
          ]));
    }

    final displayed = _displayedExaminations;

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
                              _loadAllExaminations(page: 1);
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
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: _buildAdvancedFilterPanel(),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: 16, vertical: 6),
        child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildResultsInfo(),
              if (_totalPages > 1)
                Text('Page $_currentPage of $_totalPages',
                    style: const TextStyle(
                        fontSize: 12, color: textSecondary)),
            ]),
      ),
      Expanded(
        child: displayed.isEmpty
            ? Center(
                child: Column(
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children: [
                  Icon(Icons.search_off,
                      size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 12),
                  Text(
                    _activeFilters.isNotEmpty
                        ? 'No patients match the selected filters'
                        : _tr('no_patients'),
                    style: const TextStyle(
                        color: textSecondary, fontSize: 15),
                    textAlign: TextAlign.center,
                  ),
                  if (_activeFilters.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                        onPressed: _clearAllFilters,
                        icon: const Icon(Icons.clear),
                        label: const Text('Clear Filters')),
                  ],
                ]))
            : RefreshIndicator(
                onRefresh: () =>
                    _loadAllExaminations(page: _currentPage),
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16),
                  itemCount: displayed.length,
                  itemBuilder: (_, i) =>
                      _buildPatientCard(displayed[i], context),
                ),
              ),
      ),
      _buildPaginationControls(),
    ]);
  }

  Widget _buildPatientCard(
      Map<String, dynamic> patientExam, BuildContext context) {
    final patient =
        safeConvertMap(patientExam['patient']);
    final exam = safeConvertMap(patientExam['examination']);
    final doctor = safeConvertMap(patientExam['doctor']);
    final fullName = _getFullName(patient);
    final phone =
        patient['phone'] ?? patient['PHONE'] ?? _tr('no_number');
    final age = _calculateAge(
        patient['birthDate'] ?? patient['BIRTHDATE']);
    final examDate = exam['timestamp'] != null
        ? DateFormat('yyyy-MM-dd HH:mm').format(
            DateTime.fromMillisecondsSinceEpoch(exam['timestamp']))
        : _tr('unknown');

    final dentalBools = _getDentalFormBools(patientExam);
    final activeTags = kDentalFormFilterFields
        .where((f) => dentalBools[f['key']] == true)
        .map((f) => f['label']!)
        .toList();

    return Card(
      margin: const EdgeInsets.symmetric(
          horizontal: 0, vertical: 8),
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
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                            child: Text(
                                fullName.isNotEmpty
                                    ? fullName
                                    : _tr('unknown'),
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: textPrimary))),
                        if (_canEditExamination(patientExam))
                          Container(
                            decoration: BoxDecoration(
                                color: primaryColor
                                    .withOpacity(0.1),
                                borderRadius:
                                    BorderRadius.circular(8)),
                            child: IconButton(
                                icon: Icon(Icons.edit,
                                    color: primaryColor,
                                    size: 20),
                                onPressed: () =>
                                    _navigateToEditExamination(
                                        patientExam),
                                tooltip:
                                    _tr('edit_examination')),
                          ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_ios,
                            size: 16, color: textSecondary),
                      ]),
                  const SizedBox(height: 12),
                  _buildInfoRow(Icons.person,
                      '${_tr('age')}: $age'),
                  _buildInfoRow(Icons.phone,
                      '${_tr('phone')}: $phone'),
                  _buildInfoRow(Icons.calendar_today,
                      '${_tr('examination_date')}: $examDate'),
                  _buildInfoRow(
                      Icons.medical_services,
                      '${_tr('examining_doctor')}: د. ${doctor['name'] ?? doctor['FULL_NAME'] ?? _tr('unknown')}'),
                  if (activeTags.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: activeTags
                            .map((tag) => Container(
                                  padding:
                                      const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3),
                                  decoration: BoxDecoration(
                                    color: primaryColor
                                        .withOpacity(0.10),
                                    borderRadius:
                                        BorderRadius.circular(12),
                                    border: Border.all(
                                        color: primaryColor
                                            .withOpacity(0.3)),
                                  ),
                                  child: Text(tag,
                                      style: TextStyle(
                                          fontSize: 10,
                                          color: primaryColor,
                                          fontWeight:
                                              FontWeight.w600)),
                                ))
                            .toList()),
                  ],
                ])),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// ★ FULL-SCREEN IMAGE VIEWER — Zoom + Pan + Rotate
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

  double _rotation = 0.0; // degrees: 0, 90, 180, 270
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

  // ── Animated reset to identity matrix ──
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

  // ── Rotate by 90° steps ──
  void _rotate(double degrees) {
    setState(() => _rotation = (_rotation + degrees) % 360);
  }

// ── Zoom in toward center ──
void _zoomIn() {
  final current = _transformController.value.getMaxScaleOnAxis();
  final next = (current * 1.5).clamp(_minScale, _maxScale);
  _zoomToCenter(next);
}

// ── Zoom out from center ──
void _zoomOut() {
  final current = _transformController.value.getMaxScaleOnAxis();
  final next = (current / 1.5).clamp(_minScale, _maxScale);
  _zoomToCenter(next);
}

// ── Zoom keeping image centered on screen ──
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

  // ── Double-tap: zoom in or reset ──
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
        // ── Main interactive image area ──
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

        // ── Top bar ──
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
                  // Back button
                  IconButton(
                    icon: const Icon(Icons.arrow_back,
                        color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Back',
                  ),
                  // Title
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
                  // X-ray badge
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
                  // Rotation angle badge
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

        // ── Bottom controls ──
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
                      // Hint text
                      const Text(
                        'Pinch to zoom  •  Drag to pan  •  Double-tap to zoom in/reset',
                        style: TextStyle(
                            color: Colors.white54,
                            fontSize: 11),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),

                      // ── Control buttons row ──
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

                      // Scale percentage indicator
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

// ─────────────────────────────────────────────
// ★ VIEWER CONTROL BUTTON
// ─────────────────────────────────────────────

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

// ─────────────────────────────────────────────
// GENERAL NOTES SECTION
// ─────────────────────────────────────────────

class _GeneralNotesSection extends StatefulWidget {
  final String patientId;
  final String currentUserId;
  final Future<List<Map<String, dynamic>>> Function(String) getNotes;
  final Future<bool> Function(String, String) addNote;
  final Future<bool> Function(String, String) updateNote;
  final Future<bool> Function(String) deleteNote;
  final Color primaryColor,
      cardColor,
      borderColor,
      textPrimary,
      textSecondary;

  const _GeneralNotesSection({
    required this.patientId,
    required this.currentUserId,
    required this.getNotes,
    required this.addNote,
    required this.updateNote,
    required this.deleteNote,
    required this.primaryColor,
    required this.cardColor,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
  });

  @override
  State<_GeneralNotesSection> createState() =>
      _GeneralNotesSectionState();
}

class _GeneralNotesSectionState
    extends State<_GeneralNotesSection> {
  List<Map<String, dynamic>> _notes = [];
  bool _isLoading = true;
  bool _isSaving = false;

  final _addController = TextEditingController();
  final _editController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  @override
  void dispose() {
    _addController.dispose();
    _editController.dispose();
    super.dispose();
  }

  Future<void> _loadNotes() async {
    setState(() => _isLoading = true);
    final notes = await widget.getNotes(widget.patientId);
    if (mounted)
      setState(() {
        _notes = notes;
        _isLoading = false;
      });
  }

  bool _isMyNote(Map<String, dynamic> note) =>
      note['doctor_id']?.toString().trim() ==
      widget.currentUserId.trim();

  void _showSnack(String msg, bool success) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: success ? Colors.green : Colors.red,
        duration: const Duration(seconds: 2)));
  }

  void _showNoteDialog({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final ctrl = isEdit ? _editController : _addController;
    if (isEdit) ctrl.text = existing['note_text'] ?? '';
    else ctrl.clear();

    showDialog(
        context: context,
        builder: (_) =>
            StatefulBuilder(builder: (ctx, setDlg) => AlertDialog(
                  title: Row(children: [
                    Icon(
                        isEdit
                            ? Icons.edit_note
                            : Icons.note_add,
                        color: widget.primaryColor),
                    const SizedBox(width: 8),
                    Text(isEdit
                        ? 'Edit Note'
                        : 'Add General Note'),
                  ]),
                  content: TextField(
                    controller: ctrl,
                    maxLines: 5,
                    autofocus: true,
                    decoration: InputDecoration(
                        hintText: isEdit
                            ? 'Edit your note...'
                            : 'Write your note here...',
                        border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(8)),
                        contentPadding:
                            const EdgeInsets.all(12)),
                  ),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel')),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: widget.primaryColor),
                      onPressed: _isSaving
                          ? null
                          : () async {
                              if (ctrl.text.trim().isEmpty)
                                return;
                              setDlg(
                                  () => _isSaving = true);
                              final ok = isEdit
                                  ? await widget.updateNote(
                                      existing['note_id'],
                                      ctrl.text)
                                  : await widget.addNote(
                                      widget.patientId,
                                      ctrl.text);
                              if (mounted) {
                                Navigator.pop(ctx);
                                _showSnack(
                                    ok
                                        ? '✅ Note ${isEdit ? 'updated' : 'added'} successfully'
                                        : '❌ Failed to ${isEdit ? 'update' : 'add'} note',
                                    ok);
                                if (ok) _loadNotes();
                                setState(
                                    () => _isSaving = false);
                              }
                            },
                      child: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor:
                                      AlwaysStoppedAnimation(
                                          Colors.white)))
                          : Text(isEdit ? 'Save' : 'Add',
                              style: const TextStyle(
                                  color: Colors.white)),
                    ),
                  ],
                )));
  }

  void _showDeleteDialog(Map<String, dynamic> note) {
    showDialog(
        context: context,
        builder: (_) => AlertDialog(
              title: const Text('⚠️ Delete Note'),
              content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    const Text(
                        'Are you sure you want to delete this note? This cannot be undone.',
                        style:
                            TextStyle(color: Colors.red)),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius:
                              BorderRadius.circular(8),
                          border: Border.all(
                              color: Colors.grey[300]!)),
                      child: Text(
                          (note['note_text'] ?? '').length >
                                  100
                              ? '${note['note_text'].substring(0, 100)}…'
                              : note['note_text'] ?? '',
                          style:
                              const TextStyle(fontSize: 13)),
                    ),
                  ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red),
                  onPressed: () async {
                    Navigator.pop(context);
                    final ok = await widget
                        .deleteNote(note['note_id']);
                    if (mounted) {
                      _showSnack(
                          ok
                              ? '✅ Note deleted successfully'
                              : '❌ Failed to delete note',
                          ok);
                      if (ok) _loadNotes();
                    }
                  },
                  child: const Text('Delete',
                      style:
                          TextStyle(color: Colors.white)),
                ),
              ],
            ));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, outerConstraints) {
      final w = outerConstraints.maxWidth;
      final isSmall = w < 360;
      final isMed = w < 600;

      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: widget.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: widget.borderColor)),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  crossAxisAlignment:
                      CrossAxisAlignment.center,
                  children: [
                    Flexible(
                        child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                          Icon(
                              Icons.sticky_note_2_outlined,
                              color: widget.primaryColor,
                              size: 20),
                          const SizedBox(width: 6),
                          Flexible(
                              child: Text('General Notes',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight:
                                          FontWeight.bold,
                                      color:
                                          widget.textPrimary),
                                  overflow:
                                      TextOverflow.ellipsis)),
                          if (_notes.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2),
                              decoration: BoxDecoration(
                                  color: widget.primaryColor
                                      .withOpacity(0.12),
                                  borderRadius:
                                      BorderRadius.circular(
                                          12)),
                              child: Text('${_notes.length}',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color:
                                          widget.primaryColor,
                                      fontWeight:
                                          FontWeight.bold))),
                          ],
                        ])),
                    const SizedBox(width: 8),
                    isSmall
                        ? IconButton(
                            icon: Icon(Icons.add_circle,
                                color: widget.primaryColor,
                                size: 28),
                            tooltip: 'Add Note',
                            onPressed: () =>
                                _showNoteDialog(),
                            padding: EdgeInsets.zero,
                            constraints:
                                const BoxConstraints())
                        : ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                                backgroundColor:
                                    widget.primaryColor,
                                padding:
                                    const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8),
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(
                                            8))),
                            icon: const Icon(Icons.add,
                                color: Colors.white,
                                size: 16),
                            label: const Text('Add Note',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13)),
                            onPressed: () => _showNoteDialog()),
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
                          Icon(Icons.notes,
                              size: 48,
                              color: Colors.grey[400]),
                          const SizedBox(height: 8),
                          Text('No notes yet',
                              style: TextStyle(
                                  color: widget.textSecondary,
                                  fontStyle:
                                      FontStyle.italic)),
                        ])))
              else
                Table(
                  border: TableBorder.all(
                      color: widget.borderColor,
                      borderRadius:
                          BorderRadius.circular(8)),
                  defaultVerticalAlignment:
                      TableCellVerticalAlignment.middle,
                  columnWidths: isMed
                      ? {
                          0: FixedColumnWidth(
                              isSmall ? 80 : 100),
                          1: const FlexColumnWidth(1),
                          2: FixedColumnWidth(
                              isSmall ? 60 : 72)
                        }
                      : const {
                          0: FixedColumnWidth(120),
                          1: FlexColumnWidth(1),
                          2: FixedColumnWidth(110),
                          3: FixedColumnWidth(90)
                        },
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                          color: widget.primaryColor
                              .withOpacity(0.08)),
                      children: [
                        _headerCell('Doctor'),
                        _headerCell('Note'),
                        if (!isMed) _headerCell('Date'),
                        _headerCell('Action',
                            center: true),
                      ],
                    ),
                    ..._notes.map((note) {
                      final isMine = _isMyNote(note);
                      final dateStr =
                          note['updated_at'] ?? '';
                      return TableRow(
                        decoration: BoxDecoration(
                            color: isMine
                                ? widget.primaryColor
                                    .withOpacity(0.04)
                                : Colors.transparent),
                        children: [
                          TableCell(
                              verticalAlignment:
                                  TableCellVerticalAlignment
                                      .middle,
                              child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 8),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment
                                              .start,
                                      mainAxisSize:
                                          MainAxisSize.min,
                                      children: [
                                        Text(
                                            'د. ${note['doctor_name'] ?? ''}',
                                            style: TextStyle(
                                                fontSize: isSmall
                                                    ? 11
                                                    : 12,
                                                fontWeight:
                                                    FontWeight
                                                        .w600,
                                                color: widget
                                                    .primaryColor),
                                            maxLines: 2,
                                            overflow:
                                                TextOverflow
                                                    .ellipsis),
                                        if (isMine) ...[
                                          const SizedBox(
                                              height: 3),
                                          Container(
                                            padding:
                                                const EdgeInsets
                                                    .symmetric(
                                                    horizontal:
                                                        5,
                                                    vertical:
                                                        1),
                                            decoration: BoxDecoration(
                                                color: widget
                                                    .primaryColor
                                                    .withOpacity(
                                                        0.12),
                                                borderRadius:
                                                    BorderRadius
                                                        .circular(
                                                            4)),
                                            child: Text(
                                                'You',
                                                style: TextStyle(
                                                    fontSize:
                                                        10,
                                                    color: widget
                                                        .primaryColor,
                                                    fontWeight:
                                                        FontWeight
                                                            .w600))),
                                        ],
                                      ]))),
                          TableCell(
                              verticalAlignment:
                                  TableCellVerticalAlignment
                                      .middle,
                              child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 8),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment
                                              .start,
                                      mainAxisSize:
                                          MainAxisSize.min,
                                      children: [
                                        Text(
                                            note['note_text'] ??
                                                '',
                                            style: TextStyle(
                                                fontSize: isSmall
                                                    ? 11
                                                    : 12,
                                                color: widget
                                                    .textPrimary,
                                                height: 1.3),
                                            maxLines: 3,
                                            overflow:
                                                TextOverflow
                                                    .ellipsis),
                                        if (isMed &&
                                            dateStr
                                                .isNotEmpty) ...[
                                          const SizedBox(
                                              height: 3),
                                          Text(dateStr,
                                              style: TextStyle(
                                                  fontSize: 10,
                                                  color: widget
                                                      .textSecondary)),
                                        ],
                                      ]))),
                          if (!isMed)
                            TableCell(
                                verticalAlignment:
                                    TableCellVerticalAlignment
                                        .middle,
                                child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 8),
                                    child: Text(dateStr,
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: widget
                                                .textSecondary),
                                        maxLines: 2,
                                        overflow: TextOverflow
                                            .ellipsis))),
                          TableCell(
                              verticalAlignment:
                                  TableCellVerticalAlignment
                                      .middle,
                              child: isMine
                                  ? Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment
                                              .center,
                                      mainAxisSize:
                                          MainAxisSize.min,
                                      children: [
                                        IconButton(
                                            icon: const Icon(
                                                Icons
                                                    .edit_outlined,
                                                size: 18),
                                            color: Colors.blue,
                                            tooltip: 'Edit',
                                            splashRadius: 18,
                                            padding:
                                                const EdgeInsets
                                                    .all(6),
                                            constraints:
                                                const BoxConstraints(
                                                    minWidth: 34,
                                                    minHeight:
                                                        34),
                                            onPressed: () =>
                                                _showNoteDialog(
                                                    existing:
                                                        note)),
                                        IconButton(
                                            icon: const Icon(
                                                Icons
                                                    .delete_outline,
                                                size: 18),
                                            color: Colors.red,
                                            tooltip: 'Delete',
                                            splashRadius: 18,
                                            padding:
                                                const EdgeInsets
                                                    .all(6),
                                            constraints:
                                                const BoxConstraints(
                                                    minWidth: 34,
                                                    minHeight:
                                                        34),
                                            onPressed: () =>
                                                _showDeleteDialog(
                                                    note)),
                                      ])
                                  : Center(
                                      child: Tooltip(
                                          message: 'Read-only',
                                          child: Icon(
                                              Icons.lock_outline,
                                              size: 16,
                                              color: Colors
                                                  .grey[400])))),
                        ],
                      );
                    }),
                  ],
                ),
            ]),
      );
    });
  }

  Widget _headerCell(String text, {bool center = false}) =>
      Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: 8, vertical: 10),
          child: Text(text,
              textAlign: center
                  ? TextAlign.center
                  : TextAlign.start,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 12)));
}