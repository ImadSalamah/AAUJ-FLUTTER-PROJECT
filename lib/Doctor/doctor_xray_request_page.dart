// ignore_for_file: deprecated_member_use, use_build_context_synchronously, empty_catches
import 'package:flutter/material.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:convert';
import 'doctor_sidebar.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/language_provider.dart';
import 'package:dcs/config/api_config.dart';
import 'dart:async';

class DoctorXrayRequestPage extends StatefulWidget {
  const DoctorXrayRequestPage({super.key});

  @override
  State<DoctorXrayRequestPage> createState() => _DoctorXrayRequestPageState();
}

class _DoctorXrayRequestPageState extends State<DoctorXrayRequestPage> {
  String _dual(String arabic, String english) {
    if (!mounted) return english;
    final locale = Localizations.localeOf(context);
    return locale.languageCode == 'ar' ? arabic : english;
  }

  String? _occlusalSelected;

  final List<String> periapicalGridDisplayLabels = [
    '18', '17', '16', '15', '14', '13', '12', '11',
    '21', '22', '23', '24', '25', '26', '27', '28',
    '48', '47', '46', '45', '44', '43', '42', '41',
    '31', '32', '33', '34', '35', '36', '37', '38',
  ];

  final List<String> periapicalGridValueLabels = [
    '18', '17', '16', '15', '14', '13', '12', '11',
    '21', '22', '23', '24', '25', '26', '27', '28',
    '48', '47', '46', '45', '44', '43', '42', '41',
    '31', '32', '33', '34', '35', '36', '37', '38',
  ];

  List<bool> periapicalGridSelected = List.filled(32, false);

  final List<String> deciduousGridDisplayLabels = [
    '55', '54', '53', '52', '51', '61', '62', '63', '64', '65',
    '85', '84', '83', '82', '81', '71', '72', '73', '74', '75',
  ];

  final List<String> deciduousGridValueLabels = [
    '55', '54', '53', '52', '51', '61', '62', '63', '64', '65',
    '85', '84', '83', '82', '81', '71', '72', '73', '74', '75',
  ];

  List<bool> deciduousGridSelected = List.filled(20, false);

  String? _selectedClinic;
  final List<String> _clinics = [
    'Surgery', 'Pedo', 'Cons', 'Ortho', 'Prosth', 'Perio', 'Endo', 'Other',
  ];

  List<String>? allowedFeatures;
  List<Map<String, dynamic>> students = [];
  List<Map<String, dynamic>> assignedStudentsForPatient = [];
  String? _selectedStudentId;
  String? _selectedStudentName;

  final TextEditingController _studentSearchController = TextEditingController();
  List<Map<String, dynamic>> foundStudents = [];
  int? selectedStudentIndex;
  String? studentError;
  bool isSearchingStudent = false;
  bool isLoadingAssignedStudents = false;
  Timer? _studentSearchDebounce;
  final int _studentResultsLimit = 10;
  int _filteredStudentsCount = 0;

  final TextEditingController _patientSearchController = TextEditingController();
  String? _selectedPatientId;
  String? _selectedPatientName;
  int? _patientAge;
  bool _isPatientChild = false;
  List<Map<String, dynamic>> foundPatients = [];
  int? selectedPatientIndex;
  String? patientError;
  bool isSearchingPatient = false;
  // ✅ إضافة: debounce للمريض + تتبع آخر query لمنع race condition
  Timer? _patientSearchDebounce;
  String _lastPatientQuery = '';

  String _xrayType = 'periapical';
  String? _jaw;
  String? _side;
  List<Map<String, String>> groupTeeth = [];

  String? _doctorName;
  String? _doctorImageUrl;
  String? _currentDoctorId;
  String? _doctorType;
  List<Map<String, dynamic>> _myPendingRequests = [];
  bool _isLoadingRequests = false;
  String? _editingRequestId;
  String? _editingRequestStatus;
  bool _isLoading = true;

  final TextEditingController _toothController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _getCurrentDoctorId();
  }

  int? _calculateAgeInYears(String? birthDate) {
    if (birthDate == null || birthDate.isEmpty) return null;
    try {
      final date = DateTime.parse(birthDate);
      final now = DateTime.now();
      int age = now.year - date.year;
      if (now.month < date.month ||
          (now.month == date.month && now.day < date.day)) {
        age--;
      }
      return age >= 0 ? age : null;
    } catch (e) {
      return null;
    }
  }

  Future<void> _getCurrentDoctorId() async {
    try {
      final languageProvider = Provider.of<LanguageProvider>(context, listen: false);
      String? providerId = languageProvider.currentUserId;
      final prefs = await SharedPreferences.getInstance();
      String? prefsId = prefs.getString('USER_ID');
      String? userDataString = prefs.getString('userData');
      String? userDataId;
      if (userDataString != null) {
        try {
          Map<String, dynamic> userData = json.decode(userDataString);
          userDataId = userData['USER_ID']?.toString();
        } catch (e) {}
      }
      _currentDoctorId = providerId ?? prefsId ?? userDataId;
      if (_currentDoctorId == null) {
        _redirectToLogin();
        return;
      }
      await _loadDoctorInfo();
      await _loadAllowedFeatures();
      await _loadStudents();
      await _loadMyPendingRequests();
      setState(() => _isLoading = false);
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _redirectToLogin() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.pushReplacementNamed(context, '/login');
    });
  }

  Future<void> _loadDoctorInfo() async {
    if (_currentDoctorId == null) return;
    try {
      final response = await http.get(Uri.parse('${ApiConfig.baseUrl}/API/doctors/$_currentDoctorId'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _doctorName = data['FULL_NAME']?.toString();
          _doctorImageUrl = data['IMAGE']?.toString();
          _doctorType = (data['type'] ?? data['DOCTOR_TYPE'] ?? data['TYPE'] ?? data['doctorType'])?.toString();
        });
      }
    } catch (e) {}
  }

  Future<void> _loadStudents() async {
    try {
      final response = await http.get(Uri.parse('${ApiConfig.baseUrl}/API/students-with-users'));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        setState(() {
          students = data.map((studentData) {
            final mapped = {
              'id': studentData['id']?.toString() ?? studentData['userId']?.toString() ?? '',
              'userId': studentData['userId']?.toString() ?? studentData['id']?.toString() ?? '',
              'firstName': studentData['firstName']?.toString() ?? '',
              'fatherName': studentData['fatherName']?.toString() ?? '',
              'grandfatherName': studentData['grandfatherName']?.toString() ?? '',
              'familyName': studentData['familyName']?.toString() ?? '',
              'fullName': studentData['fullName']?.toString() ?? 'طالب بدون اسم',
              'username': studentData['username']?.toString() ?? '',
              'email': studentData['email']?.toString() ?? '',
              'phone': studentData['phone']?.toString() ?? '',
              'role': studentData['role']?.toString() ?? '',
              'isActive': studentData['isActive'] ?? 1,
              'idNumber': studentData['idNumber']?.toString() ?? '',
              'gender': studentData['gender']?.toString() ?? '',
              'birthDate': studentData['birthDate']?.toString() ?? '',
              'address': studentData['address']?.toString() ?? '',
              'image': studentData['image']?.toString() ?? '',
              'studentId': studentData['studentId']?.toString() ?? '',
              'universityId': studentData['universityId']?.toString() ?? studentData['studentUniversityId']?.toString() ?? '',
              'studentUniversityId': studentData['studentUniversityId']?.toString() ?? studentData['universityId']?.toString() ?? '',
              'studyYear': studentData['studyYear'] ?? studentData['STUDY_YEAR'],
            };
            mapped['searchBlob'] = _buildStudentSearchBlob(mapped);
            return mapped;
          }).toList();
        });
      } else {
        await _loadStudentsFallback();
      }
    } catch (e) {
      await _loadStudentsFallback();
    }
  }

  Future<void> _loadMyPendingRequests() async {
    if (_currentDoctorId == null) return;
    setState(() => _isLoadingRequests = true);
    try {
      final response = await http.get(Uri.parse('${ApiConfig.baseUrl}/API/xray_requests?doctorId=$_currentDoctorId'));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        final List<Map<String, dynamic>> mapped = data.map<Map<String, dynamic>>((e) => _mapRequest(e)).where((req) {
          final doctorUid = req['doctor_uid']?.toString() ?? '';
          final status = (req['status'] ?? '').toString().toLowerCase();
          final isPending = status != 'completed' && status != 'rejected';
          return doctorUid == _currentDoctorId && isPending;
        }).toList();
        setState(() => _myPendingRequests = mapped);
      } else {
        setState(() => _myPendingRequests = []);
      }
    } catch (_) {
      setState(() => _myPendingRequests = []);
    } finally {
      if (mounted) setState(() => _isLoadingRequests = false);
    }
  }

  Map<String, dynamic> _mapRequest(dynamic raw) {
    final Map<String, dynamic> data = Map<String, dynamic>.from(raw as Map);
    return {
      'request_id': data['REQUEST_ID'] ?? data['id'] ?? data['requestId'],
      'patient_id': data['PATIENT_ID'] ?? data['patientId'],
      'patient_name': data['PATIENT_NAME'] ?? data['patientName'],
      'patient_birth_date': data['PATIENT_BIRTH_DATE'] ?? data['patientBirthDate'] ?? data['BIRTHDATE'] ?? data['birthDate'],
      'student_id': data['STUDENT_ID'] ?? data['studentId'],
      'student_name': data['STUDENT_NAME'] ?? data['studentName'],
      'student_full_name': data['STUDENT_FULL_NAME'] ?? data['studentFullName'],
      'student_year': data['STUDENT_YEAR'] ?? data['studentYear'],
      'xray_type': data['XRAY_TYPE'] ?? data['xrayType'],
      'jaw': data['JAW'],
      'occlusal_jaw': data['OCCLUSAL_JAW'],
      'cbct_jaw': data['CBCT_JAW'],
      'side': data['SIDE'],
      'tooth': data['TOOTH'],
      'group_teeth': data['GROUP_TEETH'],
      'periapical_teeth': data['PERIAPICAL_TEETH'],
      'bitewing_teeth': data['BITEWING_TEETH'],
      'timestamp': data['TIMESTAMP'] ?? data['createdAt'],
      'status': data['STATUS'] ?? data['status'],
      'doctor_name': data['DOCTOR_NAME'] ?? data['doctorName'],
      'clinic': data['CLINIC'] ?? data['clinic'],
      'doctor_uid': data['DOCTOR_UID'] ?? data['doctorUid'],
    };
  }

  List<String> _parseTeethList(dynamic value) {
    if (value == null) return [];
    if (value is List) return value.map((e) => e.toString()).toList();
    if (value is String && value.isNotEmpty) {
      try {
        final decoded = json.decode(value);
        if (decoded is List) return decoded.map((e) => e.toString()).toList();
      } catch (_) {}
      return value.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    }
    return [];
  }

  void _prefillFormFromRequest(Map<String, dynamic> request) {
    final xrayType = (request['xray_type'] ?? '').toString().toLowerCase();
    final periapicalTeeth = _parseTeethList(request['periapical_teeth']);
    final bitewingTeeth = _parseTeethList(request['bitewing_teeth']);
    final groupTeethRaw = request['group_teeth'];
    List<Map<String, String>> parsedGroupTeeth = [];
    if (groupTeethRaw is List) {
      parsedGroupTeeth = groupTeethRaw.whereType<Map>().map((e) => e.map((key, value) => MapEntry(key.toString(), value.toString()))).toList();
    } else if (groupTeethRaw is String && groupTeethRaw.isNotEmpty) {
      try {
        final decoded = json.decode(groupTeethRaw);
        if (decoded is List) {
          parsedGroupTeeth = decoded.whereType<Map>().map((e) => e.map((key, value) => MapEntry(key.toString(), value.toString()))).toList();
        }
      } catch (_) {}
    }

    final patientBirthDate = request['patient_birth_date']?.toString();
    final age = _calculateAgeInYears(patientBirthDate);

    setState(() {
      _editingRequestId = request['request_id']?.toString();
      _editingRequestStatus = request['status']?.toString();
      _selectedPatientId = request['patient_id']?.toString();
      _selectedPatientName = request['patient_name']?.toString();
      selectedPatientIndex = null;
      foundPatients = [];
      _patientAge = age;
      _isPatientChild = age != null && age < 12;
      _selectedStudentId = request['student_id']?.toString();
      _selectedStudentName = request['student_name']?.toString();
      selectedStudentIndex = null;
      foundStudents = [];
      _selectedClinic = request['clinic']?.toString();
      _doctorName = request['doctor_name']?.toString() ?? _doctorName;
      final allowedTypes = _getAllowedXrayTypes();
      if (xrayType.isNotEmpty && allowedTypes.contains(xrayType)) {
        _xrayType = xrayType;
      } else {
        _xrayType = allowedTypes.first;
      }
      _jaw = request['jaw']?.toString();
      _side = request['side']?.toString();
      _occlusalSelected = request['occlusal_jaw']?.toString() ?? request['cbct_jaw']?.toString() ?? request['jaw']?.toString();
      _toothController.text = request['tooth']?.toString() ?? '';
      groupTeeth = parsedGroupTeeth;
      final selectedTeeth = _xrayType == 'bitewing' ? bitewingTeeth : periapicalTeeth;
      final hasDeciduous = selectedTeeth.any((tooth) => tooth.startsWith('5') || tooth.startsWith('6') || tooth.startsWith('7') || tooth.startsWith('8'));
      final hasPermanent = selectedTeeth.any((tooth) => tooth.startsWith('1') || tooth.startsWith('2') || tooth.startsWith('3') || tooth.startsWith('4'));
      _isPatientChild = _isPatientChild || hasDeciduous;
      periapicalGridSelected = List.filled(32, false);
      deciduousGridSelected = List.filled(20, false);
      if (hasDeciduous && hasPermanent) {
        for (final tooth in selectedTeeth) {
          if (tooth.startsWith('1') || tooth.startsWith('2') || tooth.startsWith('3') || tooth.startsWith('4')) {
            final idx = periapicalGridValueLabels.indexOf(tooth);
            if (idx != -1) periapicalGridSelected[idx] = true;
          }
        }
        for (final tooth in selectedTeeth) {
          if (tooth.startsWith('5') || tooth.startsWith('6') || tooth.startsWith('7') || tooth.startsWith('8')) {
            final idx = deciduousGridValueLabels.indexOf(tooth);
            if (idx != -1) deciduousGridSelected[idx] = true;
          }
        }
      } else if (hasDeciduous && !hasPermanent) {
        for (final tooth in selectedTeeth) {
          final idx = deciduousGridValueLabels.indexOf(tooth);
          if (idx != -1) deciduousGridSelected[idx] = true;
        }
      } else {
        for (final tooth in selectedTeeth) {
          final idx = periapicalGridValueLabels.indexOf(tooth);
          if (idx != -1) periapicalGridSelected[idx] = true;
        }
      }
    });
    _loadAssignedStudentsForPatient(_selectedPatientId);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_dual('تم تحميل الطلب للتعديل', 'Request loaded for editing'))));
  }

  String _statusLabel(String? status) {
    final normalized = (status ?? '').toLowerCase();
    if (normalized == 'completed') return _dual('مكتمل', 'Completed');
    if (normalized == 'awaiting_dean_approval') return _dual('بانتظار موافقة العميد', 'Awaiting dean approval');
    if (normalized == 'rejected') return _dual('مرفوض', 'Rejected');
    return _dual('قيد الانتظار', 'Pending');
  }

  Widget _buildPendingRequestCard(Map<String, dynamic> request, Color primaryColor) {
    final status = request['status']?.toString();
    final isEditing = _editingRequestId != null && _editingRequestId == request['request_id']?.toString();
    final requestId = request['request_id']?.toString() ?? '';
    final patientName = request['patient_name']?.toString() ?? _dual('مريض غير معروف', 'Unknown patient');
    Color? cardColor;
    if (status?.toLowerCase() == 'awaiting_dean_approval') {
      cardColor = Colors.orange[50];
    } else if (isEditing) cardColor = Colors.blue[50];
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      color: cardColor,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(backgroundColor: primaryColor.withOpacity(0.1), child: const Icon(Icons.photo_camera_front, color: Color(0xFF2A7A94))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(patientName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text(_dual('نوع الأشعة: ${request['xray_type'] ?? ''}', 'X-ray type: ${request['xray_type'] ?? ''}')),
                      if (request['clinic'] != null) Text(_dual('العيادة: ${request['clinic']}', 'Clinic: ${request['clinic']}')),
                      Text(_dual('الحالة: ${_statusLabel(status)}', 'Status: ${_statusLabel(status)}')),
                      if (status?.toLowerCase() == 'awaiting_dean_approval')
                        Text(_dual('نوع الطلب: CBCT - يحتاج موافقة العميد', 'Request type: CBCT - requires dean approval'), style: TextStyle(color: Colors.orange[700], fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => _prefillFormFromRequest(request),
                  icon: const Icon(Icons.edit),
                  label: Text(_dual('تعديل', 'Edit')),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => _showDeleteConfirmationDialog(requestId, patientName),
                  icon: const Icon(Icons.delete),
                  label: Text(_dual('حذف', 'Delete')),
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingRequestsSection(Color primaryColor) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(_dual('طلبات الأشعة الخاصة بي (غير مصورة)', 'My radiology requests (unprocessed)'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor)),
                const Spacer(),
                IconButton(icon: const Icon(Icons.refresh), onPressed: _loadMyPendingRequests, tooltip: _dual('تحديث', 'Refresh')),
              ],
            ),
            const SizedBox(height: 12),
            if (_isLoadingRequests) const Center(child: CircularProgressIndicator())
            else if (_myPendingRequests.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8.0), child: Text(_dual('لا يوجد طلبات معلقة حالياً', 'No pending requests at the moment')))
            else ..._myPendingRequests.map((req) => _buildPendingRequestCard(req, primaryColor)),
          ],
        ),
      ),
    );
  }

  Future<void> _loadStudentsFallback() async {
    try {
      final response = await http.get(Uri.parse('${ApiConfig.baseUrl}/API/students'));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        setState(() {
          students = data.map((student) {
            final mapped = Map<String, dynamic>.from(student);
            mapped['studyYear'] = student['studyYear'] ?? student['STUDY_YEAR'];
            mapped['searchBlob'] = _buildStudentSearchBlob(mapped);
            return mapped;
          }).toList();
        });
      }
    } catch (e) {}
  }

  Future<void> _loadAllowedFeatures() async {
    if (_currentDoctorId == null) return;
    try {
      final response = await http.get(Uri.parse('${ApiConfig.baseUrl}/API/doctors/$_currentDoctorId'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        List<String> features = [];
        try {
          if (data['ALLOWED_FEATURES'] != null) {
            if (data['ALLOWED_FEATURES'] is String) {
              features = List<String>.from(json.decode(data['ALLOWED_FEATURES']));
            } else if (data['ALLOWED_FEATURES'] is List) features = List<String>.from(data['ALLOWED_FEATURES']);
          }
        } catch (e) {}
        setState(() => allowedFeatures = features.isNotEmpty ? features : _getDefaultDoctorFeatures());
      }
    } catch (e) {
      setState(() => allowedFeatures = _getDefaultDoctorFeatures());
    }
  }

  List<String> _getDefaultDoctorFeatures() {
    return ['waiting_list', 'clinical_procedures_form', 'students_evaluation', 'supervision_groups', 'examined_patients', 'prescription', 'xray_request'];
  }

  // ✅ الإصلاح الرئيسي: debounce + منع race condition
  void searchPatient() {
    _patientSearchDebounce?.cancel();
    _patientSearchDebounce = Timer(const Duration(milliseconds: 2000), () {
      _performPatientSearch();
    });
  }

  Future<void> _performPatientSearch() async {
    final query = _patientSearchController.text.trim();
    if (query.isEmpty) {
      setState(() { foundPatients = []; patientError = null; isSearchingPatient = false; });
      return;
    }

    // حفظ الـ query الحالي لمنع race condition
    _lastPatientQuery = query;

    setState(() { isSearchingPatient = true; foundPatients = []; patientError = null; });
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/API/patients-for-xray'),
        headers: { 'Cache-Control': 'no-cache', 'Accept': 'application/json' },
      ).timeout(const Duration(seconds: 15));

      // ✅ تجاهل النتيجة لو المستخدم غيّر البحث أثناء انتظار الـ response
      if (_lastPatientQuery != query) return;

      if (response.statusCode == 200) {
        final dynamic responseData = json.decode(response.body);
        List<Map<String, dynamic>> patientsList = [];

        if (responseData['success'] == true && responseData['data'] != null) {
          if (responseData['data'] is List) {
            patientsList = List<Map<String, dynamic>>.from(responseData['data']);
          } else if (responseData['data'] is Map) {
            patientsList = [Map<String, dynamic>.from(responseData['data'])];
          }
        } else if (responseData is List) {
          patientsList = List<Map<String, dynamic>>.from(responseData);
        }

        if (patientsList.isEmpty) {
          setState(() { foundPatients = []; patientError = _dual('لا يوجد مرضى في النظام', 'No patients found'); isSearchingPatient = false; });
          return;
        }

        final searchQuery = query.toLowerCase();
        final filtered = patientsList.where((patient) {
          try {
            final fullName = (patient['fullName'] ?? '').toString().toLowerCase();
            final firstName = (patient['firstName'] ?? '').toString().toLowerCase();
            final fatherName = (patient['fatherName'] ?? '').toString().toLowerCase();
            final grandfatherName = (patient['grandfatherName'] ?? '').toString().toLowerCase();
            final familyName = (patient['familyName'] ?? '').toString().toLowerCase();
            final idNumber = (patient['idNumber'] ?? '').toString();
            final patientUid = (patient['id'] ?? patient['patientUid'] ?? '').toString();
            final medicalRecord = (patient['medicalRecordNo'] ?? '').toString().toLowerCase();
            return fullName.contains(searchQuery) || firstName.contains(searchQuery) || fatherName.contains(searchQuery) ||
                   grandfatherName.contains(searchQuery) || familyName.contains(searchQuery) || idNumber.contains(searchQuery) ||
                   patientUid.contains(searchQuery) || medicalRecord.contains(searchQuery);
          } catch (e) { return false; }
        }).toList();

        setState(() {
          foundPatients = filtered;
          patientError = filtered.isEmpty ? _dual('لم يتم العثور على مريض بهذا الاسم', 'No patient found with that name') : null;
          isSearchingPatient = false;
        });
      } else {
        setState(() {
          patientError = _dual('خطأ في الخادم: ${response.statusCode}', 'Server error: ${response.statusCode}');
          isSearchingPatient = false;
        });
      }
    } catch (e) {
      setState(() {
        patientError = _dual('خطأ في الاتصال: $e', 'Connection error: $e');
        isSearchingPatient = false;
      });
    }
  }

  void searchStudent() {
    _studentSearchDebounce?.cancel();
    _studentSearchDebounce = Timer(const Duration(milliseconds: 250), () { _performStudentSearch(_studentSearchController.text.trim()); });
  }

  void _performStudentSearch(String query) {
    if (query.isEmpty) {
      setState(() { foundStudents = []; studentError = null; isSearchingStudent = false; _filteredStudentsCount = 0; });
      return;
    }
    setState(() { isSearchingStudent = true; foundStudents = []; studentError = null; _filteredStudentsCount = 0; });
    final searchQuery = query.toLowerCase();

    // Use assignedStudentsForPatient if available, otherwise use all students
    final studentList = assignedStudentsForPatient.isNotEmpty ? assignedStudentsForPatient : students;

    final filtered = studentList.where((student) {
      final blob = student['searchBlob'] as String? ?? '';
      return blob.contains(searchQuery);
    }).toList();

    setState(() { _filteredStudentsCount = filtered.length; foundStudents = filtered.take(_studentResultsLimit).toList(); studentError = filtered.isEmpty ? _dual('لم يتم العثور على طالب', 'No students found') : null; isSearchingStudent = false; });
  }

  String _buildStudentSearchBlob(Map<String, dynamic> student) {
    final parts = [
      student['fullName'], student['firstName'], student['fatherName'], student['grandfatherName'], student['familyName'],
      student['universityId'], student['studentUniversityId'], student['id'], student['userId'], student['username'], student['idNumber'],
    ].where((e) => e != null && e.toString().isNotEmpty).map((e) => e.toString().toLowerCase());
    return parts.join(' ');
  }

  Future<void> _loadAssignedStudentsForPatient(String? patientId) async {
    if (patientId == null || patientId.isEmpty) {
      setState(() {
        assignedStudentsForPatient = [];
        foundStudents = [];
        studentError = null;
        isLoadingAssignedStudents = false;
      });
      return;
    }

    setState(() {
      isLoadingAssignedStudents = true;
      foundStudents = [];
      studentError = null;
    });

    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/API/patient_assignments/$patientId'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final dynamic data = json.decode(response.body);
        List<Map<String, dynamic>> assigned = [];

        if (data is List) {
          for (var item in data) {
            if (item is Map) {
              final itemMap = Map<String, dynamic>.from(item);
              final searchBlob = _buildAssignedStudentSearchBlob(itemMap);
              assigned.add({
                'id': item['STUDENT_ID']?.toString() ?? '',
                'userId': item['STUDENT_ID']?.toString() ?? '',
                'firstName': item['FIRST_NAME']?.toString() ?? '',
                'fullName': item['FULL_NAME']?.toString() ?? '',
                'STUDENT_UNIVERSITY_ID': item['STUDENT_UNIVERSITY_ID']?.toString() ?? '',
                'student_university_id': item['STUDENT_UNIVERSITY_ID']?.toString() ?? '',
                'universityId': item['STUDENT_UNIVERSITY_ID']?.toString() ?? '',
                'studentUniversityId': item['STUDENT_UNIVERSITY_ID']?.toString() ?? '',
                'searchBlob': searchBlob,
              });
            }
          }
        }

        setState(() {
          assignedStudentsForPatient = assigned;
          isLoadingAssignedStudents = false;
        });
      } else {
        setState(() {
          assignedStudentsForPatient = [];
          isLoadingAssignedStudents = false;
        });
      }
    } catch (e) {
      setState(() {
        assignedStudentsForPatient = [];
        isLoadingAssignedStudents = false;
      });
    }
  }

  String _buildAssignedStudentSearchBlob(Map<String, dynamic> studentData) {
    final parts = [
      studentData['FULL_NAME'],
      studentData['FIRST_NAME'],
      studentData['STUDENT_ID'],
      studentData['STUDENT_UNIVERSITY_ID'],
    ];

    return parts
        .where((element) => element != null && element.toString().isNotEmpty)
        .map((e) => e.toString().toLowerCase())
        .join(' ');
  }

  Future<void> _submitRequest() async {
    if (_currentDoctorId == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_dual('لم يتم التعرف على هوية الدكتور', 'Doctor identity not recognized'))));
      return;
    }
    if (_selectedPatientId == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_dual('يرجى اختيار المريض أولاً', 'Please select the patient first'))));
      return;
    }
    if (_selectedStudentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_dual('يرجى اختيار الطالب المسؤول عن الحالة', 'Please select the responsible student'))));
      return;
    }
    if (_selectedClinic == null || _selectedClinic!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_dual('يرجى اختيار العيادة', 'Please select a clinic'))));
      return;
    }
    final allowedTypes = _getAllowedXrayTypes();
    if (!allowedTypes.contains(_xrayType)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_dual('نوع الأشعة المختار غير مسموح لك', 'The selected X-ray type is not allowed for you'))));
      return;
    }
    bool isValidRequest = true;
    String errorMessage = '';
    switch (_xrayType) {
      case 'periapical':
      case 'bitewing':
        int selectedTeeth = periapicalGridSelected.where((e) => e).length;
        if (_isPatientChild) {
          selectedTeeth += deciduousGridSelected.where((e) => e).length;
        }
        if (selectedTeeth == 0) { isValidRequest = false; errorMessage = _dual('يرجى تحديد الأسنان المطلوبة', 'Please select the required teeth'); }
        break;
      case 'occlusal':
      case 'cbct':
        if (_occlusalSelected == null) { isValidRequest = false; errorMessage = _dual('يرجى اختيار الفك العلوي أو السفلي', 'Please select the upper or lower jaw'); }
        break;
    }
    if (!isValidRequest) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage))); return; }
    final bool isCBCT = _xrayType == 'cbct';
    final String requestStatus = isCBCT ? 'awaiting_dean_approval' : 'pending';
    final Map<String, dynamic> requestData = {
      'patientId': _selectedPatientId, 'patientName': _selectedPatientName,
      'studentId': _selectedStudentId, 'studentName': _selectedStudentName, 'studentFullName': _selectedStudentName,
      'studentYear': _calculateStudentYear(), 'xrayType': _xrayType, 'jaw': _getJawValue(),
      'occlusalJaw': _xrayType == 'occlusal' ? _occlusalSelected : null, 'cbctJaw': _xrayType == 'cbct' ? _occlusalSelected : null,
      'side': _side, 'tooth': _toothController.text.isNotEmpty ? _toothController.text : null,
      'groupTeeth': groupTeeth.isNotEmpty ? groupTeeth : null, 'periapicalTeeth': _getSelectedTeeth('periapical'),
      'bitewingTeeth': _getSelectedTeeth('bitewing'), 'doctorName': _doctorName, 'clinic': _selectedClinic,
      'doctorUid': _currentDoctorId, 'status': requestStatus,
    };
    if (_editingRequestId != null && _editingRequestStatus != null) requestData['status'] = _editingRequestStatus;
    try {
      final bool isEditing = _editingRequestId != null;
      final uri = isEditing ? Uri.parse('${ApiConfig.baseUrl}/API/xray_requests/$_editingRequestId') : Uri.parse('${ApiConfig.baseUrl}/API/xray_requests');
      final response = isEditing ? await http.put(uri, headers: {'Content-Type': 'application/json'}, body: json.encode(requestData))
                                 : await http.post(uri, headers: {'Content-Type': 'application/json'}, body: json.encode(requestData));
      if (response.statusCode == 200 || response.statusCode == 201) {
        json.decode(response.body);
        String successMessage;
        if (isEditing) {
          successMessage = _dual('تم تحديث الطلب بنجاح', 'Request updated successfully');
        } else if (isCBCT) successMessage = _dual('تم إرسال طلب CBCT وبانتظار موافقة العميد', 'CBCT request submitted and awaiting dean approval');
        else successMessage = _dual('تم إرسال الطلب بنجاح', 'Request submitted successfully');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(successMessage)));
        _resetForm();
        await _loadMyPendingRequests();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_dual('فشل ${isEditing ? 'تحديث' : 'إرسال'} الطلب - ${response.statusCode}', 'Failed to ${isEditing ? 'update' : 'submit'} request - ${response.statusCode}'))));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_editingRequestId != null ? _dual('حدث خطأ أثناء تحديث الطلب: $e', 'Error while updating request: $e') : _dual('حدث خطأ أثناء إرسال الطلب: $e', 'Error while submitting request: $e'))));
    }
  }

  Future<void> _deleteRequest(String requestId) async {
    try {
      final response = await http.delete(
        Uri.parse('${ApiConfig.baseUrl}/API/xray_requests/$requestId'),
        headers: {'Content-Type': 'application/json'},
      );
      if (response.statusCode == 200 || response.statusCode == 204) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_dual('تم حذف الطلب بنجاح', 'Request deleted successfully')), backgroundColor: Colors.green));
        if (_editingRequestId == requestId) {
          _resetForm();
        }
        await _loadMyPendingRequests();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_dual('فشل حذف الطلب - ${response.statusCode}', 'Failed to delete request - ${response.statusCode}')), backgroundColor: Colors.red));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_dual('حدث خطأ أثناء حذف الطلب: $e', 'Error while deleting request: $e')), backgroundColor: Colors.red));
    }
  }

  void _showDeleteConfirmationDialog(String requestId, String patientName) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(_dual('تأكيد الحذف', 'Confirm Deletion')),
          content: Text(_dual('هل أنت متأكد من حذف طلب الأشعة للمريض "$patientName"؟', 'Are you sure you want to delete the X-ray request for patient "$patientName"?')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_dual('إلغاء', 'Cancel')),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _deleteRequest(requestId);
              },
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: Text(_dual('حذف', 'Delete')),
            ),
          ],
        );
      },
    );
  }

  int? _calculateStudentYear() {
    if (_selectedStudentId == null) return null;
    final student = students.firstWhere((s) => (s['id'] ?? s['userId'])?.toString() == _selectedStudentId, orElse: () => {});
    final rawStudyYear = student['studyYear'] ?? student['STUDY_YEAR'];
    if (rawStudyYear != null) { final parsedYear = int.tryParse(rawStudyYear.toString()); if (parsedYear != null && parsedYear > 0) return parsedYear; }
    final universityId = student['universityId'] ?? student['studentUniversityId'];
    if (universityId == null) return null;
    final universityIdStr = universityId.toString();
    if (universityIdStr.length < 4) return null;
    try {
      final startYear = int.tryParse(universityIdStr.substring(0, 4));
      if (startYear == null) return null;
      final now = DateTime.now();
      int year = now.year - startYear + 1;
      if (now.month < 11) year -= 1;
      return year > 0 ? year : 1;
    } catch (e) { return null; }
  }

  List<String> _getSelectedTeeth(String type) {
    if ((type == 'periapical' && _xrayType != 'periapical') || (type == 'bitewing' && _xrayType != 'bitewing')) return [];
    List<String> selected = [];
    if (_isPatientChild) {
      for (int i = 0; i < periapicalGridSelected.length; i++) { if (periapicalGridSelected[i]) selected.add(periapicalGridValueLabels[i]); }
      for (int i = 0; i < deciduousGridSelected.length; i++) { if (deciduousGridSelected[i]) selected.add(deciduousGridValueLabels[i]); }
    } else {
      for (int i = 0; i < periapicalGridSelected.length; i++) { if (periapicalGridSelected[i]) selected.add(periapicalGridValueLabels[i]); }
    }
    return selected;
  }

  String? _getJawValue() {
    switch (_xrayType) {
      case 'single': return _jaw;
      case 'occlusal': return _occlusalSelected;
      case 'cbct': return _occlusalSelected;
      default: return null;
    }
  }

  void _resetForm() {
    setState(() {
      _selectedPatientId = null; _selectedPatientName = null; _patientAge = null; _isPatientChild = false; selectedPatientIndex = null;
      _selectedStudentId = null; _selectedStudentName = null; selectedStudentIndex = null;
      _patientSearchController.clear(); _studentSearchController.clear(); _toothController.clear();
      _xrayType = _getAllowedXrayTypes().first; _jaw = null; _side = null; _occlusalSelected = null; _selectedClinic = null;
      groupTeeth.clear(); periapicalGridSelected = List.filled(32, false); deciduousGridSelected = List.filled(20, false);
      foundPatients = []; foundStudents = []; assignedStudentsForPatient = []; _editingRequestId = null; _editingRequestStatus = null;
      _lastPatientQuery = '';
    });
  }

  @override
  void dispose() {
    // ✅ إضافة: إلغاء debounce المريض عند الخروج
    _patientSearchDebounce?.cancel();
    _studentSearchDebounce?.cancel();
    _studentSearchController.dispose();
    _patientSearchController.dispose();
    _toothController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2A7A94);
    const accentColor = Color(0xFF4AB8D8);
    final languageProvider = Provider.of<LanguageProvider>(context, listen: false);
    final isArabic = languageProvider.currentLocale.languageCode == 'ar';
    if (_isLoading) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: primaryColor),
              const SizedBox(height: 20),
              Text(_dual('جاري تحميل البيانات...', 'Loading data...'), style: TextStyle(color: primaryColor)),
            ],
          ),
        ),
      );
    }
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        drawer: allowedFeatures == null ? const Drawer(child: Center(child: CircularProgressIndicator()))
            : DoctorSidebar(primaryColor: primaryColor, accentColor: accentColor, userName: _doctorName, userImageUrl: _doctorImageUrl,
                parentContext: context, collapsed: false, translate: (ctx, key) => key, doctorUid: _currentDoctorId ?? '', allowedFeatures: allowedFeatures!),
        appBar: AppBar(backgroundColor: primaryColor, title: Text(_dual('طلب أشعة', 'Radiology Request')), centerTitle: true),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_dual('بحث عن المريض', 'Search for the patient'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryColor)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _patientSearchController,
                                decoration: InputDecoration(
                                  labelText: _dual('ابحث عن المريض (اسم أو رقم هوية)', 'Search patient (name or ID)'),
                                  prefixIcon: const Icon(Icons.person_search),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                // ✅ الإصلاح: استخدام searchPatient مع debounce بدل استدعاء مباشر
                                onChanged: (_) => searchPatient(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 48, height: 48,
                              child: Center(
                                child: isSearchingPatient ? const CircularProgressIndicator(strokeWidth: 2)
                                    : IconButton(icon: const Icon(Icons.search), onPressed: searchPatient),
                              ),
                            ),
                          ],
                        ),
                        if (patientError != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(patientError!, style: const TextStyle(color: Colors.red))),
                      ],
                    ),
                  ),
                ),
                if (foundPatients.isNotEmpty && selectedPatientIndex == null)
                  Card(
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_dual('نتائج البحث عن المرضى (${foundPatients.length})', 'Patient search results (${foundPatients.length})'),
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: primaryColor)),
                          const SizedBox(height: 8),
                          ...foundPatients.asMap().entries.map((entry) {
                            final i = entry.key;
                            final patient = entry.value;
                            final displayName = (patient['fullName']?.toString() ?? '${patient['firstName'] ?? ''} ${patient['fatherName'] ?? ''} ${patient['grandfatherName'] ?? ''} ${patient['familyName'] ?? ''}'.trim()).trim();
                            final finalDisplayName = displayName.isNotEmpty ? displayName : _dual('مريض بدون اسم', 'Patient without name');
                            final idNumber = patient['idNumber']?.toString() ?? 'N/A';
                            final age = patient['age'];
                            final ageFormatted = patient['ageFormatted']?.toString() ?? (age != null ? '$age ${_dual('سنة', 'years')}' : _dual('غير معروف', 'Unknown'));
                            final isChild = patient['isChild'] == true;
                            final ageColor = isChild ? Colors.blue : Colors.green;
                            return Card(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              color: selectedPatientIndex == i ? Colors.blue[50] : null,
                              child: ListTile(
                                leading: CircleAvatar(backgroundColor: isChild ? Colors.blue[100] : Colors.green[100],
                                    child: Icon(isChild ? Icons.child_care : Icons.person, color: isChild ? Colors.blue : Colors.green)),
                                title: Text(finalDisplayName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(_dual('رقم الهوية: $idNumber', 'ID Number: $idNumber')),
                                    Row(
                                      children: [
                                        Icon(Icons.cake, size: 14, color: ageColor),
                                        const SizedBox(width: 4),
                                        Text(_dual('العمر: $ageFormatted', 'Age: $ageFormatted'), style: TextStyle(color: ageColor, fontWeight: FontWeight.w500)),
                                        if (isChild) ...[
                                          const SizedBox(width: 8),
                                          Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                              decoration: BoxDecoration(color: Colors.blue, borderRadius: BorderRadius.circular(8)),
                                              child: Text(_dual('طفل', 'Child'), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))),
                                        ],
                                      ],
                                    ),
                                    if (patient['medicalRecordNo'] != null && patient['medicalRecordNo'].toString().isNotEmpty)
                                      Text(_dual('رقم الملف: ${patient['medicalRecordNo']}', 'Medical record: ${patient['medicalRecordNo']}'), style: const TextStyle(fontSize: 12)),
                                  ],
                                ),
                                trailing: selectedPatientIndex == i ? const Icon(Icons.check_circle, color: Colors.green) : const Icon(Icons.arrow_forward_ios, size: 16),
                                onTap: () {
                                  setState(() {
                                    selectedPatientIndex = i;
                                    _selectedPatientId = patient['id']?.toString() ?? patient['patientUid']?.toString();
                                    _selectedPatientName = finalDisplayName;
                                    _patientAge = patient['age'];
                                    _isPatientChild = patient['isChild'] == true;
                                  });
                                  _loadAssignedStudentsForPatient(_selectedPatientId);
                                  FocusScope.of(context).unfocus();
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                if (selectedPatientIndex != null && foundPatients.isNotEmpty && selectedPatientIndex! < foundPatients.length)
                  Card(
                    elevation: 2,
                    color: _isPatientChild ? Colors.blue[50] : Colors.green[50],
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              CircleAvatar(backgroundColor: _isPatientChild ? Colors.blue : Colors.green,
                                  child: Icon(_isPatientChild ? Icons.child_care : Icons.check_circle, color: Colors.white)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(_dual('المريض المختار:', 'Selected patient:'), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                    Text(_selectedPatientName ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    Text(_dual('رقم الهوية: ${foundPatients[selectedPatientIndex!]['idNumber'] ?? ''}', 'ID Number: ${foundPatients[selectedPatientIndex!]['idNumber'] ?? ''}'),
                                        style: TextStyle(color: Colors.grey[700], fontSize: 12)),
                                  ],
                                ),
                              ),
                              IconButton(icon: const Icon(Icons.clear), onPressed: () {
                                setState(() { selectedPatientIndex = null; _selectedPatientId = null; _selectedPatientName = null; _patientAge = null; _isPatientChild = false; assignedStudentsForPatient = []; foundStudents = []; });
                              }),
                            ],
                          ),
                          if (_patientAge != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(color: _isPatientChild ? Colors.blue[100] : Colors.green[100], borderRadius: BorderRadius.circular(12)),
                                child: Row(
                                  children: [
                                    Icon(_isPatientChild ? Icons.child_care : Icons.cake, size: 24, color: _isPatientChild ? Colors.blue[800] : Colors.green[800]),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(_dual('عمر المريض', 'Patient Age'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                          Text(_patientAge! < 12 ? '$_patientAge ${_dual('سنة', 'years')} - ${_dual('طفل', 'Child')}' : '$_patientAge ${_dual('سنة', 'years')}',
                                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _isPatientChild ? Colors.blue[800] : Colors.green[800])),
                                        ],
                                      ),
                                    ),
                                    if (_isPatientChild)
                                      Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          decoration: BoxDecoration(color: Colors.blue, borderRadius: BorderRadius.circular(20)),
                                          child: Text(_dual('طفل', 'Child'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (_selectedPatientId != null)
                  Card(
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_dual('بيانات طلب الأشعة', 'Radiology request information'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryColor)),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            value: _selectedClinic,
                            decoration: InputDecoration(
                              labelText: _dual('اختر العيادة *', 'Choose clinic *'),
                              labelStyle: TextStyle(color: _selectedClinic == null ? Colors.red : null),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: _selectedClinic == null ? Colors.red : Colors.grey)),
                              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: _selectedClinic == null ? Colors.red : Colors.blue, width: 2)),
                              suffixIcon: const Icon(Icons.star, color: Colors.red, size: 12),
                            ),
                            validator: (value) => (value == null || value.isEmpty) ? _dual('العيادة مطلوبة', 'Clinic is required') : null,
                            items: [
                              const DropdownMenuItem<String>(value: null, child: Text('اختر العيادة', style: TextStyle(color: Colors.grey))),
                              ..._clinics.map((clinic) => DropdownMenuItem<String>(value: clinic, child: Text(clinic))),
                            ],
                            onChanged: (val) => setState(() => _selectedClinic = val),
                          ),
                          const SizedBox(height: 16),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_dual('اختر الطالب المسؤول عن الحالة:', 'Select the responsible student:')),
                              const SizedBox(height: 8),
                              Card(
                                elevation: 1,
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: _studentSearchController,
                                              decoration: InputDecoration(
                                                labelText: _dual('ابحث عن الطالب (اسم أو رقم جامعي)', 'Search student (name or university ID)'),
                                                prefixIcon: const Icon(Icons.school),
                                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                              ),
                                              onChanged: (_) => searchStudent(),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: 48, height: 48,
                                            child: Center(
                                              child: isSearchingStudent ? const CircularProgressIndicator(strokeWidth: 2)
                                                  : IconButton(icon: const Icon(Icons.search), onPressed: searchStudent),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (studentError != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(studentError!, style: const TextStyle(color: Colors.red))),
                                    ],
                                  ),
                                ),
                              ),
                              if (foundStudents.isNotEmpty && selectedStudentIndex == null)
                                Card(
                                  elevation: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(_dual('نتائج البحث عن الطلاب (${foundStudents.length}${_filteredStudentsCount > _studentResultsLimit ? '/$_filteredStudentsCount' : ''})',
                                            'Student search results (${foundStudents.length}${_filteredStudentsCount > _studentResultsLimit ? '/$_filteredStudentsCount' : ''})'),
                                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: primaryColor)),
                                        if (_filteredStudentsCount > _studentResultsLimit)
                                          Text(_dual('تم عرض أول $_studentResultsLimit نتائج فقط من أصل $_filteredStudentsCount لتقليل التأخير',
                                              'Showing first $_studentResultsLimit results of $_filteredStudentsCount to keep latency low'),
                                              style: TextStyle(color: Colors.grey[700], fontSize: 12)),
                                        const SizedBox(height: 8),
                                        ...foundStudents.asMap().entries.map((entry) {
                                          final i = entry.key;
                                          final student = entry.value;
                                          final fullName = student['fullName']?.toString() ?? 'طالب بدون اسم';
                                          final universityId = student['universityId']?.toString() ?? student['studentUniversityId']?.toString() ?? 'N/A';
                                          return Card(
                                            margin: const EdgeInsets.symmetric(vertical: 4),
                                            color: selectedStudentIndex == i ? Colors.blue[50] : null,
                                            child: ListTile(
                                              leading: const Icon(Icons.school),
                                              title: Text(fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                              subtitle: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(_dual('الرقم الجامعي: $universityId', 'University ID: $universityId')),
                                                  if (student['idNumber'] != null && student['idNumber'].toString().isNotEmpty)
                                                    Text(_dual('رقم الهوية: ${student['idNumber']}', 'ID Number: ${student['idNumber']}')),
                                                ],
                                              ),
                                              trailing: selectedStudentIndex == i ? const Icon(Icons.check_circle, color: Colors.green) : const Icon(Icons.arrow_forward_ios, size: 16),
                                              onTap: () {
                                                setState(() {
                                                  selectedStudentIndex = i;
                                                  _selectedStudentId = student['id']?.toString() ?? student['userId']?.toString();
                                                  _selectedStudentName = fullName;
                                                });
                                                FocusScope.of(context).unfocus();
                                              },
                                            ),
                                          );
                                        }),
                                      ],
                                    ),
                                  ),
                                ),
                              if (selectedStudentIndex != null && foundStudents.isNotEmpty && selectedStudentIndex! < foundStudents.length)
                                Card(
                                  elevation: 2,
                                  color: Colors.blue[50],
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.check_circle, color: Colors.blue),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('الطالب المختار: $_selectedStudentName', style: const TextStyle(fontWeight: FontWeight.bold)),
                                              Text('الرقم الجامعي: ${foundStudents[selectedStudentIndex!]['universityId'] ?? foundStudents[selectedStudentIndex!]['studentUniversityId'] ?? ''}',
                                                  style: TextStyle(color: Colors.grey[700])),
                                            ],
                                          ),
                                        ),
                                        IconButton(icon: const Icon(Icons.clear), onPressed: () {
                                          setState(() { selectedStudentIndex = null; _selectedStudentId = null; _selectedStudentName = null; });
                                        }),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_dual('نوع الأشعة:', 'X-ray type:')),
                              const SizedBox(height: 8),
                              Wrap(spacing: 8, runSpacing: 8, children: _buildAllowedXrayTypeButtons()),
                            ],
                          ),
                          const SizedBox(height: 20),
                          _buildXrayTypeForm(),
                          const SizedBox(height: 20),
                          if (_xrayType == 'cbct')
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(color: Colors.orange[50], borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.orange)),
                              child: Row(
                                children: [
                                  Icon(Icons.info, color: Colors.orange[700]),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(_dual('طلب CBCT يحتاج إلى موافقة العميد قبل التنفيذ', 'CBCT request requires dean approval before execution'),
                                        style: TextStyle(color: Colors.orange[700], fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ),
                            ),
                          if (_editingRequestId != null)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)),
                              child: Text(_dual('تعديل الطلب رقم $_editingRequestId', 'Editing request #$_editingRequestId'),
                                  style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold)),
                            ),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed: _submitRequest,
                              style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                              child: Text(_dual(_xrayType == 'cbct' ? 'إرسال الطلب بانتظار الموافقة' : 'إرسال الطلب',
                                  _xrayType == 'cbct' ? 'Submit request awaiting approval' : 'Submit request'),
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                _buildPendingRequestsSection(primaryColor),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<String> _getAllowedXrayTypes() {
    final doctorType = _doctorType?.toLowerCase().trim() ?? '';
    if (doctorType == 'general_doctor' || doctorType == 'general' || doctorType == 'طبيب عام') return ['periapical', 'bitewing'];
    return ['periapical', 'bitewing', 'occlusal', 'panoramic', 'tmj', 'cbct', 'cephalometry'];
  }

  List<Widget> _buildAllowedXrayTypeButtons() {
    final allowedTypes = _getAllowedXrayTypes();
    final allTypes = [
      {'type': 'periapical', 'label': 'Periapical'}, {'type': 'bitewing', 'label': 'Bitewing'},
      {'type': 'occlusal', 'label': 'Occlusal'}, {'type': 'panoramic', 'label': 'Panoramic'},
      {'type': 'tmj', 'label': 'T.M.J.'}, {'type': 'cbct', 'label': 'CBCT'}, {'type': 'cephalometry', 'label': 'Cephalometry'},
    ];
    return allTypes.where((item) => allowedTypes.contains(item['type']))
        .map((item) => _buildXrayTypeButton(item['type'] as String, item['label'] as String)).toList();
  }

  Widget _buildXrayTypeButton(String type, String label) {
    return ElevatedButton(
      onPressed: () {
        setState(() {
          _xrayType = type;
          if (type != 'periapical' && type != 'bitewing') periapicalGridSelected = List.filled(32, false);
          if (type != 'occlusal' && type != 'cbct') _occlusalSelected = null;
        });
      },
      style: ElevatedButton.styleFrom(backgroundColor: _xrayType == type ? Colors.blue : Colors.grey[300], foregroundColor: _xrayType == type ? Colors.white : Colors.black),
      child: Text(label),
    );
  }

  Widget _buildXrayTypeForm() {
    switch (_xrayType) {
      case 'periapical':
      case 'bitewing':
        return _buildPeriapicalBitewingForm();
      case 'occlusal':
      case 'cbct':
        return _buildOcclusalCbctForm();
      case 'panoramic':
      case 'tmj':
      case 'cephalometry':
        return _buildSimpleTypeForm();
      default:
        return Container();
    }
  }

  Widget _buildPeriapicalBitewingForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_xrayType == 'periapical' ? _dual('اختر الأسنان المطلوبة (Periapical)', 'Select required teeth (Periapical)')
            : _dual('اختر الأسنان المطلوبة (Bitewing)', 'Select required teeth (Bitewing)'), style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        if (_isPatientChild)
          Column(
            children: [
              Card(
                elevation: 2,
                color: Colors.blue[50],
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_dual('المريض طفل - يتم عرض النوعين', 'Patient is a child - showing both types'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.blue)),
                      if (_patientAge != null)
                        Text(_dual('العمر: $_patientAge سنة', 'Age: $_patientAge years'), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_dual('الأسنان الدائمة', 'Permanent Teeth'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      const SizedBox(height: 8),
                      SingleChildScrollView(scrollDirection: Axis.horizontal, child: _buildPermanentToothGrid()),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_dual('أسنان الأطفال', 'Deciduous Teeth'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      const SizedBox(height: 8),
                      SingleChildScrollView(scrollDirection: Axis.horizontal, child: _buildDecidouousToothGrid()),
                    ],
                  ),
                ),
              ),
            ],
          ),
        if (!_isPatientChild)
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_dual('الأسنان الدائمة', 'Permanent Teeth'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 8),
                  SingleChildScrollView(scrollDirection: Axis.horizontal, child: _buildPermanentToothGrid()),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Card(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Text(_dual(_isPatientChild ? 'الأسنان المحددة من الشارتين أعلاه' : 'الأسنان المحددة',
                    _isPatientChild ? 'Selected teeth from both charts above' : 'Selected teeth'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                const SizedBox(height: 12),
                Builder(
                  builder: (context) {
                    final List<String> selectedTeeth = [];
                    if (_isPatientChild) {
                      selectedTeeth.addAll([for (int i = 0; i < periapicalGridSelected.length; i++) if (periapicalGridSelected[i]) periapicalGridDisplayLabels[i]]);
                      selectedTeeth.addAll([for (int i = 0; i < deciduousGridSelected.length; i++) if (deciduousGridSelected[i]) deciduousGridDisplayLabels[i]]);
                    } else {
                      selectedTeeth.addAll([for (int i = 0; i < periapicalGridSelected.length; i++) if (periapicalGridSelected[i]) periapicalGridDisplayLabels[i]]);
                    }
                    if (selectedTeeth.isEmpty) {
                      return Text(_dual('لم يتم تحديد أي أسنان بعد', 'No teeth selected yet'), style: TextStyle(color: Colors.orange[700]));
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_dual('الأسنان المحددة:', 'Selected teeth:'), style: const TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Wrap(spacing: 8, runSpacing: 8,
                            children: selectedTeeth.map((t) => Chip(label: Text(t), backgroundColor: Colors.blue[100])).toList()),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPermanentToothGrid() {
    return Column(
      children: [
        Row(children: [...List.generate(8, (i) => _buildPermanentToothBox(i)), const SizedBox(width: 8), ...List.generate(8, (i) => _buildPermanentToothBox(i + 8))]),
        const SizedBox(height: 8),
        Row(children: [...List.generate(8, (i) => _buildPermanentToothBox(i + 16)), const SizedBox(width: 8), ...List.generate(8, (i) => _buildPermanentToothBox(i + 24))]),
      ],
    );
  }

  Widget _buildDecidouousToothGrid() {
    return Column(
      children: [
        Row(children: [...List.generate(5, (i) => _buildDecidouousToothBox(i)), const SizedBox(width: 8), ...List.generate(5, (i) => _buildDecidouousToothBox(i + 5))]),
        const SizedBox(height: 8),
        Row(children: [...List.generate(5, (i) => _buildDecidouousToothBox(i + 10)), const SizedBox(width: 8), ...List.generate(5, (i) => _buildDecidouousToothBox(i + 15))]),
      ],
    );
  }

  Widget _buildPermanentToothBox(int index) {
    final label = periapicalGridDisplayLabels[index];
    return GestureDetector(
      onTap: () => setState(() => periapicalGridSelected[index] = !periapicalGridSelected[index]),
      child: Container(
        alignment: Alignment.center, width: 44, height: 44, margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        decoration: BoxDecoration(color: periapicalGridSelected[index] ? Colors.blue : Colors.grey[200], borderRadius: BorderRadius.circular(4)),
        child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: periapicalGridSelected[index] ? Colors.white : Colors.black)),
      ),
    );
  }

  Widget _buildDecidouousToothBox(int index) {
    final label = deciduousGridDisplayLabels[index];
    return GestureDetector(
      onTap: () => setState(() => deciduousGridSelected[index] = !deciduousGridSelected[index]),
      child: Container(
        alignment: Alignment.center, width: 44, height: 44, margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        decoration: BoxDecoration(color: deciduousGridSelected[index] ? Colors.green : Colors.grey[200], borderRadius: BorderRadius.circular(4)),
        child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: deciduousGridSelected[index] ? Colors.white : Colors.black)),
      ),
    );
  }

  Widget _buildOcclusalCbctForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_dual(_xrayType == 'occlusal' ? 'اختر الفك (Occlusal)' : 'اختر الفك (CBCT)',
            _xrayType == 'occlusal' ? 'Choose the jaw (Occlusal)' : 'Choose the jaw (CBCT)'), style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Card(
          elevation: 2,
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => setState(() => _occlusalSelected = 'upper'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _occlusalSelected == 'upper' ? Colors.blue : Colors.grey[300],
                    foregroundColor: Colors.black, minimumSize: const Size.fromHeight(60),
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(8))),
                  ),
                  child: Text(_dual('الفك العلوي', 'Upper Jaw'), style: const TextStyle(fontSize: 16)),
                ),
              ),
              Container(width: double.infinity, height: 2, color: Colors.grey[400]),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => setState(() => _occlusalSelected = 'lower'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _occlusalSelected == 'lower' ? Colors.blue : Colors.grey[300],
                    foregroundColor: Colors.black, minimumSize: const Size.fromHeight(60),
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.only(bottomLeft: Radius.circular(8), bottomRight: Radius.circular(8))),
                  ),
                  child: Text(_dual('الفك السفلي', 'Lower Jaw'), style: const TextStyle(fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
        if (_occlusalSelected != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_occlusalSelected == 'upper' ? _dual('✓ تم اختيار الفك العلوي', '✓ Upper jaw selected') : _dual('✓ تم اختيار الفك السفلي', '✓ Lower jaw selected'),
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 16)),
          ),
      ],
    );
  }

  Widget _buildSimpleTypeForm() {
    String typeName = '';
    switch (_xrayType) {
      case 'panoramic': typeName = 'Panoramic'; break;
      case 'tmj': typeName = 'T.M.J.'; break;
      case 'cephalometry': typeName = 'Cephalometry'; break;
    }
    return Card(
      elevation: 2,
      color: Colors.green[50],
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            const Icon(Icons.info, color: Colors.green),
            const SizedBox(width: 12),
            Expanded(
              child: Text(_dual('طلب أشعة $typeName - لا يحتاج إلى تحديد أسنان إضافية', 'A $typeName request does not require selecting additional teeth'),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}