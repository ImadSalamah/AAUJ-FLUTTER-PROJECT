// ignore_for_file: use_build_context_synchronously, empty_catches

import 'package:flutter/material.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:async';
import 'dart:convert';
import '../Admin/admin_sidebar.dart';
import 'package:dcs/config/api_config.dart';

class AdminClinicalProceduresForm extends StatefulWidget {
  final String? userName;
  final String? userImageUrl;
  final VoidCallback? onLogout;
  final List<Map<String, dynamic>>? allUsers;

  const AdminClinicalProceduresForm({
    super.key,
    this.userName,
    this.userImageUrl,
    this.onLogout,
    this.allUsers,
  });

  @override
  State<AdminClinicalProceduresForm> createState() =>
      _AdminClinicalProceduresFormState();
}

class _AdminClinicalProceduresFormState
    extends State<AdminClinicalProceduresForm> {
  final String apiBaseUrl = ApiConfig.baseUrl;
  final _formKey = GlobalKey<FormState>();

  String _dual(String arabic, String english) {
    if (!mounted) return english;
    final locale = Localizations.localeOf(context);
    return locale.languageCode == 'ar' ? arabic : english;
  }

  // ─── Form Controllers ────────────────────────────────────────────────────────
  final TextEditingController _dateOfOperationController =
      TextEditingController();
  final TextEditingController _typeOfOperationController =
      TextEditingController();
  final TextEditingController _toothNoController = TextEditingController();
  final TextEditingController _dateOfSecondVisitController =
      TextEditingController();
  final TextEditingController _supervisorNameController =
      TextEditingController();

  // ─── Clinic ──────────────────────────────────────────────────────────────────
  String? _selectedClinic;
  final List<String> _clinics = [
    'A','B','C','D','E','F','G','H','I','J','K'
  ];

  // ─── Patient Search ───────────────────────────────────────────────────────────
  final TextEditingController _patientSearchController =
      TextEditingController();
  final FocusNode _patientSearchFocusNode = FocusNode();

  List<Map<String, dynamic>> foundPatients = [];
  String? _selectedPatientId;
  String? _selectedPatientName;
  String? _selectedPatientIdNumber;
  int? selectedPatientIndex;
  String? patientError;
  bool isSearchingPatient = false;
  Timer? _patientSearchDebounce;

  // ─── Doctor Search ────────────────────────────────────────────────────────────
  final TextEditingController _doctorSearchController =
      TextEditingController();
  List<Map<String, dynamic>> _doctors = [];
  bool _doctorsLoaded = false;
  List<Map<String, dynamic>> foundDoctors = [];
  String? _selectedDoctorName;
  int? selectedDoctorIndex;
  String? doctorError;
  bool isSearchingDoctor = false;
  Timer? _doctorSearchDebounce;

  // ─── Student Search ───────────────────────────────────────────────────────────
  final TextEditingController _studentSearchController =
      TextEditingController();
  List<Map<String, dynamic>> assignedStudentsForPatient = [];
  List<Map<String, dynamic>> foundStudents = [];
  String? _selectedStudentName;
  int? selectedStudentIndex;
  String? studentError;
  bool isSearchingStudent = false;
  bool isLoadingAssignedStudents = false;
  Timer? _studentSearchDebounce;
  static const int _maxStudentsToShow = 30;
  int _studentSearchTotal = 0;

  bool _isLoading = true;
  bool _isSubmitting = false;

  // ─────────────────────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      await _loadDoctors();
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  // ══════════════════════════════════════════════════════════════════════════════
  //  PATIENT SEARCH — بحث مباشر من السيرفر عبر /API/search-patients
  // ══════════════════════════════════════════════════════════════════════════════

  List<Map<String, dynamic>> _parsePatients(String body) {
    try {
      final data = json.decode(body);
      List<dynamic> raw = [];
      if (data is Map && data['data'] is List)
        raw = data['data'] as List;
      else if (data is Map && data['rows'] is List)
        raw = data['rows'] as List;
      else if (data is List)
        raw = data;
      return raw
          .whereType<Map>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  String? _resolvePatientId(Map<String, dynamic> p) {
    final v = p['PATIENT_UID'] ??
        p['patientUid'] ??
        p['patient_uid'] ??
        p['patientId'] ??
        p['PATIENT_ID'] ??
        p['id'] ??
        p['uid'] ??
        p['USER_ID'] ??
        p['UID'];
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  void searchPatient() {
    final query = _patientSearchController.text.trim();
    _patientSearchDebounce?.cancel();

    if (query.isEmpty) {
      if (mounted)
        setState(() {
          foundPatients = [];
          patientError = null;
          isSearchingPatient = false;
        });
      return;
    }

    if (mounted) {
      setState(() {
        selectedPatientIndex = null;
        _selectedPatientId = null;
        _selectedPatientName = null;
        _selectedPatientIdNumber = null;
        _selectedStudentName = null;
        selectedStudentIndex = null;
        foundStudents = [];
        assignedStudentsForPatient = [];
        studentError = null;
        isSearchingPatient = true;
        foundPatients = [];
        patientError = null;
      });
    }

    _patientSearchDebounce =
        Timer(const Duration(milliseconds: 2000), () async {
      if (!mounted) return;

      try {
        final encoded = Uri.encodeQueryComponent(query);
        final r = await http
            .get(Uri.parse('$apiBaseUrl/API/search-patients?search=$encoded'))
            .timeout(const Duration(seconds: 15));

        if (!mounted) return;

        if (r.statusCode == 200) {
          final patients = _parsePatients(r.body);
          setState(() {
            foundPatients = patients;
            isSearchingPatient = false;
            patientError = patients.isEmpty
                ? _dual('لا يوجد مرضى بهذا الاسم أو الرقم', 'No patients found')
                : null;
          });
        } else {
          setState(() {
            foundPatients = [];
            isSearchingPatient = false;
            patientError = _dual('حدث خطأ في البحث', 'Search error');
          });
        }
      } catch (_) {
        if (mounted)
          setState(() {
            foundPatients = [];
            isSearchingPatient = false;
            patientError = _dual('تعذر الاتصال بالسيرفر', 'Connection error');
          });
      }

      // إعادة التركيز على حقل البحث بعد انتهاء البحث
      if (mounted) {
        _patientSearchFocusNode.requestFocus();
        _patientSearchController.selection = TextSelection.fromPosition(
          TextPosition(offset: _patientSearchController.text.length),
        );
      }
    });
  }


  String _buildDisplayName(Map<String, dynamic> p) {
    final parts = [
      p['firstName'] ?? p['FIRSTNAME'] ?? p['first_name'] ?? p['FIRST_NAME'] ?? '',
      p['fatherName'] ?? p['FATHERNAME'] ?? p['father_name'] ?? p['FATHER_NAME'] ?? '',
      p['grandfatherName'] ?? p['GRANDFATHERNAME'] ?? p['grandfather_name'] ?? p['GRANDFATHER_NAME'] ?? '',
      p['familyName'] ?? p['FAMILYNAME'] ?? p['family_name'] ?? p['FAMILY_NAME'] ?? '',
    ].where((e) => e.toString().trim().isNotEmpty).join(' ');
    if (parts.isNotEmpty) return parts;
    final full = p['fullName'] ?? p['FULL_NAME'] ?? p['full_name'] ?? p['PATIENT_NAME'] ?? p['name'] ?? p['NAME'];
    if (full != null && full.toString().trim().isNotEmpty) return full.toString();
    return _dual('مريض بدون اسم', 'Patient without name');
  }

  // ══════════════════════════════════════════════════════════════════════════════
  //  DOCTORS
  // ══════════════════════════════════════════════════════════════════════════════

  Future<void> _loadDoctors() async {
    if (_doctorsLoaded) return;
    try {
      final r = await http
          .get(Uri.parse('$apiBaseUrl/API/doctors'))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode == 200) {
        final data = json.decode(r.body);
        List<dynamic> raw = [];
        if (data is Map && data['data'] is List)
          raw = data['data'] as List;
        else if (data is List)
          raw = data;

        final processed = raw.whereType<Map>().map((d) {
          final m = d.map((k, v) => MapEntry(k.toString(), v));
          return {
            'id': m['id']?.toString() ?? m['uid']?.toString() ?? '',
            'uid': m['uid']?.toString() ?? m['id']?.toString() ?? '',
            'fullName': m['fullName']?.toString() ?? m['FULL_NAME']?.toString() ?? 'Doctor',
            'firstName': m['firstName']?.toString() ?? '',
            'specialization': m['specialization']?.toString() ?? '',
            'email': m['email']?.toString() ?? '',
            'searchText': [
              m['fullName'], m['firstName'], m['fatherName'],
              m['grandfatherName'], m['familyName'],
              m['specialization'], m['email'], m['id'], m['uid'],
            ].where((e) => e != null && e.toString().isNotEmpty)
                .map((e) => e.toString().toLowerCase())
                .join(' '),
          };
        }).toList();

        if (mounted) {
          setState(() {
            _doctors = processed;
            _doctorsLoaded = true;
          });
        }
      }
    } catch (_) {}
  }

  void searchDoctor() {
    final query = _doctorSearchController.text.trim();
    _doctorSearchDebounce?.cancel();

    if (query.isEmpty) {
      if (mounted)
        setState(() {
          foundDoctors = [];
          doctorError = null;
          isSearchingDoctor = false;
        });
      return;
    }

    if (mounted)
      setState(() {
        isSearchingDoctor = true;
        foundDoctors = [];
        doctorError = null;
      });

    final lowered = query.toLowerCase();
    _doctorSearchDebounce = Timer(const Duration(milliseconds: 250), () {
      final filtered = _doctors
          .where((d) => (d['searchText']?.toString() ?? '').contains(lowered))
          .toList();
      if (mounted)
        setState(() {
          foundDoctors = filtered;
          doctorError = filtered.isEmpty
              ? _dual('لا يوجد أطباء بهذا الاسم', 'No doctors found')
              : null;
          isSearchingDoctor = false;
        });
    });
  }

  // ══════════════════════════════════════════════════════════════════════════════
  //  ASSIGNED STUDENTS
  // ══════════════════════════════════════════════════════════════════════════════

  Future<void> _loadAssignedStudentsForPatient(String? patientId) async {
    if (patientId == null || patientId.isEmpty) {
      if (mounted)
        setState(() {
          assignedStudentsForPatient = [];
          foundStudents = [];
          studentError = null;
          isLoadingAssignedStudents = false;
        });
      return;
    }

    if (mounted)
      setState(() {
        isLoadingAssignedStudents = true;
        foundStudents = [];
        studentError = null;
      });

    try {
      final r = await http
          .get(Uri.parse('$apiBaseUrl/API/patient_assignments/$patientId'))
          .timeout(const Duration(seconds: 10));

      List<Map<String, dynamic>> assigned = [];
      if (r.statusCode == 200) {
        final data = json.decode(r.body);
        if (data is List) {
          for (final item in data) {
            if (item is Map) {
              final m = Map<String, dynamic>.from(item);
              assigned.add({
                'id': m['STUDENT_ID']?.toString() ?? '',
                'userId': m['STUDENT_ID']?.toString() ?? '',
                'firstName': m['FIRST_NAME']?.toString() ?? '',
                'fullName': m['FULL_NAME']?.toString() ?? '',
                'universityId': m['STUDENT_UNIVERSITY_ID']?.toString() ?? '',
                'studentUniversityId': m['STUDENT_UNIVERSITY_ID']?.toString() ?? '',
                'searchText': [
                  m['FULL_NAME'], m['FIRST_NAME'],
                  m['STUDENT_ID'], m['STUDENT_UNIVERSITY_ID'],
                ].where((e) => e != null && e.toString().isNotEmpty)
                    .map((e) => e.toString().toLowerCase())
                    .join(' '),
              });
            }
          }
        }
      }

      if (mounted)
        setState(() {
          assignedStudentsForPatient = assigned;
          isLoadingAssignedStudents = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          assignedStudentsForPatient = [];
          isLoadingAssignedStudents = false;
        });
    }
  }

  // ══════════════════════════════════════════════════════════════════════════════
  //  STUDENT SEARCH
  // ══════════════════════════════════════════════════════════════════════════════

  void searchStudent() {
    if (_selectedPatientId == null || _selectedPatientId!.isEmpty) {
      if (mounted)
        setState(() {
          foundStudents = [];
          studentError = _dual('يرجى اختيار مريض أولاً', 'Please select a patient first');
          isSearchingStudent = false;
        });
      return;
    }

    final query = _studentSearchController.text.trim();
    _studentSearchDebounce?.cancel();

    if (query.isEmpty) {
      if (mounted)
        setState(() {
          foundStudents = [];
          studentError = null;
          isSearchingStudent = false;
        });
      return;
    }

    if (mounted)
      setState(() {
        isSearchingStudent = true;
        foundStudents = [];
        studentError = null;
        _studentSearchTotal = 0;
      });

    final lowered = query.toLowerCase();
    _studentSearchDebounce = Timer(const Duration(milliseconds: 250), () {
      final filtered = assignedStudentsForPatient
          .where((s) => (s['searchText']?.toString() ?? '').contains(lowered))
          .toList();
      final limited = filtered.length > _maxStudentsToShow
          ? filtered.take(_maxStudentsToShow).toList()
          : filtered;
      if (mounted)
        setState(() {
          foundStudents = limited;
          _studentSearchTotal = filtered.length;
          studentError = filtered.isEmpty
              ? _dual('لا يوجد طلاب بهذا الاسم', 'No students found')
              : null;
          isSearchingStudent = false;
        });
    });
  }

  // ══════════════════════════════════════════════════════════════════════════════
  //  SUBMIT
  // ══════════════════════════════════════════════════════════════════════════════

  String _generateProcedureId() =>
      'PROC_${DateTime.now().millisecondsSinceEpoch}_${DateTime.now().microsecond}';

  Future<void> _submitForm() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedPatientIdNumber == null) {
      _showErrorSnackBar(_dual('يرجى اختيار مريض صالح', 'Please select a valid patient'));
      return;
    }
    if (_selectedDoctorName == null || _selectedDoctorName!.isEmpty) {
      _showErrorSnackBar(_dual('يرجى اختيار طبيب', 'Please select a doctor'));
      return;
    }

    if (mounted) setState(() => _isSubmitting = true);

    try {
      final r = await http.post(
        Uri.parse('$apiBaseUrl/API/clinical_procedures'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'PROCEDURE_ID': _generateProcedureId(),
          'CLINIC_NAME': _selectedClinic,
          'DATE_OF_OPERATION': _dateOfOperationController.text,
          'DATE_OF_SECOND_VISIT': _dateOfSecondVisitController.text.isNotEmpty
              ? _dateOfSecondVisitController.text
              : null,
          'PATIENT_ID': _selectedPatientId,
          'PATIENT_ID_NUMBER': _selectedPatientIdNumber,
          'PATIENT_NAME': _selectedPatientName,
          'STUDENT_NAME': _selectedStudentName,
          'SUPERVISOR_NAME': _selectedDoctorName,
          'TOOTH_NO': _toothNoController.text,
          'TYPE_OF_OPERATION': _typeOfOperationController.text,
        }),
      );

      if (r.statusCode == 200 || r.statusCode == 201) {
        _showSuccessSnackBar(_dual('تم حفظ بيانات العملية السريرية بنجاح!',
            'Clinical procedure saved successfully!'));
        _resetForm();
      } else {
        _showErrorSnackBar(_dual('فشل حفظ بيانات العملية: ${r.statusCode}',
            'Failed to save procedure: ${r.statusCode}'));
      }
    } catch (e) {
      _showErrorSnackBar(_dual('خطأ في حفظ بيانات العملية: $e', 'Error: $e'));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    for (final c in [
      _dateOfOperationController,
      _typeOfOperationController,
      _toothNoController,
      _dateOfSecondVisitController,
      _studentSearchController,
      _patientSearchController,
      _doctorSearchController,
    ]) {
      c.clear();
    }
    if (mounted)
      setState(() {
        _selectedClinic = null;
        _selectedPatientId = null;
        _selectedPatientName = null;
        _selectedPatientIdNumber = null;
        _selectedStudentName = null;
        _selectedDoctorName = null;
        selectedPatientIndex = null;
        selectedStudentIndex = null;
        selectedDoctorIndex = null;
        foundPatients = [];
        foundStudents = [];
        foundDoctors = [];
        assignedStudentsForPatient = [];
        _isSubmitting = false;
      });
  }

  // ══════════════════════════════════════════════════════════════════════════════
  //  DISPOSE
  // ══════════════════════════════════════════════════════════════════════════════

  @override
  void dispose() {
    _studentSearchDebounce?.cancel();
    _doctorSearchDebounce?.cancel();
    _patientSearchDebounce?.cancel();
    _patientSearchFocusNode.dispose();
    for (final c in [
      _dateOfOperationController,
      _typeOfOperationController,
      _toothNoController,
      _dateOfSecondVisitController,
      _supervisorNameController,
      _studentSearchController,
      _patientSearchController,
      _doctorSearchController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ══════════════════════════════════════════════════════════════════════════════
  //  HELPERS
  // ══════════════════════════════════════════════════════════════════════════════

  void _showErrorSnackBar(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));

  void _showSuccessSnackBar(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: Colors.green));

  AdminSidebar _buildSidebar() => AdminSidebar(
        primaryColor: const Color(0xFF2A7A94),
        accentColor: Colors.teal,
        userName: widget.userName,
        userImageUrl: widget.userImageUrl,
        onLogout: widget.onLogout,
        parentContext: context,
        collapsed: false,
        translate: (ctx, txt) => txt,
        allUsers: widget.allUsers,
        userRole: 'admin',
      );

  // ══════════════════════════════════════════════════════════════════════════════
  //  BUILD
  // ══════════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2A7A94);

    if (_isLoading) {
      return Scaffold(
        body: Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const CircularProgressIndicator(color: primaryColor),
            const SizedBox(height: 20),
            Text(_dual('جاري تحميل البيانات...', 'Loading data...'),
                style: const TextStyle(color: primaryColor)),
          ]),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: primaryColor,
        elevation: 0,
        title: Text(
            _dual('نموذج الإجراءات السريرية', 'Clinical Procedures Form'),
            style: const TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      drawer: _buildSidebar(),
      body: Container(
        color: primaryColor.withAlpha(15),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: ListView(children: [
              // ── Patient Search Card ─────────────────────────────────────────
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_dual('بحث عن مريض', 'Search for a patient'),
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: primaryColor)),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(
                          child: TextField(
                            controller: _patientSearchController,
                            focusNode: _patientSearchFocusNode,
                            decoration: InputDecoration(
                              labelText: _dual(
                                  'ابحث عن مريض (الاسم أو رقم الهوية أو الملف الطبي)',
                                  'Search patient (name, ID, or medical record)'),
                              prefixIcon: const Icon(Icons.person_search),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            onChanged: (_) => searchPatient(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: isSearchingPatient
                                ? const CircularProgressIndicator(strokeWidth: 2)
                                : IconButton(
                                    icon: const Icon(Icons.search),
                                    onPressed: searchPatient),
                          ),
                        ),
                      ]),
                      if (patientError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(patientError!,
                              style: const TextStyle(color: Colors.red)),
                        ),
                    ],
                  ),
                ),
              ),

              // ── Patient Results ─────────────────────────────────────────────
              if (foundPatients.isNotEmpty && selectedPatientIndex == null)
                Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _dual('نتائج البحث (${foundPatients.length})',
                              'Search results (${foundPatients.length})'),
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: primaryColor),
                        ),
                        const SizedBox(height: 8),
                        ...foundPatients.asMap().entries.map((e) {
                          final i = e.key;
                          final p = e.value;
                          final displayName = _buildDisplayName(p);
                          final idNumber = p['idNumber'] ?? p['IDNUMBER'] ?? p['id_number'] ?? p['ID_NUMBER'] ?? 'N/A';
                          final patientId = _resolvePatientId(p) ?? 'N/A';
                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            color: selectedPatientIndex == i ? Colors.blue[50] : null,
                            child: ListTile(
                              leading: const Icon(Icons.person),
                              title: Text(displayName,
                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_dual('رقم الهوية: $idNumber', 'ID Number: $idNumber')),
                                  Text(_dual('معرف المريض: $patientId', 'Patient ID: $patientId')),
                                  if (p['medicalRecordNo'] != null || p['MEDICAL_RECORD_NO'] != null)
                                    Text(_dual(
                                      'رقم الملف الطبي: ${p['medicalRecordNo'] ?? p['MEDICAL_RECORD_NO']}',
                                      'Medical record: ${p['medicalRecordNo'] ?? p['MEDICAL_RECORD_NO']}',
                                    )),
                                ],
                              ),
                              trailing: selectedPatientIndex == i
                                  ? const Icon(Icons.check_circle, color: Colors.green)
                                  : const Icon(Icons.arrow_forward_ios, size: 16),
                              onTap: () {
                                final pid = _resolvePatientId(p);
                                setState(() {
                                  selectedPatientIndex = i;
                                  _selectedPatientId = pid;
                                  _selectedPatientName = displayName;
                                  _selectedPatientIdNumber =
                                      p['IDNUMBER']?.toString() ??
                                          p['idNumber']?.toString() ??
                                          p['ID_NUMBER']?.toString() ??
                                          p['id_number']?.toString();
                                });
                                _loadAssignedStudentsForPatient(pid);
                                FocusScope.of(context).unfocus();
                              },
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

              // ── Selected Patient Banner ─────────────────────────────────────
              if (selectedPatientIndex != null &&
                  foundPatients.isNotEmpty &&
                  selectedPatientIndex! < foundPatients.length)
                Card(
                  elevation: 2,
                  color: Colors.green[50],
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      const Icon(Icons.check_circle, color: Colors.green),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              _dual('المريض المختار: $_selectedPatientName',
                                  'Selected patient: $_selectedPatientName'),
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text(
                              _dual('رقم الهوية: $_selectedPatientIdNumber',
                                  'ID Number: $_selectedPatientIdNumber'),
                              style: TextStyle(color: Colors.grey[700])),
                          if (_selectedPatientId != null &&
                              _selectedPatientId != _selectedPatientIdNumber)
                            Text(
                                _dual('معرف النظام: $_selectedPatientId',
                                    'System ID: $_selectedPatientId'),
                                style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        ],
                      )),
                      IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() {
                          selectedPatientIndex = null;
                          _selectedPatientId = null;
                          _selectedPatientName = null;
                          _selectedPatientIdNumber = null;
                          assignedStudentsForPatient = [];
                          foundStudents = [];
                          _studentSearchController.clear();
                          studentError = null;
                        }),
                      ),
                    ]),
                  ),
                ),

              // ── Clinical Procedure Details ──────────────────────────────────
              if (_selectedPatientId != null)
                Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            _dual('تفاصيل الإجراء السريري', 'Clinical Procedure Details'),
                            style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: primaryColor)),
                        const SizedBox(height: 16),

                        // Date of Operation
                        _buildDateField(
                          controller: _dateOfOperationController,
                          label: _dual('تاريخ العملية *', 'Date of operation *'),
                          required: true,
                        ),
                        const SizedBox(height: 16),

                        // Type of Operation
                        TextFormField(
                          controller: _typeOfOperationController,
                          decoration: InputDecoration(
                            labelText: _dual('نوع العملية *', 'Type of operation *'),
                            border: const OutlineInputBorder(),
                          ),
                          validator: (v) => (v == null || v.isEmpty) ? _dual('مطلوب', 'Required') : null,
                        ),
                        const SizedBox(height: 16),

                        // Tooth Number
                        TextFormField(
                          controller: _toothNoController,
                          decoration: InputDecoration(
                            labelText: _dual('رقم السن *', 'Tooth number *'),
                            border: const OutlineInputBorder(),
                          ),
                          validator: (v) => (v == null || v.isEmpty) ? _dual('مطلوب', 'Required') : null,
                        ),
                        const SizedBox(height: 16),

                        // Clinic Dropdown
                        DropdownButtonFormField<String>(
                          decoration: InputDecoration(
                            labelText: _dual('اسم العيادة *', 'Clinic name *'),
                            border: const OutlineInputBorder(),
                          ),
                          value: _selectedClinic,
                          items: [
                            DropdownMenuItem<String>(
                                value: null,
                                child: Text(_dual('اختر العيادة', 'Choose clinic'))),
                            ..._clinics.map((c) => DropdownMenuItem<String>(
                                  value: c,
                                  child: Text(_dual('العيادة $c', 'Clinic $c')),
                                )),
                          ],
                          onChanged: (v) => setState(() => _selectedClinic = v),
                          validator: (v) => (v == null || v.isEmpty) ? _dual('مطلوب', 'Required') : null,
                        ),
                        const SizedBox(height: 16),

                        // ── Doctor Search ─────────────────────────────────────
                        Text(_dual('اختر الطبيب المشرف: *', 'Select supervising doctor: *')),
                        const SizedBox(height: 8),
                        Card(
                          elevation: 1,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _doctorSearchController,
                                      decoration: InputDecoration(
                                        labelText: _dual(
                                            'ابحث عن طبيب (الاسم أو التخصص)',
                                            'Search doctor (name or specialization)'),
                                        prefixIcon: const Icon(Icons.medical_services),
                                        border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(8)),
                                      ),
                                      onChanged: (_) => searchDoctor(),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Center(
                                      child: isSearchingDoctor
                                          ? const CircularProgressIndicator(strokeWidth: 2)
                                          : IconButton(
                                              icon: const Icon(Icons.search),
                                              onPressed: searchDoctor),
                                    ),
                                  ),
                                ]),
                                if (doctorError != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(doctorError!,
                                        style: const TextStyle(color: Colors.red)),
                                  ),
                              ],
                            ),
                          ),
                        ),

                        // Doctor Results
                        if (foundDoctors.isNotEmpty && selectedDoctorIndex == null)
                          Card(
                            elevation: 1,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _dual('نتائج الأطباء (${foundDoctors.length})',
                                        'Doctors (${foundDoctors.length})'),
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: primaryColor),
                                  ),
                                  const SizedBox(height: 8),
                                  ...foundDoctors.asMap().entries.map((e) {
                                    final i = e.key;
                                    final d = e.value;
                                    final fullName = d['fullName']?.toString() ?? 'Doctor';
                                    final spec = d['specialization']?.toString() ?? '';
                                    return Card(
                                      margin: const EdgeInsets.symmetric(vertical: 4),
                                      color: selectedDoctorIndex == i ? Colors.blue[50] : null,
                                      child: ListTile(
                                        leading: const Icon(Icons.medical_services),
                                        title: Text(fullName,
                                            style: const TextStyle(fontWeight: FontWeight.bold)),
                                        subtitle: spec.isNotEmpty
                                            ? Text(_dual('التخصص: $spec', 'Specialization: $spec'))
                                            : null,
                                        trailing: selectedDoctorIndex == i
                                            ? const Icon(Icons.check_circle, color: Colors.green)
                                            : const Icon(Icons.arrow_forward_ios, size: 16),
                                        onTap: () {
                                          setState(() {
                                            selectedDoctorIndex = i;
                                            _selectedDoctorName = fullName;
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

                        // Selected Doctor Banner
                        if (selectedDoctorIndex != null &&
                            foundDoctors.isNotEmpty &&
                            selectedDoctorIndex! < foundDoctors.length)
                          Card(
                            elevation: 2,
                            color: Colors.blue[50],
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(children: [
                                const Icon(Icons.check_circle, color: Colors.blue),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                        _dual('الطبيب المختار: $_selectedDoctorName',
                                            'Selected doctor: $_selectedDoctorName'),
                                        style: const TextStyle(fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 4),
                                    Text(
                                      _dual(
                                        'التخصص: ${foundDoctors[selectedDoctorIndex!]['specialization'] ?? ''}',
                                        'Specialization: ${foundDoctors[selectedDoctorIndex!]['specialization'] ?? ''}',
                                      ),
                                      style: TextStyle(color: Colors.grey[700]),
                                    ),
                                  ],
                                )),
                                IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () => setState(() {
                                    selectedDoctorIndex = null;
                                    _selectedDoctorName = null;
                                  }),
                                ),
                              ]),
                            ),
                          ),

                        const SizedBox(height: 16),

                        // ── Student Search ────────────────────────────────────
                        _buildStudentSection(primaryColor),
                        const SizedBox(height: 16),

                        // Date of Second Visit
                        _buildDateField(
                          controller: _dateOfSecondVisitController,
                          label: _dual('تاريخ الزيارة الثانية (اختياري)',
                              'Second visit date (optional)'),
                          required: false,
                          initialFromController: _dateOfOperationController,
                        ),
                        const SizedBox(height: 24),

                        // Submit Button
                        SizedBox(
                          height: 50,
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: (_isSubmitting ||
                                    _selectedDoctorName == null ||
                                    _selectedStudentName == null)
                                ? null
                                : _submitForm,
                            child: _isSubmitting
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                        const CircularProgressIndicator(
                                            color: Colors.white, strokeWidth: 2),
                                        const SizedBox(width: 8),
                                        Text(_dual('جاري الحفظ...', 'Saving...'),
                                            style: const TextStyle(
                                                fontSize: 16, color: Colors.white)),
                                      ])
                                : Text(_dual('حفظ النموذج', 'Save form'),
                                    style: const TextStyle(fontSize: 16, color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              const SizedBox(height: 20),
            ]),
          ),
        ),
      ),
    );
  }

  // ── Date Field ─────────────────────────────────────────────────────────────
  Widget _buildDateField({
    required TextEditingController controller,
    required String label,
    required bool required,
    TextEditingController? initialFromController,
  }) {
    return GestureDetector(
      onTap: () async {
        FocusScope.of(context).requestFocus(FocusNode());
        DateTime initial = DateTime.now();
        if (initialFromController != null && initialFromController.text.isNotEmpty) {
          try { initial = DateTime.parse(initialFromController.text); } catch (_) {}
        }
        final picked = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null && mounted) {
          setState(() => controller.text = picked.toIso8601String().split('T')[0]);
        }
      },
      child: AbsorbPointer(
        child: TextFormField(
          controller: controller,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            suffixIcon: const Icon(Icons.calendar_today),
          ),
          validator: required
              ? (v) => (v == null || v.isEmpty) ? _dual('مطلوب', 'Required') : null
              : null,
        ),
      ),
    );
  }

  // ── Student Section ────────────────────────────────────────────────────────
  Widget _buildStudentSection(Color primaryColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_dual('اختر الطالب المسؤول: *', 'Select responsible student: *')),
        const SizedBox(height: 8),
        Card(
          elevation: 1,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isLoadingAssignedStudents)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(children: [
                      const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 8),
                      Text(
                          _dual('جاري تحميل الطلاب المسندين...',
                              'Loading assigned students...'),
                          style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ]),
                  ),
                if (!isLoadingAssignedStudents && assignedStudentsForPatient.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _dual('${assignedStudentsForPatient.length} طالب مسند لهذا المريض',
                          '${assignedStudentsForPatient.length} students assigned'),
                      style: const TextStyle(fontSize: 12, color: Colors.teal),
                    ),
                  ),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _studentSearchController,
                      enabled: !isLoadingAssignedStudents,
                      decoration: InputDecoration(
                        labelText: _dual(
                            'ابحث عن طالب (الاسم أو الرقم الجامعي)',
                            'Search student (name or university ID)'),
                        prefixIcon: const Icon(Icons.school),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onChanged: (_) => searchStudent(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: isSearchingStudent
                          ? const CircularProgressIndicator(strokeWidth: 2)
                          : IconButton(
                              icon: const Icon(Icons.search),
                              onPressed: searchStudent),
                    ),
                  ),
                ]),
                if (studentError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(studentError!, style: const TextStyle(color: Colors.red)),
                  ),
              ],
            ),
          ),
        ),

        // Student Results
        if (foundStudents.isNotEmpty && selectedStudentIndex == null)
          Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _dual(
                      _studentSearchTotal > _maxStudentsToShow
                          ? 'نتائج الطلاب (${foundStudents.length} من $_studentSearchTotal)'
                          : 'نتائج الطلاب (${foundStudents.length})',
                      _studentSearchTotal > _maxStudentsToShow
                          ? 'Students (${foundStudents.length} of $_studentSearchTotal)'
                          : 'Students (${foundStudents.length})',
                    ),
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.bold, color: primaryColor),
                  ),
                  const SizedBox(height: 8),
                  ...foundStudents.asMap().entries.map((e) {
                    final i = e.key;
                    final s = e.value;
                    final name = s['fullName']?.toString() ?? _dual('طالب بدون اسم', 'Student');
                    final uid = s['universityId']?.toString() ??
                        s['studentUniversityId']?.toString() ?? 'N/A';
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: selectedStudentIndex == i ? Colors.blue[50] : null,
                      child: ListTile(
                        leading: const Icon(Icons.school),
                        title: Text(name,
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(_dual('الرقم الجامعي: $uid', 'University ID: $uid')),
                        trailing: selectedStudentIndex == i
                            ? const Icon(Icons.check_circle, color: Colors.green)
                            : const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: () {
                          setState(() {
                            selectedStudentIndex = i;
                            _selectedStudentName = name;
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

        // Selected Student Banner
        if (selectedStudentIndex != null &&
            foundStudents.isNotEmpty &&
            selectedStudentIndex! < foundStudents.length)
          Card(
            elevation: 2,
            color: Colors.blue[50],
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                const Icon(Icons.check_circle, color: Colors.blue),
                const SizedBox(width: 8),
                Expanded(
                    child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        _dual('الطالب المختار: $_selectedStudentName',
                            'Selected student: $_selectedStudentName'),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(
                      _dual(
                        'الرقم الجامعي: ${foundStudents[selectedStudentIndex!]['universityId'] ?? foundStudents[selectedStudentIndex!]['studentUniversityId'] ?? ''}',
                        'University ID: ${foundStudents[selectedStudentIndex!]['universityId'] ?? foundStudents[selectedStudentIndex!]['studentUniversityId'] ?? ''}',
                      ),
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                  ],
                )),
                IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() {
                    selectedStudentIndex = null;
                    _selectedStudentName = null;
                  }),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}