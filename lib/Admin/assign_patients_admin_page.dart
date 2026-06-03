// ignore_for_file: use_build_context_synchronously, duplicate_ignore

import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:async';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/language_provider.dart';
import 'admin_sidebar.dart';
import 'package:dcs/config/api_config.dart';

class AssignPatientsAdminPage extends StatefulWidget {
  final String? userName;
  final String? userImageUrl;
  final VoidCallback? onLogout;
  final List<Map<String, dynamic>> allUsers;

  const AssignPatientsAdminPage({
    super.key,
    this.userName,
    this.userImageUrl,
    this.onLogout,
    this.allUsers = const [],
  });

  @override
  State<AssignPatientsAdminPage> createState() =>
      _AssignPatientsAdminPageState();
}

class _AssignPatientsAdminPageState extends State<AssignPatientsAdminPage> {
  final String _apiBaseUrl = ApiConfig.baseUrl;
  List<Map<String, dynamic>> _students = [];
  List<Map<String, dynamic>> _patients = [];
  List<Map<String, dynamic>> _currentAssignments = [];
  String? _selectedPatientId;
  List<String> _selectedStudentIds = [];
  bool _isLoading = true;
  bool _saving = false;
  bool _clearing = false;
  String _filteredPatientSearchQuery = '';
  String _filteredStudentSearchQuery = '';
  bool isSidebarOpen = false;

  int _studentPageIndex = 0;
  static const int _studentsPerPage = 10;

  // Pagination للمرضى
  int _patientPageIndex = 0;
  static const int _patientsPerPage = 20;

  Timer? _patientSearchTimer;
  Timer? _studentSearchTimer;

  final Map<String, Map<String, String>> _translations = {
    'manage_patient_assignments': {
      'ar': 'إدارة تعيين المرضى للطلاب',
      'en': 'Manage Patient Assignments'
    },
    'patients': {'ar': 'المرضى', 'en': 'Patients'},
    'students': {'ar': 'الطلاب', 'en': 'Students'},
    'assignments': {'ar': 'التعيينات', 'en': 'Assignments'},
    'search_patient': {'ar': 'ابحث عن المريض', 'en': 'Search Patient'},
    'search_patient_hint': {
      'ar': 'ابحث باسم المريض أو رقم الهوية',
      'en': 'Search by patient name or ID number'
    },
    'search_student_hint': {
      'ar': 'ابحث باسم الطالب أو الرقم الجامعي',
      'en': 'Search by student name or university ID'
    },
    'select_responsible_students': {
      'ar': 'اختر الطلاب المسؤولين:',
      'en': 'Select Responsible Students:'
    },
    'selected_patient': {'ar': 'المريض المختار:', 'en': 'Selected Patient:'},
    'id_number': {'ar': 'رقم الهوية:', 'en': 'ID Number:'},
    'currently_assigned_to': {
      'ar': 'معين حالياً لـ',
      'en': 'Currently assigned to'
    },
    'students_assigned': {'ar': 'طالب', 'en': 'students'},
    'assigned_students': {
      'ar': 'الطلاب المعينين:',
      'en': 'Assigned Students:'
    },
    'assigned_patients': {
      'ar': 'المرضى المعينين',
      'en': 'Assigned Patients'
    },
    'currently_assigned': {'ar': 'معين حالياً', 'en': 'Currently Assigned'},
    'add_new_students': {
      'ar': 'يمكنك إضافة طلاب جدد أو إزالة الطلاب الحاليين',
      'en': 'You can add new students or remove current ones'
    },
    'selected_students': {'ar': 'تم اختيار', 'en': 'Selected'},
    'students_count': {'ar': 'طالب', 'en': 'students'},
    'add_new': {'ar': 'سيتم إضافة', 'en': 'Will add'},
    'new_students': {'ar': 'طالب جديد', 'en': 'new students'},
    'remove_students': {'ar': 'سيتم إزالة', 'en': 'Will remove'},
    'students_removed': {'ar': 'طالب', 'en': 'students'},
    'no_changes': {
      'ar': 'لم يتم إجراء أي تغييرات',
      'en': 'No changes made'
    },
    'save_changes': {'ar': 'حفظ التغييرات', 'en': 'Save Changes'},
    'cancel': {'ar': 'إلغاء', 'en': 'Cancel'},
    'patients_list': {'ar': 'قائمة المرضى', 'en': 'Patients List'},
    'no_name': {'ar': 'بدون اسم', 'en': 'No Name'},
    'university_id': {'ar': 'الرقم الجامعي:', 'en': 'University ID:'},
    'delete_assignments': {
      'ar': 'حذف التعيينات',
      'en': 'Delete Assignments'
    },
    'no_search_results': {
      'ar': 'لا توجد نتائج للبحث',
      'en': 'No search results'
    },
    'no_students_available': {
      'ar': 'لا توجد طلاب متاحين',
      'en': 'No students available'
    },
    'please_select_patient_and_students': {
      'ar': 'الرجاء اختيار مريض وطالب واحد على الأقل',
      'en': 'Please select a patient and at least one student'
    },
    'assignment_success': {
      'ar': 'تم تعيين المريض بنجاح',
      'en': 'Patient assigned successfully'
    },
    'assignment_failed': {
      'ar': 'حدث خطأ في التعيين',
      'en': 'Assignment failed'
    },
    'remove_assignment_success': {
      'ar': 'تم إزالة تعيين المريض بنجاح',
      'en': 'Patient assignment removed successfully'
    },
    'remove_assignment_failed': {
      'ar': 'فشل في إزالة التعيين',
      'en': 'Failed to remove assignment'
    },
    'clear_all_success': {
      'ar': 'تم إزالة جميع التعيينات بنجاح',
      'en': 'All assignments cleared successfully'
    },
    'clear_all_failed': {
      'ar': 'فشل إزالة التعيينات',
      'en': 'Failed to clear assignments'
    },
    'confirm_delete_all': {
      'ar': 'تأكيد الحذف الكلي',
      'en': 'Confirm Delete All'
    },
    'confirm_delete_all_message': {
      'ar': 'هل أنت متأكد أنك تريد إزالة جميع تعيينات المرضى؟',
      'en': 'Are you sure you want to remove all patient assignments?'
    },
    'delete_options': {
      'ar': 'خيارات حذف التعيين',
      'en': 'Delete Options'
    },
    'currently_assigned_to_students': {
      'ar': 'هذا المريض معين حالياً للطلاب:',
      'en': 'This patient is currently assigned to students:'
    },
    'choose_action': {
      'ar': 'اختر الإجراء المطلوب:',
      'en': 'Choose the required action:'
    },
    'delete_this_assignment_only': {
      'ar': 'حذف تعيين هذا المريض فقط',
      'en': 'Delete this patient assignment only'
    },
    'delete_all_assignments': {
      'ar': 'حذف جميع التعيينات',
      'en': 'Delete all assignments'
    },
    'failed_to_load_data': {
      'ar': 'فشل في تحميل البيانات الأساسية',
      'en': 'Failed to load basic data'
    },
    'server_connection_error': {
      'ar': 'خطأ في الاتصال بالسيرفر',
      'en': 'Server connection error'
    },
    'login_required': {
      'ar': 'الرجاء تسجيل الدخول مرة أخرى',
      'en': 'Please sign in again'
    },
    'no_patients_assigned': {
      'ar': 'لا يوجد مرضى معينين',
      'en': 'No assigned patients'
    },
    'page': {'ar': 'صفحة', 'en': 'Page'},
    'of': {'ar': 'من', 'en': 'of'},
    'prev': {'ar': 'السابق', 'en': 'Prev'},
    'next': {'ar': 'التالي', 'en': 'Next'},
    'showing_patients': {'ar': 'عرض', 'en': 'Showing'},
    'loading_patients': {
      'ar': 'جاري تحميل المرضى...',
      'en': 'Loading patients...'
    },
  };

  String _tr(BuildContext context, String key) {
    final languageProvider =
        Provider.of<LanguageProvider>(context, listen: false);
    return _translations[key]
            ?[languageProvider.currentLocale.languageCode] ??
        key;
  }

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  Future<Map<String, String>> _getAuthHeaders() async {
    final token = await _getToken();
    if (token == null || token.isEmpty) {
      throw StateError('auth token missing');
    }
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  void _handleMissingToken() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_tr(context, 'login_required'))),
    );
    widget.onLogout?.call();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _patientSearchTimer?.cancel();
    _studentSearchTimer?.cancel();
    super.dispose();
  }

  // ✅ الحل الرئيسي: جيب كل المرضى من كل الصفحات
  Future<void> _loadAllPatients(Map<String, String> headers) async {
    List<Map<String, dynamic>> allPatients = [];
    int page = 1;
    const int limit = 500;

    while (true) {
      final response = await http.get(
        Uri.parse('$_apiBaseUrl/API/patients?page=$page&limit=$limit'),
        headers: headers,
      );

      if (response.statusCode != 200) break;

      final decoded = json.decode(response.body);
      List<Map<String, dynamic>> patients = [];

      // السيرفر بيرجع { page, limit, count, data: [...] }
      if (decoded is Map && decoded['data'] is List) {
        patients = (decoded['data'] as List)
            .map<Map<String, dynamic>>(
                (item) => Map<String, dynamic>.from(item as Map))
            .toList();
      } else if (decoded is List) {
        // fallback لو رجع list مباشرة
        patients = decoded
            .map<Map<String, dynamic>>(
                (item) => Map<String, dynamic>.from(item as Map))
            .toList();
      }

      if (patients.isEmpty) break;
      allPatients.addAll(patients);

      // إذا رجع أقل من الـ limit وصلنا للنهاية
      if (patients.length < limit) break;
      page++;
    }

    setState(() => _patients = allPatients);
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final headers = await _getAuthHeaders();

      // تحميل الطلاب والمرضى بالتوازي
      await Future.wait([
        _loadStudents(),
        _loadAllPatients(headers), // ✅ بدل السطر القديم
      ]);

      http.Response assignmentsResponse;
      try {
        assignmentsResponse = await http.get(
          Uri.parse('$_apiBaseUrl/API/patient_assignments'),
          headers: headers,
        );
      } catch (e) {
        assignmentsResponse = http.Response('[]', 200);
      }

      List<Map<String, dynamic>> assignments = [];
      if (assignmentsResponse.statusCode == 200) {
        assignments = _extractListFromResponse(assignmentsResponse);
      }

      setState(() {
        _currentAssignments = assignments;
        _isLoading = false;
      });
    } on StateError catch (_) {
      setState(() => _isLoading = false);
      _handleMissingToken();
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text('${_tr(context, 'server_connection_error')}: $e')),
        );
      }
    }
  }

  Future<void> _loadStudents() async {
    try {
      final response = await http.get(
        Uri.parse('$_apiBaseUrl/API/students-with-users'),
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        setState(() {
          _students = data.map((studentData) {
            final mapped = <String, dynamic>{
              'id': studentData['id']?.toString() ??
                  studentData['userId']?.toString() ?? '',
              'userId': studentData['userId']?.toString() ??
                  studentData['id']?.toString() ?? '',
              'firstName': studentData['firstName']?.toString() ?? '',
              'fatherName': studentData['fatherName']?.toString() ?? '',
              'grandfatherName':
                  studentData['grandfatherName']?.toString() ?? '',
              'familyName': studentData['familyName']?.toString() ?? '',
              'fullName':
                  studentData['fullName']?.toString() ?? 'طالب بدون اسم',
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
              'universityId': studentData['universityId']?.toString() ??
                  studentData['studentUniversityId']?.toString() ?? '',
              'studentUniversityId':
                  studentData['studentUniversityId']?.toString() ??
                      studentData['universityId']?.toString() ?? '',
              'studyYear':
                  studentData['studyYear'] ?? studentData['STUDY_YEAR'],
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

  Future<void> _loadStudentsFallback() async {
    try {
      final response =
          await http.get(Uri.parse('$_apiBaseUrl/API/students'));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        setState(() {
          _students = data.map((student) {
            final mapped = Map<String, dynamic>.from(student);
            mapped['studyYear'] =
                student['studyYear'] ?? student['STUDY_YEAR'];
            mapped['searchBlob'] = _buildStudentSearchBlob(mapped);
            return mapped;
          }).toList();
        });
      } else {
        setState(() => _students = []);
      }
    } catch (e) {
      setState(() => _students = []);
    }
  }

  String _buildStudentSearchBlob(Map<String, dynamic> student) {
    return [
      student['fullName'],
      student['firstName'],
      student['fatherName'],
      student['grandfatherName'],
      student['familyName'],
      student['universityId'],
      student['studentUniversityId'],
      student['id'],
      student['userId'],
      student['username'],
      student['idNumber'],
    ]
        .where((e) => e != null && e.toString().isNotEmpty)
        .map((e) => e.toString().toLowerCase())
        .join(' ');
  }

  List<Map<String, dynamic>> _extractListFromResponse(
      http.Response response) {
    try {
      final body = response.body;
      if (body.trim().isEmpty) return [];
      return _extractListFromJson(json.decode(body));
    } catch (_) {
      return [];
    }
  }

  List<Map<String, dynamic>> _extractListFromJson(dynamic decoded) {
    if (decoded is List) {
      return decoded
          .map<Map<String, dynamic>>(
              (item) => Map<String, dynamic>.from(item as Map))
          .toList();
    }
    if (decoded is Map<String, dynamic>) {
      final data = decoded['data'];
      if (data is List) {
        return data
            .map<Map<String, dynamic>>(
                (item) => Map<String, dynamic>.from(item as Map))
            .toList();
      }
    }
    return [];
  }

  Future<void> _assignPatientToStudents() async {
    if (_selectedPatientId == null || _selectedStudentIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                _tr(context, 'please_select_patient_and_students'))),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final headers = await _getAuthHeaders();
      final patientId = _selectedPatientId!;

      // الطلاب الموجودين حالياً
      final currentIds = _getAssignedStudentIds(patientId).toSet();
      final selectedIds = _selectedStudentIds.toSet();

      // بس الجدد اللي ما كانوا موجودين
      final toAdd = selectedIds.difference(currentIds);
      // بس اللي اتشالوا من الاختيار
      final toRemove = currentIds.difference(selectedIds);

      bool allSuccess = true;

      // احذف بس اللي اتشالوا — بدون ما نمس الباقين
      for (final studentId in toRemove) {
        try {
          await http.delete(
            Uri.parse(
                '$_apiBaseUrl/API/remove_assignment_by_student/$patientId/$studentId'),
            headers: headers,
          );
        } catch (_) {
          allSuccess = false;
        }
      }

      // أضف بس الجدد — الباقين يضلوا بتاريخهم الأصلي
      List<String> addedIds = [];
      for (final studentId in toAdd) {
        final response = await http.post(
          Uri.parse('$_apiBaseUrl/API/assign_patient_to_student'),
          headers: headers,
          body: json.encode({
            'patient_id': patientId,
            'student_id': studentId,
          }),
        );
        if (response.statusCode == 200 || response.statusCode == 201) {
          addedIds.add(studentId);
        } else {
          allSuccess = false;
        }
      }

      setState(() => _saving = false);

      if (allSuccess) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  '${_tr(context, 'assignment_success')} ${addedIds.length} ${_tr(context, 'students_count')}')),
        );
        await _loadData();
        _resetSelections();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(_tr(context, 'assignment_failed'))),
        );
      }
    } on StateError catch (_) {
      setState(() => _saving = false);
      _handleMissingToken();
    } catch (e) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('${_tr(context, 'assignment_failed')}: $e')),
      );
    }
  }

  Future<void> _removePatientAssignment(String patientId) async {
    setState(() => _saving = true);
    try {
      final headers = await _getAuthHeaders();
      final response = await http.delete(
        Uri.parse(
            '$_apiBaseUrl/API/remove_patient_assignment/$patientId'),
        headers: headers,
      );
      setState(() => _saving = false);

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text(_tr(context, 'remove_assignment_success'))),
        );
        await _loadData();
        _resetSelections();
      } else {
        final errorData = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(errorData['error'] ??
                  _tr(context, 'remove_assignment_failed'))),
        );
      }
    } on StateError catch (_) {
      setState(() => _saving = false);
      _handleMissingToken();
    } catch (e) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                '${_tr(context, 'remove_assignment_failed')}: $e')),
      );
    }
  }

  Future<void> _clearAllAssignments() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr(context, 'confirm_delete_all')),
        content: Text(_tr(context, 'confirm_delete_all_message')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_tr(context, 'cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(_tr(context, 'delete_all_assignments'),
                style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _clearing = true);
    try {
      final headers = await _getAuthHeaders();
      final response = await http.delete(
        Uri.parse('$_apiBaseUrl/API/clear_all_assignments'),
        headers: headers,
      );
      setState(() => _clearing = false);

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(_tr(context, 'clear_all_success'))),
        );
        await _loadData();
        _resetSelections();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(_tr(context, 'clear_all_failed'))),
        );
      }
    } on StateError catch (_) {
      setState(() => _clearing = false);
      _handleMissingToken();
    } catch (e) {
      setState(() => _clearing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('${_tr(context, 'clear_all_failed')}: $e')),
      );
    }
  }


  void _resetSelections() {
    setState(() {
      _selectedPatientId = null;
      _selectedStudentIds.clear();
      _studentPageIndex = 0;
      _patientPageIndex = 0;
      _filteredPatientSearchQuery = '';
      _filteredStudentSearchQuery = '';
    });
  }

  String _normalize(String text) => text.toLowerCase();

  String _getFullName(Map<String, dynamic> user) {
    String fieldValue(List<String> keys) {
      for (final key in keys) {
        final value = user[key]?.toString().trim();
        if (value != null && value.isNotEmpty) return value;
      }
      return '';
    }

    var fullName = fieldValue([
      'FULL_NAME', 'fullName', 'PATIENT_NAME',
      'patientName', 'name', 'NAME'
    ]);
    if (fullName.isNotEmpty) return fullName;

    final nameParts = [
      fieldValue(['FIRSTNAME', 'firstName', 'FIRST_NAME', 'first_name']),
      fieldValue(['FATHERNAME', 'fatherName', 'FATHER_NAME', 'father_name']),
      fieldValue([
        'GRANDFATHERNAME', 'grandfatherName',
        'GRANDFATHER_NAME', 'grandfather_name'
      ]),
      fieldValue(
          ['FAMILYNAME', 'familyName', 'FAMILY_NAME', 'family_name']),
    ].where((part) => part.isNotEmpty).toList();

    if (nameParts.isNotEmpty) return nameParts.join(' ');

    return fieldValue([
      'USERNAME', 'username', 'USER_NAME',
      'PATIENT_ID', 'patient_id', 'ID', 'id'
    ]);
  }

  static const List<String> _patientIdentifierKeys = [
    'PATIENT_UID', 'patient_uid', 'PATIENT_ID', 'patient_id',
    'PATIENTID', 'patientId', 'ID', 'id', 'UID', 'uid'
  ];

  static const List<String> _studentIdentifierKeys = [
    'id', 'ID', 'student_id', 'STUDENT_ID', 'studentId',
    'USER_ID', 'user_id', 'userId', 'STUDENT_UID', 'student_uid',
    'STUDENT_UNIVERSITY_ID', 'studentUniversityId',
    'USERNAME', 'username', 'UNIVERSITYID', 'universityId',
  ];

  String _getPatientId(Map<String, dynamic> patient) =>
      _extractIdentifier(patient, _patientIdentifierKeys);

  String _getStudentId(Map<String, dynamic> student) =>
      _extractIdentifier(student, _studentIdentifierKeys);

  String _extractIdentifier(
      Map<String, dynamic> source, List<String> keys) {
    for (final key in keys) {
      final value = source[key];
      if (value != null) {
        final trimmed = value.toString().trim();
        if (trimmed.isNotEmpty) return trimmed;
      }
    }
    return '';
  }

  Map<String, dynamic>? _findStudentById(String studentId) {
    for (final student in _students) {
      if (_getStudentId(student) == studentId) return student;
    }
    return null;
  }

  Map<String, dynamic>? _findPatientById(String patientId) {
    for (final patient in _patients) {
      if (_getPatientId(patient) == patientId) return patient;
    }
    return null;
  }

  // ✅ بدون take() - كل المرضى متاحين
  List<Map<String, dynamic>> get _filteredPatients {
    if (_filteredPatientSearchQuery.isEmpty) return _patients;
    final searchQuery = _normalize(_filteredPatientSearchQuery);
    return _patients.where((patient) {
      final fullName = _normalize(_getFullName(patient));
      final idNumber =
          _normalize(patient['IDNUMBER']?.toString() ?? '');
      final patientUid =
          _normalize(patient['PATIENT_UID']?.toString() ?? '');
      final patientId =
          _normalize(patient['PATIENT_ID']?.toString() ?? '');
      final patientUidLower =
          _normalize(patient['patient_uid']?.toString() ?? '');
      final patientIdLower =
          _normalize(patient['patient_id']?.toString() ?? '');
      return fullName.contains(searchQuery) ||
          idNumber.contains(searchQuery) ||
          patientUid.contains(searchQuery) ||
          patientId.contains(searchQuery) ||
          patientUidLower.contains(searchQuery) ||
          patientIdLower.contains(searchQuery);
    }).toList();
  }

  List<Map<String, dynamic>> get _paginatedPatients {
    final startIndex = _patientPageIndex * _patientsPerPage;
    final endIndex = startIndex + _patientsPerPage;
    final filtered = _filteredPatients;
    if (startIndex >= filtered.length) return [];
    return filtered.sublist(
        startIndex,
        endIndex > filtered.length ? filtered.length : endIndex);
  }

  int get _totalPatientPages {
    final total = _filteredPatients.length;
    if (total == 0) return 1;
    return (total / _patientsPerPage).ceil();
  }

  List<Map<String, dynamic>> get _filteredStudents {
    if (_filteredStudentSearchQuery.isEmpty) return _students;
    final searchQuery = _normalize(_filteredStudentSearchQuery);
    return _students.where((student) {
      final blob = student['searchBlob'] as String? ?? '';
      return blob.contains(searchQuery);
    }).toList();
  }

  List<Map<String, dynamic>> get _paginatedStudents {
    final startIndex = _studentPageIndex * _studentsPerPage;
    final endIndex = startIndex + _studentsPerPage;
    final filtered = _filteredStudents;
    if (startIndex >= filtered.length) return [];
    return filtered.sublist(
        startIndex,
        endIndex > filtered.length ? filtered.length : endIndex);
  }

  int get _totalStudentPages {
    final total = _filteredStudents.length;
    if (total == 0) return 1;
    return (total / _studentsPerPage).ceil();
  }

  String _getAssignmentPatientId(Map<String, dynamic> assignment) =>
      _extractIdentifier(assignment, [
        'PATIENT_UID', 'patient_uid', 'PATIENT_ID',
        'patient_id', 'PATIENTID', 'patientId',
      ]);

  String _getAssignmentStudentId(Map<String, dynamic> assignment) =>
      _extractIdentifier(assignment, _studentIdentifierKeys);

  List<Map<String, dynamic>> _getAssignedStudentsForPatient(
      String patientId) =>
      _currentAssignments
          .where((a) => _getAssignmentPatientId(a) == patientId)
          .toList();

  bool _isPatientAssigned(String patientId) => _currentAssignments
      .any((a) => _getAssignmentPatientId(a) == patientId);

  List<String> _getAssignedStudentNames(String patientId) {
    final assignments = _getAssignedStudentsForPatient(patientId);

    // ترتيب حسب ASSIGNED_DATE من الأقدم للأحدث (من اليسار لليمين)
    final sortedAssignments = List<Map<String, dynamic>>.from(assignments);
    sortedAssignments.sort((a, b) {
      final dateA = a['ASSIGNED_DATE']?.toString() ??
          a['assigned_date']?.toString() ?? '';
      final dateB = b['ASSIGNED_DATE']?.toString() ??
          b['assigned_date']?.toString() ?? '';
      if (dateA.isEmpty && dateB.isEmpty) return 0;
      if (dateA.isEmpty) return 1;
      if (dateB.isEmpty) return -1;
      return dateA.compareTo(dateB);
    });

    List<String> names = [];
    for (var assignment in sortedAssignments) {
      final studentId = _getAssignmentStudentId(assignment);
      final student = _students.firstWhere(
        (s) => _getStudentId(s) == studentId,
        orElse: () => <String, dynamic>{},
      );
      if (student.isNotEmpty) names.add(_getFullName(student));
    }
    return names;
  }

  List<String> _getAssignedPatientNamesForStudent(String studentId) {
    final names = <String>{};
    for (var assignment in _currentAssignments) {
      if (_getAssignmentStudentId(assignment) != studentId) continue;
      final patientId = _getAssignmentPatientId(assignment);
      if (patientId.isEmpty) continue;
      final patient = _findPatientById(patientId);
      final name =
          patient != null ? _getFullName(patient) : patientId;
      if (name.isNotEmpty) names.add(name);
    }
    return names.toList();
  }

  List<String> _getAssignedStudentIds(String patientId) {
    final ids = <String>{};
    for (var assignment in _getAssignedStudentsForPatient(patientId)) {
      final studentId = _getAssignmentStudentId(assignment);
      if (studentId.isEmpty) continue;
      final student = _findStudentById(studentId);
      ids.add(student != null ? _getStudentId(student) : studentId);
    }
    return ids.toList();
  }

  void _showAddStudentsDialog(String patientId) {
    final assignedStudentIds = _getAssignedStudentIds(patientId);
    setState(() {
      _selectedPatientId = patientId;
      _selectedStudentIds = List.from(assignedStudentIds);
      _studentPageIndex = 0;
    });
  }

  void _showDeleteOptionsDialog(String patientId) {
    final assignedStudents = _getAssignedStudentsForPatient(patientId);
    final assignedStudentNames = _getAssignedStudentNames(patientId);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_tr(context, 'delete_options')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (assignedStudents.isNotEmpty) ...[
              Text(_tr(context, 'currently_assigned_to_students')),
              const SizedBox(height: 8),
              ...assignedStudentNames.map((name) => Text('• $name',
                  style:
                      const TextStyle(fontWeight: FontWeight.bold))),
              const SizedBox(height: 16),
            ],
            Text(_tr(context, 'choose_action')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(_tr(context, 'cancel')),
          ),
          OutlinedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _removePatientAssignment(patientId);
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red,
              side: const BorderSide(color: Colors.red),
            ),
            child:
                Text(_tr(context, 'delete_this_assignment_only')),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _clearAllAssignments();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(_tr(context, 'delete_all_assignments')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final textDirection =
        languageProvider.currentLocale.languageCode == 'ar'
            ? TextDirection.rtl
            : TextDirection.ltr;
    const primaryColor = Color(0xFF2A7A94);
    const accentColor = Color(0xFF4AB8D8);

    return Directionality(
      textDirection: textDirection,
      child: Builder(
        builder: (context) {
          final isRtl =
              Directionality.of(context) == TextDirection.rtl;

          return Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(
              title:
                  Text(_tr(context, 'manage_patient_assignments')),
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              automaticallyImplyLeading: false,
              leading: IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () =>
                    setState(() => isSidebarOpen = !isSidebarOpen),
              ),
            ),
            body: Stack(
              fit: StackFit.expand,
              children: [
                _isLoading
                    ? Center(
                        child: Column(
                          mainAxisAlignment:
                              MainAxisAlignment.center,
                          children: [
                            const CircularProgressIndicator(),
                            const SizedBox(height: 16),
                            Text(_tr(
                                context, 'loading_patients')),
                          ],
                        ),
                      )
                    : SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.stretch,
                          children: [
                            _buildStatsCard(),
                            _buildPatientSearchSection(),
                            if (_selectedPatientId != null)
                              _buildStudentSelectionSection(),
                            _buildPatientsList(),
                          ],
                        ),
                      ),
                if (isSidebarOpen)
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: () =>
                          setState(() => isSidebarOpen = false),
                      child: Container(
                        color: Colors.black.withAlpha(77),
                        child: Align(
                          alignment: isRtl
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: () {},
                            child: SizedBox(
                              width: 260,
                              height: double.infinity,
                              child: SafeArea(
                                child: Material(
                                  elevation: 8,
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: AdminSidebar(
                                          primaryColor:
                                              primaryColor,
                                          accentColor: accentColor,
                                          userName:
                                              widget.userName,
                                          userImageUrl:
                                              widget.userImageUrl,
                                          onLogout:
                                              widget.onLogout,
                                          parentContext: context,
                                          translate: _tr,
                                          allUsers:
                                              widget.allUsers,
                                          userRole: 'admin',
                                        ),
                                      ),
                                      Positioned(
                                        top: 8,
                                        right: isRtl ? null : 0,
                                        left: isRtl ? 0 : null,
                                        child: IconButton(
                                          icon: const Icon(
                                              Icons.close),
                                          onPressed: () =>
                                              setState(() =>
                                                  isSidebarOpen =
                                                      false),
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
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatsCard() {
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildStatItem(_tr(context, 'patients'),
                _patients.length, Icons.people),
            _buildStatItem(_tr(context, 'students'),
                _students.length, Icons.school),
            _buildStatItem(_tr(context, 'assignments'),
                _currentAssignments.length, Icons.assignment),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String title, int count, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: const Color(0xFF2A7A94)),
        const SizedBox(height: 4),
        Text(count.toString(),
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold)),
        Text(title,
            style:
                const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  Widget _buildPatientSearchSection() {
    return Card(
      margin:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_tr(context, 'search_patient'),
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            TextField(
              decoration: InputDecoration(
                hintText: _tr(context, 'search_patient_hint'),
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              onChanged: (val) {
                _patientSearchTimer?.cancel();
                _patientSearchTimer =
                    Timer(const Duration(milliseconds: 300), () {
                  if (mounted) {
                    setState(() {
                      _filteredPatientSearchQuery = val;
                      // ✅ إعادة تعيين الصفحة عند البحث
                      _patientPageIndex = 0;
                    });
                  }
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentSelectionSection() {
    return Card(
      margin:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.blue[50],
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_tr(context, 'select_responsible_students'),
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            TextField(
              decoration: InputDecoration(
                hintText: _tr(context, 'search_student_hint'),
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              onChanged: (val) {
                _studentPageIndex = 0;
                _studentSearchTimer?.cancel();
                _studentSearchTimer =
                    Timer(const Duration(milliseconds: 300), () {
                  if (mounted) {
                    setState(
                        () => _filteredStudentSearchQuery = val);
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            _buildSelectedPatientInfo(),
            const SizedBox(height: 12),
            _buildStudentSelectionList(),
            if (_selectedStudentIds.isNotEmpty) ...[
              const SizedBox(height: 12),
              _buildStudentAssignedPatientsInfo(),
              const SizedBox(height: 12),
              _buildSelectedStudentChips(),
              const SizedBox(height: 12),
              _buildActionButtons(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStudentSelectionList() {
    return Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 250),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: _filteredStudents.isEmpty
                ? Center(
                    child: Text(
                        _tr(context, 'no_students_available')))
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: _paginatedStudents.length,
                    itemBuilder: (context, index) {
                      final student = _paginatedStudents[index];
                      final studentId = _getStudentId(student);
                      final name = _getFullName(student);
                      final universityId =
                          student['STUDENT_UNIVERSITY_ID']
                                  ?.toString() ??
                              student['UNIVERSITYID']
                                  ?.toString() ??
                              '';
                      final isSelected =
                          _selectedStudentIds.contains(studentId);
                      final isCurrentlyAssigned =
                          _selectedPatientId != null &&
                              _getAssignedStudentIds(
                                      _selectedPatientId!)
                                  .contains(studentId);

                      return CheckboxListTile(
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                name.isNotEmpty
                                    ? name
                                    : _tr(context, 'no_name'),
                                style: TextStyle(
                                  fontWeight: isCurrentlyAssigned
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ),
                            if (isCurrentlyAssigned) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding:
                                    const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.green[50],
                                  borderRadius:
                                      BorderRadius.circular(4),
                                  border: Border.all(
                                      color: Colors.green),
                                ),
                                child: Text(
                                  _tr(context,
                                      'currently_assigned'),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: universityId.isNotEmpty
                            ? Text(
                                '${_tr(context, 'university_id')} $universityId')
                            : null,
                        value: isSelected,
                        onChanged: (bool? value) {
                          setState(() {
                            if (value == true) {
                              _selectedStudentIds.add(studentId);
                            } else {
                              _selectedStudentIds
                                  .remove(studentId);
                            }
                          });
                        },
                      );
                    },
                  ),
          ),
        ),
        if (_totalStudentPages > 1)
          _buildPaginationControls(
            currentPage: _studentPageIndex,
            totalPages: _totalStudentPages,
            onPrev: () => setState(() => _studentPageIndex--),
            onNext: () => setState(() => _studentPageIndex++),
          ),
      ],
    );
  }

  // ✅ Widget مشترك للـ pagination
  Widget _buildPaginationControls({
    required int currentPage,
    required int totalPages,
    required VoidCallback? onPrev,
    required VoidCallback? onNext,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ElevatedButton.icon(
            onPressed: currentPage > 0 ? onPrev : null,
            icon: const Icon(Icons.arrow_back, size: 16),
            label: Text(_tr(context, 'prev')),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade400,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 8),
            ),
          ),
          const SizedBox(width: 16),
          Text(
            '${_tr(context, 'page')} ${currentPage + 1} ${_tr(context, 'of')} $totalPages',
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 16),
          ElevatedButton.icon(
            onPressed:
                currentPage < totalPages - 1 ? onNext : null,
            icon: const Icon(Icons.arrow_forward, size: 16),
            label: Text(_tr(context, 'next')),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade400,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedStudentChips() {
    if (_selectedPatientId == null || _selectedStudentIds.isEmpty) {
      return const SizedBox();
    }
    final assignedIds =
        _getAssignedStudentIds(_selectedPatientId!).toSet();

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: _selectedStudentIds.map((studentId) {
        final student = _findStudentById(studentId);
        final name =
            student != null ? _getFullName(student) : studentId;
        final isAssigned = assignedIds.contains(studentId);

        return Chip(
          label: Text(name),
          backgroundColor: isAssigned ? Colors.green[50] : null,
          avatar: isAssigned
              ? const Icon(Icons.check_circle,
                  size: 18, color: Colors.green)
              : null,
          deleteIcon: const Icon(Icons.close, size: 18),
          onDeleted: () => setState(
              () => _selectedStudentIds.remove(studentId)),
        );
      }).toList(),
    );
  }

  Widget _buildStudentAssignedPatientsInfo() {
    if (_selectedStudentIds.isEmpty) return const SizedBox();

    return Column(
      children: _selectedStudentIds.map((studentId) {
        final student = _findStudentById(studentId);
        final studentName =
            student != null ? _getFullName(student) : studentId;
        final patientNames =
            _getAssignedPatientNamesForStudent(studentId);

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ExpansionTile(
            title: Text(studentName,
                style:
                    const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              patientNames.isEmpty
                  ? _tr(context, 'no_patients_assigned')
                  : '${patientNames.length} ${_tr(context, 'assigned_patients')}',
            ),
            childrenPadding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 4),
            children: patientNames.isEmpty
                ? [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                          _tr(context, 'no_patients_assigned'),
                          style: const TextStyle(
                              color: Colors.grey)),
                    )
                  ]
                : patientNames
                    .map((name) => ListTile(
                          dense: true,
                          leading:
                              const Icon(Icons.person, size: 20),
                          title: Text(name.isNotEmpty
                              ? name
                              : _tr(context, 'no_name')),
                        ))
                    .toList(),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAssignedStudentsChips(
      BuildContext context, List<String> assignedStudentNames) {
    if (assignedStudentNames.isEmpty) return const SizedBox();
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: assignedStudentNames.map((name) {
        return Chip(
          label: Text(
              name.isNotEmpty ? name : _tr(context, 'no_name'),
              style: const TextStyle(fontSize: 10)),
          backgroundColor: Colors.grey.shade200,
          visualDensity: VisualDensity.compact,
        );
      }).toList(),
    );
  }

  Widget _buildSelectedPatientInfo() {
    final patient = _patients.firstWhere(
      (p) => _getPatientId(p) == _selectedPatientId,
      orElse: () => <String, dynamic>{},
    );
    if (patient.isEmpty) return const SizedBox();

    final name = _getFullName(patient);
    final idNumber = patient['IDNUMBER']?.toString() ?? '';
    final assignedStudents =
        _getAssignedStudentsForPatient(_selectedPatientId!);
    final assignedStudentNames =
        _getAssignedStudentNames(_selectedPatientId!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_tr(context, 'selected_patient')} ${name.isNotEmpty ? name : _tr(context, 'no_name')}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        if (idNumber.isNotEmpty)
          Text('${_tr(context, 'id_number')} $idNumber'),
        if (assignedStudents.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.orange[50],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.info,
                        color: Colors.orange[700], size: 16),
                    const SizedBox(width: 4),
                    Text(
                      '${_tr(context, 'currently_assigned_to')} ${assignedStudents.length} ${_tr(context, 'students_assigned')}',
                      style: TextStyle(
                          color: Colors.orange[700],
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                if (assignedStudentNames.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${_tr(context, 'assigned_students')} ${assignedStudentNames.join("، ")}',
                    style: const TextStyle(
                        fontSize: 12, color: Colors.orange),
                  ),
                  const SizedBox(height: 6),
                  _buildAssignedStudentsChips(
                      context, assignedStudentNames),
                ],
                const SizedBox(height: 4),
                Text(
                  _tr(context, 'add_new_students'),
                  style: const TextStyle(
                      fontSize: 10,
                      color: Colors.green,
                      fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildActionButtons() {
    final selectedCount = _selectedStudentIds.length;
    final assignedIds = _selectedPatientId != null
        ? _getAssignedStudentIds(_selectedPatientId!)
        : <String>[];
    final newCount = _selectedStudentIds
        .where((id) => !assignedIds.contains(id))
        .length;
    final removedCount = assignedIds
        .where((id) => !_selectedStudentIds.contains(id))
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        const SizedBox(height: 8),
        Text(
          '${_tr(context, 'selected_students')} $selectedCount ${_tr(context, 'students_count')}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        if (newCount > 0)
          Text(
              '➕ ${_tr(context, 'add_new')} $newCount ${_tr(context, 'new_students')}',
              style: const TextStyle(
                  fontSize: 12, color: Colors.green)),
        if (removedCount > 0)
          Text(
              '➖ ${_tr(context, 'remove_students')} $removedCount ${_tr(context, 'students_removed')}',
              style:
                  const TextStyle(fontSize: 12, color: Colors.red)),
        if (newCount == 0 && removedCount == 0)
          Text(_tr(context, 'no_changes'),
              style: const TextStyle(
                  fontSize: 12, color: Colors.blue)),
        const SizedBox(height: 12),
        Row(
          children: [
            ElevatedButton(
              onPressed:
                  _saving ? null : _assignPatientToStudents,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2A7A94),
                foregroundColor: Colors.white,
              ),
              child: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2))
                  : Text(_tr(context, 'save_changes')),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: _resetSelections,
              child: Text(_tr(context, 'cancel')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPatientsList() {
    final filtered = _filteredPatients;
    final paginated = _paginatedPatients;

    if (filtered.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.search_off,
                size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              _filteredPatientSearchQuery.isNotEmpty
                  ? _tr(context, 'no_search_results')
                  : 'لا يوجد مرضى متاحين',
              style: const TextStyle(
                  fontSize: 16, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            if (_filteredPatientSearchQuery.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'البحث عن: "$_filteredPatientSearchQuery"',
                style: const TextStyle(
                    fontSize: 14, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'جرب البحث باسم آخر أو رقم الهوية',
                style: const TextStyle(
                    fontSize: 12, color: Colors.blueGrey),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      );
    }

    final startNum = _patientPageIndex * _patientsPerPage + 1;
    final endNum =
        _patientPageIndex * _patientsPerPage + paginated.length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_tr(context, 'patients_list')} (${filtered.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                  Text(
                    '${_tr(context, 'showing_patients')} $startNum - $endNum',
                    style: const TextStyle(
                        fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: _clearing
                    ? null
                    : () => _showDeleteOptionsDialog('all'),
                icon: _clearing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2))
                    : const Icon(Icons.delete_forever),
                label: Text(_tr(context, 'delete_assignments')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
        // ✅ Pagination فوق القائمة
        if (_totalPatientPages > 1)
          _buildPaginationControls(
            currentPage: _patientPageIndex,
            totalPages: _totalPatientPages,
            onPrev: () => setState(() => _patientPageIndex--),
            onNext: () => setState(() => _patientPageIndex++),
          ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: paginated.length,
          itemBuilder: (context, index) {
            final patient = paginated[index];
            final patientId = _getPatientId(patient);
            final name = _getFullName(patient);
            final idNumber =
                patient['IDNUMBER']?.toString() ?? '';
            final isAssigned = _isPatientAssigned(patientId);
            final assignedStudents =
                _getAssignedStudentsForPatient(patientId);
            final assignedStudentNames =
                _getAssignedStudentNames(patientId);

            return Card(
              margin: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 4),
              child: ListTile(
                title: Text(name.isNotEmpty
                    ? name
                    : _tr(context, 'no_name')),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (idNumber.isNotEmpty)
                      Text(
                          '${_tr(context, 'id_number')} $idNumber'),
                    if (isAssigned) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${_tr(context, 'currently_assigned_to')} ${assignedStudents.length} ${_tr(context, 'students_assigned')}',
                        style: const TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold),
                      ),
                      if (assignedStudentNames.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${_tr(context, 'assigned_students')} ${assignedStudentNames.join("، ")}',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.grey),
                        ),
                        const SizedBox(height: 6),
                        _buildAssignedStudentsChips(
                            context, assignedStudentNames),
                      ],
                    ],
                  ],
                ),
                leading: Icon(
                  isAssigned
                      ? Icons.check_circle
                      : Icons.person_outline,
                  color: isAssigned
                      ? Colors.green
                      : Colors.grey,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isAssigned)
                      IconButton(
                        icon: const Icon(Icons.delete,
                            color: Colors.red),
                        onPressed: _saving
                            ? null
                            : () => _showDeleteOptionsDialog(
                                patientId),
                        tooltip:
                            _tr(context, 'delete_options'),
                      ),
                    IconButton(
                      icon: const Icon(Icons.add,
                          color: Colors.blue),
                      onPressed: () =>
                          _showAddStudentsDialog(patientId),
                      tooltip: _tr(context,
                          'select_responsible_students'),
                    ),
                  ],
                ),
                onTap: () => _showAddStudentsDialog(patientId),
              ),
            );
          },
        ),
        // ✅ Pagination تحت القائمة أيضاً
        if (_totalPatientPages > 1)
          _buildPaginationControls(
            currentPage: _patientPageIndex,
            totalPages: _totalPatientPages,
            onPrev: () => setState(() => _patientPageIndex--),
            onNext: () => setState(() => _patientPageIndex++),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}