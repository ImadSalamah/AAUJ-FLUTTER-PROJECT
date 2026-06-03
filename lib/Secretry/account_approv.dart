// ignore_for_file: use_build_context_synchronously, deprecated_member_use, empty_catches

import 'package:flutter/material.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:intl/intl.dart' hide TextDirection;
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../Secretry/secretary_sidebar.dart';
import '../../providers/secretary_provider.dart';
import '../../providers/language_provider.dart';
import 'package:dcs/config/api_config.dart';
import 'package:dcs/services/upload_image_to_server.dart';
import '../utils/friendly_error.dart';
import '../utils/name_utils.dart';
import '../utils/logout_manager.dart';
import 'package:dcs/services/image_processing_service.dart';

// ─────────────────────────────────────────────
// 🕐 Palestine Time Utilities (Asia/Hebron = UTC+2 / UTC+3 DST)
// ─────────────────────────────────────────────
class PalestineTime {
  static bool isDST(DateTime utc) {
    final dstStart = _lastFriday(utc.year, 3);
    final dstEnd = _lastFriday(utc.year, 10);
    return utc.isAfter(dstStart) && utc.isBefore(dstEnd);
  }

  static DateTime _lastFriday(int year, int month) {
    final lastDay = DateTime.utc(year, month + 1, 0);
    final daysBack = (lastDay.weekday - DateTime.friday + 7) % 7;
    return lastDay.subtract(Duration(days: daysBack));
  }

  static DateTime fromUtc(DateTime utc) {
    final offset =
        isDST(utc) ? const Duration(hours: 3) : const Duration(hours: 2);
    return utc.add(offset);
  }

  static DateTime today() {
    final nowPalestine = fromUtc(DateTime.now().toUtc());
    return DateTime(nowPalestine.year, nowPalestine.month, nowPalestine.day);
  }

  static DateTime? parseDate(dynamic raw) {
    if (raw == null) return null;
    final str = raw.toString().trim();
    if (str.isEmpty || str.toLowerCase() == 'null') return null;

    try {
      if (str.endsWith('Z') || str.contains('+') || str.contains('T')) {
        final utc = DateTime.parse(str).toUtc();
        final pal = fromUtc(utc);
        return DateTime(pal.year, pal.month, pal.day);
      }
      final parsed = DateTime.parse(str);
      return DateTime(parsed.year, parsed.month, parsed.day);
    } catch (_) {
      return null;
    }
  }

  static String format(DateTime? date, {String pattern = 'yyyy-MM-dd'}) {
    if (date == null) return '';
    return DateFormat(pattern).format(date);
  }

  static bool isToday(DateTime date) {
    final t = today();
    return date.year == t.year && date.month == t.month && date.day == t.day;
  }
}

// ─────────────────────────────────────────────
// Translations
// ─────────────────────────────────────────────
const Map<String, Map<String, String>> _kTranslations = {
  'approval_title': {'ar': 'الموافقة على الحسابات', 'en': 'Account Approval'},
  'no_pending_users': {
    'ar': 'لا يوجد حسابات معلقة',
    'en': 'No pending accounts'
  },
  'user_info': {'ar': 'معلومات المستخدم', 'en': 'User Information'},
  'full_name': {'ar': 'الاسم الكامل', 'en': 'Full Name'},
  'id_number': {'ar': 'رقم الهوية', 'en': 'ID Number'},
  'birth_date': {'ar': 'تاريخ الميلاد', 'en': 'Birth Date'},
  'gender': {'ar': 'الجنس', 'en': 'Gender'},
  'male': {'ar': 'ذكر', 'en': 'Male'},
  'female': {'ar': 'أنثى', 'en': 'Female'},
  'phone': {'ar': 'رقم الهاتف', 'en': 'Phone Number'},
  'address': {'ar': 'مكان السكن', 'en': 'Address'},
  'email': {'ar': 'البريد الإلكتروني', 'en': 'Email'},
  'approve': {'ar': 'موافقة', 'en': 'Approve'},
  'reject': {'ar': 'رفض', 'en': 'Reject'},
  'edit': {'ar': 'تعديل', 'en': 'Edit'},
  'approval_success': {'ar': 'تمت الموافقة بنجاح', 'en': 'Approval successful'},
  'rejection_success': {'ar': 'تم الرفض بنجاح', 'en': 'Rejection successful'},
  'edit_success': {'ar': 'تم التعديل بنجاح', 'en': 'Edit successful'},
  'error': {'ar': 'حدث خطأ', 'en': 'Error occurred'},
  'profile_image': {'ar': 'الصورة الشخصية', 'en': 'Profile Image'},
  'id_image': {'ar': 'صورة الهوية', 'en': 'ID Image'},
  'iqrar_image': {'ar': 'صورة الإقرار', 'en': 'Iqrar Document'},
  'rejection_reason': {'ar': 'سبب الرفض', 'en': 'Rejection Reason'},
  'enter_rejection_reason': {
    'ar': 'الرجاء إدخال سبب الرفض',
    'en': 'Please enter rejection reason'
  },
  'cancel': {'ar': 'إلغاء', 'en': 'Cancel'},
  'submit_rejection': {'ar': 'إرسال الرفض', 'en': 'Submit Rejection'},
  'not_available': {'ar': 'غير متاح', 'en': 'N/A'},
  'home': {'ar': 'الرئيسية', 'en': 'Home'},
  'reject_all': {'ar': 'رفض كامل', 'en': 'Reject All'},
  'select_fields': {
    'ar': 'تحديد بيانات للتعديل',
    'en': 'Select Fields to Edit'
  },
  'close': {'ar': 'إغلاق', 'en': 'Close'},
  'zoom_image': {'ar': 'تكبير الصورة', 'en': 'Zoom Image'},
  'rotate': {'ar': 'تدوير', 'en': 'Rotate'},
  'reset': {'ar': 'إعادة تعيين', 'en': 'Reset'},
  'id_checking': {
    'ar': 'جاري التحقق من رقم الهوية...',
    'en': 'Checking ID number...'
  },
  'id_taken_patient': {
    'ar': '❌ رقم الهوية مسجل مسبقاً في النظام',
    'en': 'ID number already registered'
  },
  'id_taken_pending': {
    'ar': '❌ رقم الهوية موجود في قائمة الانتظار',
    'en': 'ID number pending approval'
  },
  'search_hint': {
    'ar': 'ابحث بالاسم أو رقم الهوية',
    'en': 'Search by name or ID number'
  },
  'search_declarations_hint': {
    'ar': 'ابحث عن إقرار باسم أو رقم هوية',
    'en': 'Search declarations by name or ID'
  },
  'id_available': {'ar': '✅ رقم الهوية متاح', 'en': 'ID number is available'},
  'id_check_failed': {
    'ar': '⚠️ فشل التحقق - حاول مرة أخرى',
    'en': 'ID check failed - please try again'
  },
  'id_unavailable': {
    'ar': 'رقم الهوية غير متاح',
    'en': 'ID number is unavailable'
  },
  'no_image': {'ar': 'لا توجد صورة', 'en': 'No Image'},
  'edit_user': {'ar': 'تعديل بيانات المستخدم', 'en': 'Edit User Data'},
  'save_changes': {'ar': 'حفظ التغييرات', 'en': 'Save Changes'},
  'select_fields_to_edit': {
    'ar': 'اختر الحقول التي تريد تعديلها',
    'en': 'Select fields to edit'
  },
  'select_date': {'ar': 'اختر التاريخ', 'en': 'Select Date'},
  'select': {'ar': 'اختر', 'en': 'Select'},
  'connection_error': {
    'ar': 'تعذر الاتصال، يرجى المحاولة لاحقاً',
    'en': 'Unable to connect, please try again'
  },
  'added_by': {'ar': 'أضيف بواسطة', 'en': 'Added by'},
  'secretary': {'ar': 'سكرتير', 'en': 'Secretary'},
  'patient_files': {'ar': 'ملفات المرضى', 'en': 'Patient Files'},
  'add_patient': {'ar': 'إضافة مريض', 'en': 'Add Patient'},
  'approve_accounts': {'ar': 'الموافقة على الحسابات', 'en': 'Approve Accounts'},
  'waiting_list': {'ar': 'قائمة الانتظار', 'en': 'Waiting List'},
  'booking_schedule': {'ar': 'جدول الحجوزات', 'en': 'Booking Schedule'},
  'appointment_date': {'ar': 'تاريخ الحجز', 'en': 'Appointment Date'},
  'no_pending_declarations': {
    'ar': 'لا توجد اقرارات معلقة',
    'en': 'No pending declarations'
  },
  'pending_accounts': {'ar': 'الحسابات المعلقة', 'en': 'Pending Accounts'},
  'declarations': {'ar': 'الاقرارات', 'en': 'Declarations'},
  'rejected_accounts': {'ar': 'الحسابات المرفوضة', 'en': 'Rejected Accounts'},
  'no_rejected_accounts': {
    'ar': 'لا يوجد حسابات مرفوضة',
    'en': 'No rejected accounts'
  },
  'delete': {'ar': 'حذف', 'en': 'Delete'},
  'delete_patient': {'ar': 'حذف المريض', 'en': 'Delete Patient'},
  'delete_confirmation': {
    'ar': 'هل تريد بالفعل حذف هذا المريض بشكل كامل؟ سيتم حذفه من قائمة الانتظار والحجوزات.',
    'en': 'Are you sure you want to delete this patient completely? They will be removed from the pending list and all appointments.'
  },
  'delete_success': {'ar': 'تم حذف المريض بنجاح', 'en': 'Patient deleted successfully'},
  'delete_failed': {'ar': 'فشل حذف المريض', 'en': 'Failed to delete patient'},
};

String _tr(String key, bool isEnglish) {
  final lang = isEnglish ? 'en' : 'ar';
  return _kTranslations[key]?[lang] ?? _kTranslations[key]?['en'] ?? key;
}

// ─────────────────────────────────────────────
// Helper: استخراج قيمة من مفاتيح متعددة
// ─────────────────────────────────────────────
String _pick(Map<String, dynamic> data, List<String> keys,
    [String fallback = '']) {
  for (final k in keys) {
    final v = data[k];
    if (v != null) {
      final s = v.toString().trim();
      if (s.isNotEmpty && s != 'null') return s;
    }
  }
  return fallback;
}

// ─────────────────────────────────────────────
// Helper: بناء اسم مريض رباعي
// ─────────────────────────────────────────────
String _buildFullName(Map<String, dynamic> data) {
  final parts = [
    _pick(data, ['FIRSTNAME', 'firstName', 'first_name']),
    _pick(data, ['FATHERNAME', 'fatherName', 'father_name']),
    _pick(data, ['GRANDFATHERNAME', 'grandfatherName']),
    _pick(data, ['FAMILYNAME', 'familyName', 'family_name']),
  ].where((p) => p.isNotEmpty).toList();
  if (parts.isNotEmpty) return parts.join(' ');
  return extractFullName(data);
}

// ─────────────────────────────────────────────
// Widget & Page
// ─────────────────────────────────────────────
class AccountApprovalPage extends StatefulWidget {
  final String? initialUserId;
  const AccountApprovalPage({super.key, this.initialUserId});

  @override
  AccountApprovalPageState createState() => AccountApprovalPageState();
}

class AccountApprovalPageState extends State<AccountApprovalPage> {
  List<Map<String, dynamic>> _pendingUsers = [];
  List<Map<String, dynamic>> _rejectedUsers = [];
  List<Map<String, dynamic>> _declarationsForApproval = [];

  // ✅ حُذف: _studentNameCache — الاسم يجي من ADDED_BY_NAME مباشرة

  bool _isLoading = true;
  bool _isRejectedLoading = false;
  bool _isDeclarationsLoading = false;
  bool _requireAppointmentDate = true;

  final ImagePicker _imagePicker = ImagePicker();
  final _rejectionReasonController = TextEditingController();
  final _searchController = TextEditingController();
  final _declarationSearchController = TextEditingController();

  static const Color primaryColor = Color(0xFF2A7A94);
  static const Color accentColor = Color(0xFF4AB8D8);
  static const Color editColor = Color(0xFFFFA000);

  bool get _isEnglish =>
      Provider.of<LanguageProvider>(context, listen: false).isEnglish;

  String _t(String key) => _tr(key, _isEnglish);

  Future<Map<String, String>> _authHeaders({bool json = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token') ?? '';
    return {
      if (json) 'Content-Type': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  List<dynamic> _parseList(dynamic decoded) {
    if (decoded is List) return decoded;
    if (decoded is Map) {
      final d = decoded['data'];
      if (d is List) return d;
    }
    return [];
  }

  // ─────────────────────────────────────────────
  // Init
  // ─────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _loadSecretaryData();
    _loadPendingUsers();
    _loadDeclarationsForApproval();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialUserId != null) {
        final user = _pendingUsers.firstWhere(
          (u) => u['USER_UID'] == widget.initialUserId,
          orElse: () => {},
        );
        if (user.isNotEmpty) _showUserDetailsDialog(user);
      }
    });
  }

  @override
  void dispose() {
    _rejectionReasonController.dispose();
    _searchController.dispose();
    _declarationSearchController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // Data Loading
  // ─────────────────────────────────────────────
  Future<void> _loadUsers({required bool isPending}) async {
    if (isPending) {
      setState(() => _isLoading = true);
    } else {
      setState(() => _isRejectedLoading = true);
    }

    try {
      final url = Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers');
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = _parseList(jsonDecode(response.body));
        final filtered = <Map<String, dynamic>>[];

        for (final item in data) {
          if (item is! Map<String, dynamic>) continue;
          final status = (item['STATUS'] ?? '').toString().toLowerCase();

          if (isPending && (status.isEmpty || status == 'pending')) {
            final normalized = Map<String, dynamic>.from(item);
            final rawStudentId =
                _pick(item, ['STUDENTID', 'STUDENT_ID', 'studentId']);
            if (rawStudentId.isNotEmpty) normalized['studentId'] = rawStudentId;
            filtered.add(normalized);
          } else if (!isPending && status == 'rejected') {
            filtered.add(item);
          }
        }

        if (mounted) {
          setState(() {
            if (isPending) {
              _pendingUsers = filtered;
              _isLoading = false;
            } else {
              _rejectedUsers = filtered;
              _isRejectedLoading = false;
            }
          });
          // ✅ حُذف: _prefetchStudentNames — الاسم يجي من الـ endpoint مباشرة
        }
      } else {
        throw Exception('Failed to load users');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (isPending)
            _isLoading = false;
          else
            _isRejectedLoading = false;
        });
        _showErrorSnack(e);
      }
    }
  }

  Future<void> _loadPendingUsers() => _loadUsers(isPending: true);

  Future<void> _loadDeclarationsForApproval() async {
    try {
      setState(() => _isDeclarationsLoading = true);

      // ✅ endpoint مخصص — بدون pagination، بيجيب pending فقط من السيرفر مباشرة
      final response = await http.get(Uri.parse(
        '${ApiConfig.baseUrl}/API/pending-declarations-list',
      ));

      if (response.statusCode != 200) {
        throw Exception('Failed to load declarations: ${response.statusCode}');
      }

      dynamic parsed;
      try {
        parsed = jsonDecode(response.body);
      } catch (e) {
        throw Exception('Invalid JSON response');
      }

      // ✅ السيرفر بيرجع { data: [...] } — مافي حاجة نفلتر هون
      final data = _parseList(parsed is Map ? (parsed['data'] ?? []) : parsed);

      if (mounted) {
        setState(() {
          _declarationsForApproval =
              data.whereType<Map<String, dynamic>>().toList();
          _isDeclarationsLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDeclarationsLoading = false);
        _showErrorSnack(e);
      }
    }
  }

  // ─────────────────────────────────────────────
  // ✅ تعديل: _getAddedByName — يقرأ ADDED_BY_NAME من الـ API مباشرة
  // ─────────────────────────────────────────────
  String _getAddedByName(Map<String, dynamic> user) {
    // أولاً: اسم الطالب الجاهز من الـ endpoint (JOIN مع USERS)
    final fromApi = _pick(user, ['ADDED_BY_NAME']);
    if (fromApi.isNotEmpty) return fromApi;

    // fallback: أي حقل اسم طالب موجود في الداتا
    for (final key in [
      'STUDENT_FULL_NAME',
      'studentFullName',
      'student_full_name',
      'studentName',
      'STUDENT_NAME',
    ]) {
      final v = user[key]?.toString().trim();
      if (v != null && v.isNotEmpty) return v;
    }

    return _t('not_available');
  }

  // ─────────────────────────────────────────────
  // Declaration Approval Eligibility
  // ─────────────────────────────────────────────
  // ✅ sync بالكامل — بتقرأ LAST_APPOINTMENT_DATE من البيانات مباشرة بدون أي API call
  Map<String, dynamic> _checkDeclarationApprovalEligibility(
      Map<String, dynamic> userData) {
    if (!_requireAppointmentDate) {
      return {
        'canApprove': true,
        'message': '✅ التحقق معطّل',
        'reason': 'check_disabled'
      };
    }

    final idNumber = _pick(userData, ['IDNUMBER', 'ID_NUMBER', 'idNumber']);
    if (idNumber.isEmpty) {
      return {
        'canApprove': false,
        'message': 'قيمة رقم الهوية مفقودة',
        'reason': 'missing_id'
      };
    }

    final rawDate =
        _pick(userData, ['LAST_APPOINTMENT_DATE', 'APPOINTMENT_DATE']);
    final appointmentDate = PalestineTime.parseDate(rawDate);

    if (appointmentDate == null) {
      return {
        'canApprove': false,
        'message': 'N/A - لا يوجد حجز للمريض',
        'reason': 'no_appointment'
      };
    }

    if (PalestineTime.isToday(appointmentDate)) {
      return {
        'canApprove': true,
        'message': '✅ حجز اليوم - يمكن الموافقة',
        'reason': 'today_appointment'
      };
    }

    return {
      'canApprove': false,
      'message':
          '❌ تاريخ الحجز: ${PalestineTime.format(appointmentDate)} (وليس اليوم)',
      'reason': 'wrong_date',
    };
  }


  Future<void> _loadSecretaryData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userDataJson = prefs.getString('userData');
      if (userDataJson == null) return;
      final data = json.decode(userDataJson);
      if (data is! Map) return;
      final fullName = extractFullName(Map<String, dynamic>.from(data));
      Provider.of<SecretaryProvider>(context, listen: false).setSecretaryData({
        'uid': data['USER_ID']?.toString() ?? '',
        'fullName': fullName,
        'image': data['IMAGE'] ?? '',
        'email': data['EMAIL'] ?? '',
        'phone': data['PHONE'] ?? '',
      });
    } catch (_) {}
  }

  // ─────────────────────────────────────────────
  // Approve User
  // ─────────────────────────────────────────────
  Future<void> _approveUser(Map<String, dynamic> userData) async {
    try {
      final userId = userData['USER_UID']?.toString() ?? '';
      if (userId.isEmpty) throw Exception('Missing USER_UID');

      final isAlreadyApproved = userData['SECRETARY_APPROVED'] == true ||
          userData['SECRETARY_APPROVED'] == 'true' ||
          userData['STATUS'] == 'APPROVED';
      if (isAlreadyApproved) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('⚠️ تمت الموافقة على هذا المستخدم مسبقاً')),
          );
          _loadPendingUsers();
        }
        return;
      }

      final serverPatientUid = await _createPatientInMainSystem(userData);
      if (serverPatientUid == null || serverPatientUid.isEmpty) {
        throw Exception('❌ فشل في إضافة المريض للنظام الرئيسي');
      }

      final firstName = _pick(userData, ['FIRSTNAME']);
      final fatherName = _pick(userData, ['FATHERNAME']);
      final grandfatherName = _pick(userData, ['GRANDFATHERNAME']);
      final familyName = _pick(userData, ['FAMILYNAME']);
      final patientName = [firstName, fatherName, grandfatherName, familyName]
          .where((p) => p.isNotEmpty)
          .join(' ');

      final patientIdNumber = _pick(userData, ['IDNUMBER', 'ID_NUMBER']);
      final phone = _pick(userData, ['PHONE', 'P_PHONE']);
      final birthDate = _pick(userData, ['BIRTHDATE']);
      final iqrar = _pick(userData, ['IQRAR']);

      final todayPalestine = PalestineTime.today();
      final todayDateString = PalestineTime.format(todayPalestine);

      await _addToWaitingListFromApproval(
        serverPatientUid,
        patientName,
        todayDateString,
        phone,
        birthDate,
        iqrar,
        patientIdNumber,
        firstName,
        familyName,
        userData,
      );

      final headers = await _authHeaders();
      final updateUrl =
          Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/$userId');
      final updateResp = await http.put(
        updateUrl,
        headers: headers,
        body: jsonEncode({...userData, 'SECRETARY_APPROVED': true}),
      );

      if (updateResp.statusCode != 200 && updateResp.statusCode != 204) {
        throw Exception('فشل تحديث حالة المستخدم: ${updateResp.statusCode}');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_t('approval_success'))),
        );
        await Future.delayed(const Duration(milliseconds: 500));
        _loadPendingUsers();
        _loadDeclarationsForApproval();
      }
    } catch (e) {
      if (mounted) _showErrorSnack(e);
    }
  }

  Future<String?> _createPatientInMainSystem(
      Map<String, dynamic> userData) async {
    try {
      final userId = userData['USER_UID']?.toString() ?? '';
      if (userId.isEmpty) throw Exception('Missing USER_UID');

      final firstName = _pick(userData, ['FIRSTNAME']);
      final fatherName = _pick(userData, ['FATHERNAME']);
      final grandfatherName = _pick(userData, ['GRANDFATHERNAME']);
      final familyName = _pick(userData, ['FAMILYNAME']);
      final patientName = [firstName, fatherName, grandfatherName, familyName]
          .where((p) => p.isNotEmpty)
          .join(' ');
      final studentId = _pick(userData,
          ['STUDENTID', 'studentId', 'STUDENT_ID', 'student_id', 'USER_ID']);

      final rawId = _pick(userData, ['IDNUMBER', 'ID_NUMBER']);
      if (rawId.isEmpty || int.tryParse(rawId) == null) {
        debugPrint('❌ idNumber غير صالح: "$rawId" — userData: $userData');
        throw Exception('رقم الهوية غير صالح أو مفقود: "$rawId"');
      }

      final patientData = <String, dynamic>{
        'firstName': firstName,
        'fatherName': fatherName,
        'grandfatherName': grandfatherName,
        'familyName': familyName,
        'idNumber': int.parse(rawId),
        'phone': _pick(userData, ['PHONE', 'P_PHONE']),
        'birthDate': _pick(userData, ['BIRTHDATE']),
        'address': _pick(userData, ['ADDRESS']),
        'gender': _pick(userData, ['GENDER']),
        'iqrar': _pick(userData, ['IQRAR']),
        'agreementImage': _pick(userData, ['IQRAR']),
        'idImage': _pick(userData, ['IDIMAGE']),
        'image': studentId,
        'patientUid': userId,
        'patientId': userId,
        'patientName': patientName,
        'status': 'ACTIVE',
        'createdAt':
            PalestineTime.fromUtc(DateTime.now().toUtc()).toIso8601String(),
      };

      debugPrint('📤 Sending to /patients: ${jsonEncode(patientData)}');

      final headers = await _authHeaders();
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/API/patients'),
        headers: headers,
        body: jsonEncode(patientData),
      );

      debugPrint('📥 Response ${response.statusCode}: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final rd = jsonDecode(response.body);
        return (rd is Map) ? rd['patientUid']?.toString() : null;
      } else if (response.statusCode == 409) {
        final rd = jsonDecode(response.body);
        return (rd is Map) ? (rd['idNumber']?.toString() ?? rawId) : rawId;
      }

      debugPrint(
          '❌ /patients failed: ${response.statusCode} — ${response.body}');
      return null;
    } catch (e) {
      debugPrint('❌ _createPatientInMainSystem exception: $e');
      return null;
    }
  }

  // ─────────────────────────────────────────────
  // Add to Waiting List
  // ─────────────────────────────────────────────
  Future<void> _addToWaitingListFromApproval(
    String patientUid,
    String patientName,
    String appointmentDate,
    String phone,
    String birthDate,
    String iqrar,
    String patientIdNumber,
    String firstName,
    String familyName,
    Map<String, dynamic>? userData,
  ) async {
    final missing = <String>[];
    if (patientUid.isEmpty) missing.add('PATIENT_UID');
    if (patientName.isEmpty) missing.add('PATIENT_NAME');
    if (appointmentDate.isEmpty) missing.add('APPOINTMENT_DATE');
    if (missing.isNotEmpty)
      throw Exception('Missing required fields: ${missing.join(", ")}');

    String studentId = '';
    String studentFullName = '';
    if (userData != null) {
      studentId =
          _pick(userData, ['image', 'IMAGE', 'STUDENT_ID', 'studentId']);
      if (studentId.length <= 3) studentId = '';
      // ✅ نستخدم ADDED_BY_NAME من الـ endpoint
      studentFullName = _pick(userData,
          ['ADDED_BY_NAME', 'STUDENT_FULL_NAME', 'studentFullName', 'student_full_name']);
    }

    final newEntry = <String, dynamic>{
      'PATIENT_UID': patientUid,
      'PATIENT_ID': patientUid,
      'PATIENT_ID_NUMBER': patientIdNumber,
      'PATIENT_NAME': patientName,
      'APPOINTMENT_DATE': appointmentDate,
      'STATUS': 'WAITING',
      'PHONE': phone,
      'FIRSTNAME': firstName,
      'FAMILYNAME': familyName,
      'FULL_NAME': patientName,
      'BIRTHDATE': birthDate,
      'IQRAR': iqrar,
      'NOTES': 'تمت الإضافة من قائمة الموافقات',
      'STUDENT_ID': studentId,
      'STUDENT_FULL_NAME': studentFullName,
    };

    if (studentId.isNotEmpty) {
      newEntry['ADDED_BY'] = studentId;
    } else {
      try {
        final prefs = await SharedPreferences.getInstance();
        final currentUserId = prefs.getString('USER_ID') ?? '';
        if (currentUserId.isNotEmpty) newEntry['ADDED_BY'] = currentUserId;
      } catch (_) {}
    }

    final headers = await _authHeaders();
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/API/waitingList'),
      headers: headers,
      body: jsonEncode(newEntry),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Failed to add to waiting list: ${response.statusCode}');
    }
  }

  // ─────────────────────────────────────────────
  // Approve Declaration
  // ─────────────────────────────────────────────
  Future<void> _approveDeclaration(Map<String, dynamic> userData) async {
    try {
      // ✅ الـ endpoint الجديد بيرجع PATIENT_UID — أضفناه أول
      final userId = _pick(userData, ['PATIENT_UID', 'USER_UID', 'patient_uid', 'id']);
      final idNumber = _pick(userData, ['IDNUMBER', 'ID_NUMBER', 'idNumber']);
      final iqrarUrl = _pick(userData, ['IQRAR', 'iqrar']);

      if (userId.isEmpty) throw Exception('Missing USER_UID');
      if (idNumber.isEmpty) throw Exception('Missing ID Number');
      if (iqrarUrl.isEmpty)
        throw Exception('لا توجد صورة إقرار للموافقة عليها');

      final headers = await _authHeaders();

      String? patientUid;
      for (final endpoint in [
        '${ApiConfig.baseUrl}/API/patients/by-appointment-id/$idNumber',
        '${ApiConfig.baseUrl}/API/check-patient/$idNumber',
      ]) {
        try {
          final res = await http.get(Uri.parse(endpoint), headers: headers);
          if (res.statusCode == 200) {
            final data = jsonDecode(res.body);
            if (data is Map && data.isNotEmpty) {
              patientUid = _pick(Map<String, dynamic>.from(data),
                  ['PATIENT_UID', 'patient_uid']);
              if (patientUid.isNotEmpty) break;
            }
          }
        } catch (_) {
          continue;
        }
      }
      patientUid ??= idNumber;

      final updateResp = await http.put(
        Uri.parse('${ApiConfig.baseUrl}/API/patients/$patientUid'),
        headers: headers,
        body: jsonEncode({
          'iqrar': iqrarUrl,
          'DECLARATION_APPROVAL_STATUS': 'approved',
        }),
      );

      if (updateResp.statusCode == 200) {
        if (mounted) {
          setState(() {
            // ✅ الـ endpoint الجديد بيرجع PATIENT_UID — نفلتر بكل الاحتمالات
            _declarationsForApproval.removeWhere((u) =>
                _pick(u, ['PATIENT_UID', 'USER_UID', 'patient_uid', 'id']) == userId);
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ تم الموافقة على الإقرار بنجاح'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        throw Exception('فشل تحديث صورة الإقرار: ${updateResp.statusCode}');
      }
    } catch (e) {
      if (mounted) _showErrorSnack(e);
    }
  }

  // ─────────────────────────────────────────────
  // Reject User
  // ─────────────────────────────────────────────
  void _startRejectUser(Map<String, dynamic> user) {
    _rejectionReasonController.clear();
    _showRejectDialog(user);
  }

  Future<void> _rejectUser(Map<String, dynamic> user, String reason) async {
    try {
      final userId = user['USER_UID']?.toString() ?? '';
      if (userId.isEmpty) throw Exception('Missing USER_UID');

      final rejectedData = <String, dynamic>{
        'REJECTIONREASON': reason,
        'USER_UID': userId,
      };

      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/API/rejectUser'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(rejectedData),
      );

      if (response.statusCode != 200)
        throw Exception('Failed to reject user: ${response.body}');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_t('rejection_success'))),
        );
        _loadPendingUsers();
      }
    } catch (e) {
      if (mounted) _showErrorSnack(e);
    }
  }

  // ─────────────────────────────────────────────
  // Delete Pending User
  // ─────────────────────────────────────────────
  Future<void> _deletePendingUser(Map<String, dynamic> user) async {
    final uid = (user['USER_UID'] ?? '').toString().trim();
    if (uid.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_t('error'))));
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('delete_patient')),
        content: Text(_t('delete_confirmation')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(_t('delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      // حذف الحجوزات أولاً (إجباري)
      final idNumber = _pick(user, ['IDNUMBER', 'ID_NUMBER']).trim();
      if (idNumber.isNotEmpty) {
        final deleteAppointmentUrl = Uri.parse(
            '${ApiConfig.baseUrl}/API/appointments/by-patient-id-number/${Uri.encodeComponent(idNumber)}');
        final appointmentResponse = await http.delete(deleteAppointmentUrl);
        if (appointmentResponse.statusCode != 200 &&
            appointmentResponse.statusCode != 201 &&
            appointmentResponse.statusCode != 204) {
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(
                    '${_t('delete_failed')} (${appointmentResponse.statusCode})')));
          return;
        }
      }

      // حذف المريض من pendingUsers
      final deleteUrl =
          Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/$uid');
      final response = await http.delete(deleteUrl);

      if (response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 204) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(_t('delete_success')),
              backgroundColor: Colors.green));
          _loadPendingUsers();
        }
      } else {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  '${_t('delete_failed')} (${response.statusCode})')));
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${_t('delete_failed')}: ${e.toString()}')));
    }
  }

  // ─────────────────────────────────────────────
  // Update User
  // ─────────────────────────────────────────────
  Future<bool> _updateUserData(
      Map<String, dynamic> user, Map<String, dynamic> updatedData) async {
    try {
      final userId = user['USER_UID']?.toString() ?? '';
      if (userId.isEmpty) throw Exception('Missing USER_UID');

      final response = await http.put(
        Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/$userId'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(updatedData),
      );

      if (response.statusCode != 200)
        throw Exception('Failed to update user: ${response.body}');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_t('edit_success'))),
        );
        _loadPendingUsers();
      }
      return true;
    } catch (e) {
      if (mounted) _showErrorSnack(e);
      return false;
    }
  }

  // ─────────────────────────────────────────────
  // ID Check
  // ─────────────────────────────────────────────
  Future<_IdCheckResult> _fetchIdCheckResult(String idNumber) async {
    try {
      final checkResp = await http.get(
          Uri.parse('${ApiConfig.baseUrl}/API/patients/check-id/$idNumber'));
      if (checkResp.statusCode == 200) {
        final data = json.decode(checkResp.body);
        if (data is Map && data['exists'] == true) {
          return _IdCheckResult(false, _t('id_taken_patient'));
        }
      }
      final pendingResp = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/check-id'),
        body: json.encode({'idNumber': idNumber}),
        headers: {'Content-Type': 'application/json'},
      );
      if (pendingResp.statusCode == 409)
        return _IdCheckResult(false, _t('id_taken_pending'));
      return _IdCheckResult(true, _t('id_available'));
    } catch (_) {
      return _IdCheckResult(false, _t('id_check_failed'));
    }
  }

  // ─────────────────────────────────────────────
  // Error / Snack helpers
  // ─────────────────────────────────────────────
  String _friendlyError(dynamic error) => friendlyErrorMessage(
        defaultMessage: _t('error'),
        connectionMessage: _t('connection_error'),
        error: error,
      );

  void _showErrorSnack(dynamic error) {
    if (!mounted) return;
    final raw = error?.toString() ?? '';
    final friendly = _friendlyError(error);
    final message =
        (raw.isNotEmpty && raw != friendly) ? '$friendly\n$raw' : friendly;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ─────────────────────────────────────────────
  // Date Formatting
  // ─────────────────────────────────────────────
  String _formatBirthDate(dynamic birthDate) {
    if (birthDate == null) return _t('not_available');
    DateTime? date;
    if (birthDate is String) {
      date = PalestineTime.parseDate(birthDate);
    } else if (birthDate is int) {
      date = DateTime.fromMillisecondsSinceEpoch(birthDate);
    }
    return date != null ? PalestineTime.format(date) : _t('not_available');
  }

  // ─────────────────────────────────────────────
  // Image Helpers
  // ─────────────────────────────────────────────
  String? _fixCloudinaryUrl(String url) {
    try {
      if (url.contains('res.cloudinary.com')) {
        final uri = Uri.parse(url);
        final path = uri.path;
        final host = uri.host.split('.').first;
        return 'https://res.cloudinary.com/$host$path';
      }
      return url;
    } catch (_) {
      return url;
    }
  }

  bool _isValidImageUrl(dynamic value) {
    if (value == null) return false;
    final s = value.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null' || s.length < 10) return false;
    return s.startsWith('http://') || s.startsWith('https://');
  }

  Widget _buildEnhancedImage(String imageUrl, {int? cacheWidth}) {
    final cleanUrl = _fixCloudinaryUrl(imageUrl) ?? imageUrl;
    return Image.network(
      cleanUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: cacheWidth,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return const Center(child: CircularProgressIndicator(strokeWidth: 2));
      },
      errorBuilder: (context, error, stackTrace) => _buildImagePlaceholder(),
    );
  }

  Widget _buildImagePlaceholder() => Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.image_not_supported, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 8),
          Text('⚠️ لا يمكن تحميل الصورة',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600], fontSize: 13)),
        ]),
      );

  Widget _buildNoImageIcon() => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.image_not_supported, size: 30, color: Colors.grey),
          const SizedBox(height: 4),
          Text(_t('no_image'),
              style: const TextStyle(fontSize: 10, color: Colors.grey)),
        ],
      );

  // ─────────────────────────────────────────────
  // Zoomable Image Dialog
  // ─────────────────────────────────────────────
  void _showImageZoomDialog(String imageUrl, String title) {
    showDialog(
      context: context,
      builder: (_) => _ZoomableImageViewer(imageUrl: imageUrl, title: title),
    );
  }

  // ─────────────────────────────────────────────
  // Filter helpers
  // ─────────────────────────────────────────────
  List<Map<String, dynamic>> _filterUsers(String query) =>
      _filterList(_pendingUsers, query);

  List<Map<String, dynamic>> _filterDeclarations(String query) =>
      _filterList(_declarationsForApproval, query);

  List<Map<String, dynamic>> _filterList(
      List<Map<String, dynamic>> list, String query) {
    if (query.isEmpty) return list;
    final q = query.toLowerCase().trim();
    return list.where((user) {
      final fullName = _buildFullName(user).toLowerCase();
      final idNumber =
          _pick(user, ['IDNUMBER', 'ID_NUMBER', 'idNumber']).toLowerCase();
      return fullName.contains(q) || idNumber.contains(q);
    }).toList();
  }

  // ─────────────────────────────────────────────
  // Gender text
  // ─────────────────────────────────────────────
  String _getGenderText(dynamic gender, bool isEnglish) {
    if (gender == null) return _t('not_available');
    final g = gender.toString().toLowerCase();
    if (g == 'male' || g == 'ذكر') return isEnglish ? 'Male' : 'ذكر';
    if (g == 'female' || g == 'أنثى') return isEnglish ? 'Female' : 'أنثى';
    return g;
  }

  // ─────────────────────────────────────────────
  // Field Label
  // ─────────────────────────────────────────────
  String _getFieldLabel(String field, bool isEnglish) {
    const labels = {
      'FIRSTNAME': {'en': 'First Name', 'ar': 'الاسم الأول'},
      'FATHERNAME': {'en': 'Father Name', 'ar': 'اسم الأب'},
      'GRANDFATHERNAME': {'en': 'Grandfather Name', 'ar': 'اسم الجد'},
      'FAMILYNAME': {'en': 'Family Name', 'ar': 'اسم العائلة'},
      'IDNUMBER': {'en': 'ID Number', 'ar': 'رقم الهوية'},
      'BIRTHDATE': {'en': 'Birth Date', 'ar': 'تاريخ الميلاد'},
      'GENDER': {'en': 'Gender', 'ar': 'الجنس'},
      'PHONE': {'en': 'Phone Number', 'ar': 'رقم الهاتف'},
      'ADDRESS': {'en': 'Address', 'ar': 'مكان السكن'},
    };
    return labels[field]?[isEnglish ? 'en' : 'ar'] ?? field;
  }

  // ─────────────────────────────────────────────
  // Logout
  // ─────────────────────────────────────────────
  Future<void> _logout() => logoutAndNavigateToLogin(context);

  // ─────────────────────────────────────────────
  // ══════════════ BUILD ══════════════
  // ─────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final secretaryProvider = Provider.of<SecretaryProvider>(context);
    final languageProvider = Provider.of<LanguageProvider>(context);

    return Directionality(
      textDirection:
          languageProvider.isEnglish ? TextDirection.ltr : TextDirection.rtl,
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: Colors.grey[100],
          appBar: AppBar(
            title: Text(_t('approval_title')),
            backgroundColor: primaryColor,
            foregroundColor: Colors.white,
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Text(_requireAppointmentDate ? '📅' : '🔓',
                        style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 8),
                    Transform.scale(
                      scale: 0.8,
                      child: Switch(
                        value: _requireAppointmentDate,
                        onChanged: (v) =>
                            setState(() => _requireAppointmentDate = v),
                        activeColor: Colors.green,
                        inactiveThumbColor: Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            bottom: TabBar(
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: accentColor,
              tabs: [
                Tab(text: _t('pending_accounts')),
                Tab(text: _t('declarations')),
              ],
            ),
          ),
          drawer: SecretarySidebar(
            primaryColor: primaryColor,
            accentColor: accentColor,
            userName: secretaryProvider.fullName,
            userImageUrl: secretaryProvider.imageUrl,
            onLogout: _logout,
            parentContext: context,
            collapsed: false,
            translate: (_, key) => _t(key),
            pendingAccountsCount: _pendingUsers.length,
            userRole: 'secretary',
          ),
          body: TabBarView(
            children: [
              _buildPendingContent(),
              _buildDeclarationsContent(),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // Tab: Pending Accounts
  // ─────────────────────────────────────────────
  Widget _buildPendingContent() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_pendingUsers.isEmpty) {
      return Center(
          child: Text(_t('no_pending_users'),
              style: TextStyle(fontSize: 18, color: Colors.grey[600])));
    }
    final filtered = _filterUsers(_searchController.text);
    return Column(children: [
      _buildSearchBar(_searchController, _t('search_hint')),
      if (filtered.isEmpty)
        Expanded(
            child: Center(
                child: Text(_t('no_pending_users'),
                    style: TextStyle(fontSize: 18, color: Colors.grey[600]))))
      else
        Expanded(
            child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.length,
          itemBuilder: (_, i) => _buildUserCard(filtered[i]),
        )),
    ]);
  }

  // ─────────────────────────────────────────────
  // Tab: Declarations
  // ─────────────────────────────────────────────
  Widget _buildDeclarationsContent() {
    if (_isDeclarationsLoading)
      return const Center(child: CircularProgressIndicator());
    if (_declarationsForApproval.isEmpty) {
      return Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.check_circle_outline, size: 64, color: Colors.grey[400]),
        const SizedBox(height: 16),
        Text(_t('no_pending_declarations'),
            style: TextStyle(fontSize: 18, color: Colors.grey[600])),
      ]));
    }
    final filtered = _filterDeclarations(_declarationSearchController.text);
    return Column(children: [
      _buildSearchBar(
          _declarationSearchController, _t('search_declarations_hint')),
      Expanded(
        child: LayoutBuilder(builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 600;
          if (isWide) {
            final colCount = constraints.maxWidth >= 1200 ? 3 : 2;
            // أعمدة بارتفاع يتكيف مع المحتوى بدون GridView ثابت الارتفاع
            final cols = List.generate(colCount, (_) => <Map<String, dynamic>>[]);
            for (int i = 0; i < filtered.length; i++) {
              cols[i % colCount].add(filtered[i]);
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(colCount, (ci) {
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: ci < colCount - 1 ? 8 : 0,
                        right: ci > 0 ? 8 : 0,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: cols[ci]
                            .map((u) => _buildDeclarationCard(u))
                            .toList(),
                      ),
                    ),
                  );
                }),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            itemBuilder: (_, i) => _buildDeclarationCard(filtered[i]),
          );
        }),
      ),
    ]);
  }

  // ─────────────────────────────────────────────
  // Tab: Rejected Accounts
  // ─────────────────────────────────────────────
  // ignore: unused_element
  Widget _buildRejectedContent() {
    if (_isRejectedLoading)
      return const Center(child: CircularProgressIndicator());
    if (_rejectedUsers.isEmpty) {
      return Center(
          child: Text(_t('no_rejected_accounts'),
              style: TextStyle(fontSize: 18, color: Colors.grey[600])));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _rejectedUsers.length,
      itemBuilder: (_, i) => _buildRejectedCard(_rejectedUsers[i]),
    );
  }

  // ─────────────────────────────────────────────
  // Shared Search Bar Widget
  // ─────────────────────────────────────────────
  Widget _buildSearchBar(TextEditingController ctrl, String hint) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(
        controller: ctrl,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(Icons.search, color: primaryColor),
          suffixIcon: ctrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    ctrl.clear();
                    setState(() {});
                  })
              : null,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: primaryColor)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: primaryColor.withOpacity(0.5))),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: primaryColor, width: 2)),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // User Card (Pending)
  // ─────────────────────────────────────────────
  Widget _buildUserCard(Map<String, dynamic> user) {
    final langProv = Provider.of<LanguageProvider>(context);
    final idNumber = _pick(user, ['IDNUMBER', 'ID_NUMBER']);
    final rejectionReason = _pick(user, ['REJECTIONREASON', 'rejectionReason']);

    final imagesCol = Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _buildZoomableImage(user['IDIMAGE'], _t('id_image')),
        const SizedBox(height: 16),
        _buildZoomableImage(user['IQRAR'], _t('iqrar_image')),
      ],
    );

    final infoCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildNameRow(user),
        const SizedBox(height: 12),
        _buildInfoRow(_t('id_number'), _pick(user, ['IDNUMBER'])),
        _buildInfoRow(_t('birth_date'), _formatBirthDate(user['BIRTHDATE'])),
        _buildInfoRow(
            _t('address'), _pick(user, ['ADDRESS'], _t('not_available'))),
        _buildInfoRow(_t('phone'), _pick(user, ['PHONE'], _t('not_available'))),
        _buildInfoRow(
            _t('gender'), _getGenderText(user['GENDER'], langProv.isEnglish)),
        // ✅ تعديل: _getAddedByName بدون studentId parameter
        _buildInfoRow(_t('added_by'), _getAddedByName(user)),
        const SizedBox(height: 8),
        // ✅ تعديل: _buildAppointmentRow تقرأ من البيانات مباشرة
        _buildAppointmentRow(user),
        if (rejectionReason.isNotEmpty) ...[
          const SizedBox(height: 8),
          _buildInfoRow(_t('rejection_reason'), rejectionReason),
        ],
      ],
    );

    return Card(
      elevation: 4,
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(builder: (_, constraints) {
          final isSmall = constraints.maxWidth < 600;
          if (isSmall) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: imagesCol),
                const SizedBox(height: 16),
                infoCol,
                const SizedBox(height: 16),
                _buildActionButtons(user, idNumber, isSmall: true),
              ],
            );
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            imagesCol,
            const SizedBox(width: 16),
            Expanded(child: infoCol),
            _buildActionButtons(user, idNumber, isSmall: false),
          ]);
        }),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // ✅ تعديل: _buildActionButtons — يقرأ تاريخ الحجز من البيانات مباشرة
  // بدون FutureBuilder / API call إضافي
  // ─────────────────────────────────────────────
  Widget _buildActionButtons(Map<String, dynamic> user, String idNumber,
      {required bool isSmall}) {
    // استخراج تاريخ آخر حجز من البيانات الجاهزة
    final rawDate = _pick(user, ['LAST_APPOINTMENT_DATE', 'APPOINTMENT_DATE']);
    final appointmentDate = PalestineTime.parseDate(rawDate);

    bool canApprove;
    String tooltip;

    if (!_requireAppointmentDate) {
      canApprove = true;
      tooltip = '✅ التحقق معطّل';
    } else if (idNumber.isEmpty) {
      canApprove = false;
      tooltip = 'لا يوجد رقم هوية';
    } else if (appointmentDate == null) {
      canApprove = false;
      tooltip = 'لا يوجد حجز للمريض';
    } else if (PalestineTime.isToday(appointmentDate)) {
      canApprove = true;
      tooltip = '✅ حجز اليوم';
    } else {
      canApprove = false;
      tooltip =
          'الموافقة متاحة فقط بتاريخ الحجز (${PalestineTime.format(appointmentDate)})';
    }

    final approveBtn = Tooltip(
      message: tooltip,
      child: ElevatedButton(
        onPressed: canApprove ? () => _approveUser(user) : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: canApprove ? Colors.green : Colors.grey,
          foregroundColor: Colors.white,
        ),
        child: Text(_t('approve')),
      ),
    );

    final editBtn = ElevatedButton(
      onPressed: () => _showEditUserDialog(user),
      style: ElevatedButton.styleFrom(
          backgroundColor: editColor, foregroundColor: Colors.white),
      child: Text(_t('edit')),
    );

    final rejectBtn = ElevatedButton(
      onPressed: () => _startRejectUser(user),
      style: ElevatedButton.styleFrom(
          backgroundColor: Colors.red, foregroundColor: Colors.white),
      child: Text(_t('reject')),
    );

    final deleteBtn = ElevatedButton.icon(
      onPressed: () => _deletePendingUser(user),
      icon: const Icon(Icons.delete),
      label: Text(_t('delete')),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.red.shade900,
        foregroundColor: Colors.white,
      ),
    );

    if (isSmall) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            Expanded(child: approveBtn),
            const SizedBox(width: 8),
            Expanded(child: editBtn),
            const SizedBox(width: 8),
            Expanded(child: rejectBtn),
          ]),
          const SizedBox(height: 8),
          deleteBtn,
        ],
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      approveBtn,
      const SizedBox(height: 8),
      editBtn,
      const SizedBox(height: 8),
      rejectBtn,
      const SizedBox(height: 8),
      deleteBtn,
    ]);
  }

  // ─────────────────────────────────────────────
  // ✅ تعديل: _buildAppointmentRow — يقرأ من user مباشرة بدون FutureBuilder
  // ─────────────────────────────────────────────
  Widget _buildAppointmentRow(Map<String, dynamic> user) {
    final rawDate = _pick(user, ['LAST_APPOINTMENT_DATE', 'APPOINTMENT_DATE']);
    final appointmentDate = PalestineTime.parseDate(rawDate);
    final value = appointmentDate != null
        ? PalestineTime.format(appointmentDate)
        : _t('not_available');
    return _buildInfoRow(_t('appointment_date'), value);
  }

  // ─────────────────────────────────────────────
  // Declaration Card
  // ─────────────────────────────────────────────
  Widget _buildDeclarationCard(Map<String, dynamic> user) {
    final userName = _buildFullName(user);
    final studentName = _getAddedByName(user);
    final iqrar = _pick(user, ['IQRAR', 'iqrar']);

    final hasStudentName =
        studentName.isNotEmpty && studentName != _t('not_available');
    final displayStudentName =
        hasStudentName ? studentName : _t('not_available');

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 2),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── اسم المريض + badge ──
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(
                child: Text(userName,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2A7A94)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.green[100],
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green),
                ),
                child: const Text('✅ اقرار',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.green)),
              ),
            ]),

            const SizedBox(height: 6),

            // ── اسم الطالب المسؤول ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Row(children: [
                Icon(Icons.school, size: 14, color: Colors.blue[700]),
                const SizedBox(width: 4),
                Text('الطالب: ',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue[800])),
                Expanded(
                  child: Text(
                    displayStudentName,
                    style: TextStyle(
                        fontSize: 11,
                        color: hasStudentName
                            ? Colors.blue[900]
                            : Colors.grey[500],
                        fontStyle: hasStudentName
                            ? FontStyle.normal
                            : FontStyle.italic),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ]),
            ),

            // ── صورة الإقرار فقط إذا موجودة ──
            if (iqrar.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الإقرار:',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue[900])),
                    const SizedBox(height: 4),
                    iqrar.startsWith('http')
                        ? GestureDetector(
                            onTap: () =>
                                _showImageZoomDialog(iqrar, 'صورة الاقرار'),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: SizedBox(
                                width: double.infinity,
                                height: 80,
                                child: Image.network(
                                  iqrar,
                                  fit: BoxFit.cover,
                                  cacheWidth: 300,
                                  loadingBuilder:
                                      (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return Container(
                                      color: Colors.blue[50],
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          value: loadingProgress
                                                      .expectedTotalBytes !=
                                                  null
                                              ? loadingProgress
                                                      .cumulativeBytesLoaded /
                                                  loadingProgress
                                                      .expectedTotalBytes!
                                              : null,
                                          color: Colors.blue[300],
                                        ),
                                      ),
                                    );
                                  },
                                  errorBuilder: (context, error, stackTrace) =>
                                      Container(
                                    color: Colors.red[50],
                                    child: Center(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.broken_image,
                                              size: 28,
                                              color: Colors.red[300]),
                                          const SizedBox(height: 4),
                                          Text('تعذّر تحميل الصورة',
                                              style: TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.red[400])),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                        : Text(iqrar,
                            style: const TextStyle(fontSize: 11),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 6),

            // ── زر التصريح بدون FutureBuilder وبدون API call ──
            Builder(builder: (_) {
              final result = _checkDeclarationApprovalEligibility(user);
              final canApprove = result['canApprove'] as bool;
              final message = result['message'] as String;
              final reason = result['reason'] as String;
              final hasImage = _isValidImageUrl(iqrar);

              Color btnColor = Colors.grey;
              String btnLabel = '';
              String tooltip = '';

              if (!hasImage) {
                btnLabel = '❌ بدون صورة';
                tooltip = 'لا يمكن الموافقة - لا توجد صورة إقرار';
              } else if (!canApprove) {
                btnColor = Colors.orange[600]!;
                tooltip = message;
                switch (reason) {
                  case 'no_appointment':
                    btnLabel = '❌ بدون حجز';
                    break;
                  case 'wrong_date':
                    btnLabel = '❌ تاريخ غير صحيح';
                    break;
                  case 'missing_id':
                    btnLabel = '⚠️ بيانات ناقصة';
                    break;
                  default:
                    btnLabel = '❌ بدون حجز';
                }
              } else {
                btnColor = Colors.green;
                btnLabel = '✅ تصريح';
                tooltip = message;
              }

              return SizedBox(
                width: double.infinity,
                child: Tooltip(
                  message: tooltip,
                  child: ElevatedButton.icon(
                    onPressed: hasImage && canApprove
                        ? () => _approveDeclaration(user)
                        : null,
                    icon: Icon(
                        hasImage && canApprove
                            ? Icons.check_circle
                            : Icons.block,
                        size: 16),
                    label: Text(btnLabel,
                        style: const TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: btnColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 6),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // Rejected Card
  // ─────────────────────────────────────────────
  // ignore: unused_element
  Widget _buildRejectedCard(Map<String, dynamic> user) {
    final langProv = Provider.of<LanguageProvider>(context);
    return Card(
      elevation: 4,
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(_t('user_info'),
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: primaryColor)),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                  color: Colors.red[100],
                  borderRadius: BorderRadius.circular(8)),
              child: Row(children: [
                const Icon(Icons.error, color: Colors.red, size: 18),
                const SizedBox(width: 4),
                Text(langProv.isEnglish ? 'Rejected' : 'مرفوض',
                    style: const TextStyle(
                        color: Colors.red, fontWeight: FontWeight.bold)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _buildZoomableImage(user['IDIMAGE'], _t('id_image')),
            _buildZoomableImage(user['IQRAR'], _t('iqrar_image')),
          ]),
          const SizedBox(height: 16),
          _buildInfoRow(_t('full_name'), _buildFullName(user)),
          _buildInfoRow(
              _t('id_number'), _pick(user, ['IDNUMBER'], _t('not_available'))),
          _buildInfoRow(_t('birth_date'), _formatBirthDate(user['BIRTHDATE'])),
          _buildInfoRow(
              _t('gender'), _getGenderText(user['GENDER'], langProv.isEnglish)),
          _buildInfoRow(
              _t('phone'), _pick(user, ['PHONE'], _t('not_available'))),
          _buildInfoRow(
              _t('address'), _pick(user, ['ADDRESS'], _t('not_available'))),
          if (_pick(user, ['REJECTIONREASON']).isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildInfoRow(
                _t('rejection_reason'), _pick(user, ['REJECTIONREASON'])),
          ],
        ]),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // Shared Info Row
  // ─────────────────────────────────────────────
  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 120,
          child: Text(label,
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.grey[700])),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(value, style: TextStyle(color: Colors.grey[800]))),
      ]),
    );
  }

  // ─────────────────────────────────────────────
  // Name Row (4 parts)
  // ─────────────────────────────────────────────
  Widget _buildNameRow(Map<String, dynamic> user) {
    final isEnglish = Provider.of<LanguageProvider>(context).isEnglish;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_t('full_name'),
          style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
              fontSize: 14)),
      const SizedBox(height: 4),
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: Column(children: [
          _buildNameField(isEnglish ? 'First Name' : 'الاسم الأول',
              _pick(user, ['FIRSTNAME'])),
          _buildNameField(isEnglish ? 'Father Name' : 'اسم الأب',
              _pick(user, ['FATHERNAME'])),
          _buildNameField(isEnglish ? 'Grandfather Name' : 'اسم الجد',
              _pick(user, ['GRANDFATHERNAME'])),
          _buildNameField(isEnglish ? 'Family Name' : 'اسم العائلة',
              _pick(user, ['FAMILYNAME'])),
        ]),
      ),
    ]);
  }

  Widget _buildNameField(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        SizedBox(
            width: 100,
            child: Text('$label:',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[600],
                    fontSize: 12))),
        Expanded(
            child: Text(value.isNotEmpty ? value : _t('not_available'),
                style: const TextStyle(fontSize: 12))),
      ]),
    );
  }

  // ─────────────────────────────────────────────
  // Zoomable Image (thumbnail)
  // ─────────────────────────────────────────────
  Widget _buildZoomableImage(String? imageData, String label) {
    final imageUrl = imageData?.trim() ?? '';
    final hasImage = imageUrl.isNotEmpty;
    return Column(children: [
      Text(label,
          style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
              fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      GestureDetector(
        onTap: hasImage ? () => _showImageZoomDialog(imageUrl, label) : null,
        child: Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: Colors.grey[200],
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: hasImage ? primaryColor : Colors.grey[300]!,
              width: hasImage ? 2 : 1,
            ),
          ),
          child: Stack(children: [
            if (hasImage)
              Center(
                  child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                    width: 78,
                    height: 78,
                    child: _buildEnhancedImage(imageUrl, cacheWidth: 150)),
              ))
            else
              _buildNoImageIcon(),
            if (hasImage)
              Positioned(
                  bottom: 2,
                  right: 2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                        color: Colors.black54, shape: BoxShape.circle),
                    child: const Icon(Icons.zoom_in,
                        size: 12, color: Colors.white),
                  )),
          ]),
        ),
      ),
      if (!hasImage)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(_t('no_image'),
              style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey[500],
                  fontWeight: FontWeight.w500)),
        ),
    ]);
  }

  // ─────────────────────────────────────────────
  // Dialogs
  // ─────────────────────────────────────────────
  void _showUserDetailsDialog(Map<String, dynamic> user) {
    // ✅ تعديل: نقرأ تاريخ الحجز من البيانات مباشرة بدون FutureBuilder
    final rawDate = _pick(user, ['LAST_APPOINTMENT_DATE', 'APPOINTMENT_DATE']);
    final appointmentDate = PalestineTime.parseDate(rawDate);
    final appointmentValue = appointmentDate != null
        ? PalestineTime.format(appointmentDate)
        : _t('not_available');

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(_t('user_info')),
        content: SingleChildScrollView(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${_t("full_name")}: ${_buildFullName(user)}'),
            Text('${_t("id_number")}: ${_pick(user, [
                  "IDNUMBER"
                ], _t("not_available"))}'),
            Text('${_t("birth_date")}: ${_formatBirthDate(user["BIRTHDATE"])}'),
            Text(
                '${_t("gender")}: ${_getGenderText(user["GENDER"], _isEnglish)}'),
            Text('${_t("phone")}: ${_pick(user, [
                  "PHONE"
                ], _t("not_available"))}'),
            Text('${_t("address")}: ${_pick(user, [
                  "ADDRESS"
                ], _t("not_available"))}'),
            const SizedBox(height: 8),
            Text('${_t("appointment_date")}: $appointmentValue',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(_t('close'))),
        ],
      ),
    );
  }

  void _showRejectDialog(Map<String, dynamic> user) {
    final isEnglish = _isEnglish;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
          title: Text(isEnglish ? 'Reject Account' : 'رفض الحساب'),
          content: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _rejectionReasonController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: isEnglish ? 'Rejection Reason' : 'سبب الرفض',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(isEnglish ? 'Cancel' : 'إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () async {
                final reason = _rejectionReasonController.text.trim();
                if (reason.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(isEnglish
                          ? 'Please enter a reason'
                          : 'يرجى إدخال سبب')));
                  return;
                }
                if ((user['USER_UID'] ?? '').toString().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(isEnglish
                          ? 'User ID is missing'
                          : 'رقم المستخدم مفقود')));
                  return;
                }
                await _rejectUser(user, reason);
                if (mounted) Navigator.pop(context);
              },
              child: Text(isEnglish ? 'Reject' : 'رفض'),
            ),
          ]),
    );
  }

  void _showEditUserDialog(Map<String, dynamic> user) {
    final langProv = Provider.of<LanguageProvider>(context, listen: false);
    final isEn = langProv.isEnglish;

    const textFields = [
      'FIRSTNAME',
      'FATHERNAME',
      'GRANDFATHERNAME',
      'FAMILYNAME',
      'PHONE',
      'ADDRESS'
    ];
    final controllers = <String, TextEditingController>{
      for (final f in textFields)
        f: TextEditingController(text: user[f]?.toString() ?? '')
    };
    controllers['IDNUMBER'] =
        TextEditingController(text: user['IDNUMBER']?.toString() ?? '');

    DateTime? selectedDate = PalestineTime.parseDate(user['BIRTHDATE']);
    String birthDateText =
        selectedDate != null ? PalestineTime.format(selectedDate) : '';

    String? selectedGender;
    final gStr = (user['GENDER'] ?? '').toString().toLowerCase();
    if (gStr == 'male' || gStr == 'ذكر') selectedGender = 'Male';
    if (gStr == 'female' || gStr == 'أنثى') selectedGender = 'Female';

    final formKey = GlobalKey<FormState>();
    bool isSaving = false;
    bool checkingId = false;
    bool isIdValid = true;
    String? idMsg;
    final String originalId = controllers['IDNUMBER']!.text.trim();

    final profileRaw = user['IMAGE']?.toString().trim();
    final idRaw = user['IDIMAGE']?.toString().trim();
    final iqrarRaw = user['IQRAR']?.toString().trim();
    Uint8List? profileBytes, idBytes, iqrarBytes;
    String? profileUrl = (profileRaw?.isNotEmpty == true) ? profileRaw : null;
    String? idUrl = (idRaw?.isNotEmpty == true) ? idRaw : null;
    String? iqrarUrl = (iqrarRaw?.isNotEmpty == true) ? iqrarRaw : null;

    String req(String label) =>
        isEn ? 'Please enter $label' : 'يرجى إدخال $label';

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          Future<void> pickImg(void Function(Uint8List?) assign) async {
            final f = await _imagePicker.pickImage(source: ImageSource.gallery);
            if (f != null) {
              try {
                final bytes = await ImageProcessingService.processImage(
                  image: f,
                  quality: 'high',
                );
                assign(bytes);
              } catch (e) {
                debugPrint('❌ خطأ في معالجة الصورة: $e');
                assign(null);
              }
            }
          }

          Future<void> runIdCheck(String trimmed) async {
            if (checkingId) return;
            setDlgState(() {
              checkingId = true;
              idMsg = _t('id_checking');
              isIdValid = false;
            });
            final result = await _fetchIdCheckResult(trimmed);
            setDlgState(() {
              checkingId = false;
              idMsg = result.message;
              isIdValid = result.available;
            });
          }

          Widget imgPicker({
            required String label,
            Uint8List? bytes,
            String? url,
            required VoidCallback onPick,
            VoidCallback? onView,
          }) {
            final has = bytes != null || (url?.isNotEmpty == true);
            return Container(
              width: 180,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.grey[100],
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(label,
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: Colors.grey[700])),
                const SizedBox(height: 8),
                InkWell(
                  onTap: onPick,
                  child: Container(
                    height: 140,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: has ? primaryColor : Colors.grey.shade300,
                          width: 1.5),
                      color: Colors.white,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: has
                          ? (bytes != null
                              ? Image.memory(bytes, fit: BoxFit.cover)
                              : Image.network(
                                  url!,
                                  fit: BoxFit.cover,
                                  loadingBuilder: (context, child, progress) {
                                    if (progress == null) return child;
                                    return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                                  },
                                  errorBuilder: (context, error, _) =>
                                      _buildNoImageIcon(),
                                ))
                          : _buildNoImageIcon(),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                      child: TextButton.icon(
                    onPressed: onPick,
                    icon: const Icon(Icons.edit, size: 18),
                    label: Text(isEn ? 'Change' : 'تغيير'),
                  )),
                  if (has)
                    Expanded(
                        child: TextButton(
                      onPressed: onView,
                      child: Text(isEn ? 'View' : 'عرض'),
                    )),
                ]),
              ]),
            );
          }

          Widget txtField(String field,
              {int maxLines = 1,
              TextInputType? kbType,
              int? maxLen,
              List<TextInputFormatter>? formatters}) {
            final label = _getFieldLabel(field, isEn);
            return SizedBox(
              width: 260,
              child: TextFormField(
                controller: controllers[field],
                keyboardType: kbType,
                maxLength: maxLen,
                maxLines: maxLines,
                inputFormatters: formatters,
                decoration: InputDecoration(
                    labelText: label,
                    border: const OutlineInputBorder(),
                    isDense: true),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return req(label);
                  if (field == 'IDNUMBER' &&
                      !RegExp(r'^\d{9}$').hasMatch(val.trim()))
                    return isEn
                        ? 'ID must be 9 digits'
                        : 'رقم الهوية يجب 9 أرقام';
                  if (field == 'PHONE' &&
                      !RegExp(r'^\d{10}$').hasMatch(val.trim()))
                    return isEn
                        ? 'Phone must be 10 digits'
                        : 'رقم الهاتف يجب 10 أرقام';
                  return null;
                },
              ),
            );
          }

          return Dialog(
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.all(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900, maxHeight: 820),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: formKey,
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_t('edit_user'),
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87)),
                        const SizedBox(height: 14),
                        Flexible(
                          child: SingleChildScrollView(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // ─── Images ───
                                  Wrap(spacing: 12, runSpacing: 12, children: [
                                    imgPicker(
                                      label: _t('profile_image'),
                                      bytes: profileBytes,
                                      url: profileBytes == null
                                          ? profileUrl
                                          : null,
                                      onPick: () async {
                                        await pickImg((b) => setDlgState(() {
                                              profileBytes = b;
                                              profileUrl = null;
                                            }));
                                      },
                                      onView: () {
                                        if (profileBytes != null)
                                          showDialog(
                                              context: context,
                                              builder: (_) => Dialog(
                                                  child: Image.memory(
                                                      profileBytes!)));
                                        else if (profileUrl != null)
                                          _showImageZoomDialog(
                                              profileUrl!, _t('profile_image'));
                                      },
                                    ),
                                    imgPicker(
                                      label: _t('id_image'),
                                      bytes: idBytes,
                                      url: idBytes == null ? idUrl : null,
                                      onPick: () async {
                                        await pickImg((b) => setDlgState(() {
                                              idBytes = b;
                                              idUrl = null;
                                            }));
                                      },
                                      onView: () {
                                        if (idBytes != null)
                                          showDialog(
                                              context: context,
                                              builder: (_) => Dialog(
                                                  child:
                                                      Image.memory(idBytes!)));
                                        else if (idUrl != null)
                                          _showImageZoomDialog(
                                              idUrl!, _t('id_image'));
                                      },
                                    ),
                                    imgPicker(
                                      label: _t('iqrar_image'),
                                      bytes: iqrarBytes,
                                      url: iqrarBytes == null ? iqrarUrl : null,
                                      onPick: () async {
                                        await pickImg((b) => setDlgState(() {
                                              iqrarBytes = b;
                                              iqrarUrl = null;
                                            }));
                                      },
                                      onView: () {
                                        if (iqrarBytes != null)
                                          showDialog(
                                              context: context,
                                              builder: (_) => Dialog(
                                                  child: Image.memory(
                                                      iqrarBytes!)));
                                        else if (iqrarUrl != null)
                                          _showImageZoomDialog(
                                              iqrarUrl!, _t('iqrar_image'));
                                      },
                                    ),
                                  ]),
                                  const SizedBox(height: 16),
                                  const Divider(),
                                  const SizedBox(height: 12),
                                  // ─── Text Fields ───
                                  Wrap(spacing: 12, runSpacing: 12, children: [
                                    txtField('FIRSTNAME'),
                                    txtField('FATHERNAME'),
                                    txtField('GRANDFATHERNAME'),
                                    txtField('FAMILYNAME'),
                                    // ID Number مع validation خاص
                                    SizedBox(
                                      width: 260,
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            TextFormField(
                                              controller:
                                                  controllers['IDNUMBER'],
                                              keyboardType:
                                                  TextInputType.number,
                                              maxLength: 9,
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .digitsOnly
                                              ],
                                              decoration: InputDecoration(
                                                labelText: _t('id_number'),
                                                border:
                                                    const OutlineInputBorder(),
                                                isDense: true,
                                                suffixIcon: checkingId
                                                    ? Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(
                                                                right: 12),
                                                        child: SizedBox(
                                                            width: 20,
                                                            height: 20,
                                                            child: CircularProgressIndicator(
                                                                strokeWidth: 2,
                                                                valueColor:
                                                                    const AlwaysStoppedAnimation<
                                                                            Color>(
                                                                        primaryColor))))
                                                    : null,
                                              ),
                                              validator: (val) {
                                                if (val == null ||
                                                    val.trim().isEmpty)
                                                  return req(_t('id_number'));
                                                if (!RegExp(r'^\d{9}$')
                                                    .hasMatch(val.trim()))
                                                  return isEn
                                                      ? 'ID must be 9 digits'
                                                      : 'رقم الهوية يجب 9 أرقام';
                                                return null;
                                              },
                                              onChanged: (v) {
                                                final trimmed = v.trim();
                                                if (trimmed.length != 9) {
                                                  setDlgState(() {
                                                    idMsg = null;
                                                    isIdValid = false;
                                                    checkingId = false;
                                                  });
                                                  return;
                                                }
                                                if (trimmed == originalId) {
                                                  setDlgState(() {
                                                    idMsg = null;
                                                    isIdValid = true;
                                                  });
                                                  return;
                                                }
                                                runIdCheck(trimmed);
                                              },
                                            ),
                                            if (idMsg != null) ...[
                                              const SizedBox(height: 6),
                                              Text(idMsg!,
                                                  style: TextStyle(
                                                    color:
                                                        idMsg!.startsWith('✅')
                                                            ? Colors.green
                                                            : Colors.red,
                                                    fontSize: 12,
                                                  )),
                                            ],
                                          ]),
                                    ),
                                    // Birth Date
                                    FormField<DateTime>(
                                      validator: (_) => selectedDate == null
                                          ? (isEn
                                              ? 'Select birth date'
                                              : 'اختر تاريخ الميلاد')
                                          : null,
                                      builder: (field) => SizedBox(
                                        width: 260,
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                  _getFieldLabel(
                                                      'BIRTHDATE', isEn),
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600)),
                                              const SizedBox(height: 6),
                                              InkWell(
                                                onTap: () async {
                                                  final picked =
                                                      await showDatePicker(
                                                    context: context,
                                                    initialDate: selectedDate ??
                                                        DateTime.now(),
                                                    firstDate: DateTime(1900),
                                                    lastDate: DateTime.now(),
                                                  );
                                                  if (picked != null) {
                                                    setDlgState(() {
                                                      selectedDate = picked;
                                                      birthDateText =
                                                          PalestineTime.format(
                                                              picked);
                                                    });
                                                    field.didChange(picked);
                                                  }
                                                },
                                                child: InputDecorator(
                                                  decoration: InputDecoration(
                                                      border:
                                                          const OutlineInputBorder(),
                                                      isDense: true,
                                                      errorText:
                                                          field.errorText),
                                                  child: Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .spaceBetween,
                                                      children: [
                                                        Text(
                                                            birthDateText
                                                                    .isEmpty
                                                                ? _t(
                                                                    'select_date')
                                                                : birthDateText,
                                                            style: TextStyle(
                                                                color: birthDateText
                                                                        .isEmpty
                                                                    ? Colors
                                                                        .grey
                                                                        .shade500
                                                                    : Colors
                                                                        .black87)),
                                                        const Icon(
                                                            Icons
                                                                .calendar_today,
                                                            size: 18),
                                                      ]),
                                                ),
                                              ),
                                            ]),
                                      ),
                                    ),
                                    // Gender
                                    FormField<String>(
                                      validator: (_) => selectedGender == null
                                          ? (isEn
                                              ? 'Select gender'
                                              : 'اختر الجنس')
                                          : null,
                                      builder: (field) => SizedBox(
                                        width: 260,
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                  _getFieldLabel(
                                                      'GENDER', isEn),
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600)),
                                              Row(children: [
                                                Expanded(
                                                    child: RadioListTile<
                                                        String>(
                                                  dense: true,
                                                  title: Text(
                                                      isEn ? 'Male' : 'ذكر'),
                                                  value: 'Male',
                                                  groupValue: selectedGender,
                                                  onChanged: (v) {
                                                    setDlgState(() =>
                                                        selectedGender = v);
                                                    field.didChange(v);
                                                  },
                                                )),
                                                Expanded(
                                                    child: RadioListTile<
                                                        String>(
                                                  dense: true,
                                                  title: Text(isEn
                                                      ? 'Female'
                                                      : 'أنثى'),
                                                  value: 'Female',
                                                  groupValue: selectedGender,
                                                  onChanged: (v) {
                                                    setDlgState(() =>
                                                        selectedGender = v);
                                                    field.didChange(v);
                                                  },
                                                )),
                                              ]),
                                              if (field.errorText != null)
                                                Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            left: 12),
                                                    child: Text(
                                                        field.errorText!,
                                                        style: const TextStyle(
                                                            color: Colors.red,
                                                            fontSize: 12))),
                                            ]),
                                      ),
                                    ),
                                    txtField('PHONE',
                                        kbType: TextInputType.phone,
                                        maxLen: 10,
                                        formatters: [
                                          FilteringTextInputFormatter.digitsOnly
                                        ]),
                                    txtField('ADDRESS', maxLines: 3),
                                  ]),
                                ]),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed:
                                    isSaving ? null : () => Navigator.pop(ctx),
                                child: Text(_t('cancel')),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: editColor),
                                onPressed: isSaving
                                    ? null
                                    : () async {
                                        if (!(formKey.currentState
                                                ?.validate() ??
                                            false)) return;
                                        if (checkingId) {
                                          ScaffoldMessenger.of(ctx)
                                              .showSnackBar(SnackBar(
                                                  content: Text(
                                                      _t('id_checking'))));
                                          return;
                                        }
                                        if (!isIdValid) {
                                          ScaffoldMessenger.of(ctx)
                                              .showSnackBar(SnackBar(
                                                  content: Text(
                                                      _t('id_unavailable'))));
                                          return;
                                        }
                                        setDlgState(() => isSaving = true);
                                        try {
                                          final userId =
                                              user['USER_UID']?.toString() ??
                                                  '';
                                          Future<String?> uploadIfNeeded(
                                              Uint8List? bytes,
                                              String prefix) async {
                                            if (bytes == null) return null;
                                            final name =
                                                '$prefix-$userId-${DateTime.now().millisecondsSinceEpoch}.jpg';
                                            return uploadImageToServer(bytes,
                                                fileName: name);
                                          }

                                          final newProfile =
                                              await uploadIfNeeded(
                                                  profileBytes, 'profile');
                                          final newId = await uploadIfNeeded(
                                              idBytes, 'id');
                                          final newIqrar = await uploadIfNeeded(
                                              iqrarBytes, 'iqrar');

                                          final newIdNumber =
                                              controllers['IDNUMBER']!
                                                  .text
                                                  .trim();

                                          final updated = <String, dynamic>{
                                            'firstName':
                                                controllers['FIRSTNAME']!
                                                    .text
                                                    .trim(),
                                            'fatherName':
                                                controllers['FATHERNAME']!
                                                    .text
                                                    .trim(),
                                            'grandfatherName':
                                                controllers['GRANDFATHERNAME']!
                                                    .text
                                                    .trim(),
                                            'familyName':
                                                controllers['FAMILYNAME']!
                                                    .text
                                                    .trim(),
                                            'idNumber': newIdNumber,
                                            'phone': controllers['PHONE']!
                                                .text
                                                .trim(),
                                            'address': controllers['ADDRESS']!
                                                .text
                                                .trim(),
                                            'birthDate': selectedDate != null
                                                ? PalestineTime.format(
                                                    selectedDate)
                                                : null,
                                            'gender': selectedGender,
                                            if (newIdNumber != originalId)
                                              'newUserUid': newIdNumber,
                                          };
                                          if (newProfile != null)
                                            updated['image'] = newProfile;
                                          else if (profileUrl != null)
                                            updated['image'] = profileUrl;
                                          if (newId != null)
                                            updated['idImage'] = newId;
                                          else if (idUrl != null)
                                            updated['idImage'] = idUrl;
                                          if (newIqrar != null)
                                            updated['iqrar'] = newIqrar;
                                          else if (iqrarUrl != null)
                                            updated['iqrar'] = iqrarUrl;

                                          final success =
                                              await _updateUserData(
                                                  user, updated);
                                          if (success && mounted)
                                            Navigator.pop(ctx);
                                        } finally {
                                          if (mounted)
                                            setDlgState(
                                                () => isSaving = false);
                                        }
                                      },
                                child: isSaving
                                    ? const SizedBox(
                                        height: 22,
                                        width: 22,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                    Colors.white)))
                                    : Text(_t('save_changes')),
                              ),
                            ]),
                      ]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ═══════════════════════════════════════════════
// Supporting Classes
// ═══════════════════════════════════════════════
class _IdCheckResult {
  final bool available;
  final String message;
  const _IdCheckResult(this.available, this.message);
}

class DrawerItem {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const DrawerItem(
      {required this.icon, required this.label, required this.onTap});
}

class UserDetailsPage extends StatelessWidget {
  final Map<String, dynamic> user;
  final bool isEnglish;

  const UserDetailsPage(
      {super.key, required this.user, required this.isEnglish});

  String _translate(String key) => _tr(key, isEnglish);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${user['FIRSTNAME'] ?? ''} ${user['FAMILYNAME'] ?? ''}'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_translate("full_name")}: ${_buildFullName(user)}',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('${_translate("id_number")}: ${_pick(user, [
                "IDNUMBER"
              ], _translate("not_available"))}'),
          Text(
              '${_translate("birth_date")}: ${PalestineTime.format(PalestineTime.parseDate(user["BIRTHDATE"]))}'),
          Text(
              '${_translate("gender")}: ${user["GENDER"] ?? _translate("not_available")}'),
          Text('${_translate("phone")}: ${_pick(user, [
                "PHONE"
              ], _translate("not_available"))}'),
          Text('${_translate("address")}: ${_pick(user, [
                "ADDRESS"
              ], _translate("not_available"))}'),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Zoomable Image Viewer
// ─────────────────────────────────────────────
class _ZoomableImageViewer extends StatefulWidget {
  final String imageUrl;
  final String title;

  const _ZoomableImageViewer({required this.imageUrl, required this.title});

  @override
  State<_ZoomableImageViewer> createState() => _ZoomableImageViewerState();
}

class _ZoomableImageViewerState extends State<_ZoomableImageViewer> {
  double _rotationAngle = 0.0;
  final TransformationController _transformationController =
      TransformationController();

  void _rotateImage() {
    setState(() => _rotationAngle += 90.0);
    _transformationController.value = Matrix4.identity();
  }

  void _resetImage() {
    setState(() => _rotationAngle = 0.0);
    _transformationController.value = Matrix4.identity();
  }

  Widget _buildNetworkImage(String imageUrl) {
    return Image.network(
      imageUrl,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return const Center(
          child: CircularProgressIndicator(color: Colors.white),
        );
      },
      errorBuilder: (context, error, stackTrace) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 50, color: Colors.red),
            const SizedBox(height: 10),
            Text('حدث خطأ في تحميل الصورة',
                style: TextStyle(color: Colors.grey[300], fontSize: 14)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: Container(
          width: double.infinity,
          height: double.infinity,
          color: Colors.black45,
          child: Stack(children: [
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () {},
                child: Transform.rotate(
                  angle: _rotationAngle * (3.14159265358979 / 180),
                  child: Container(
                    width: MediaQuery.of(context).size.width * 0.8,
                    height: MediaQuery.of(context).size.height * 0.8,
                    padding: const EdgeInsets.all(20),
                    child: InteractiveViewer(
                      transformationController: _transformationController,
                      panEnabled: true,
                      minScale: 0.5,
                      maxScale: 3.0,
                      child: _buildNetworkImage(widget.imageUrl),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: isRtl ? null : 20,
              left: isRtl ? 20 : null,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _controlBtn(Icons.rotate_right, _rotateImage),
                const SizedBox(width: 8),
                _controlBtn(Icons.refresh, _resetImage),
                const SizedBox(width: 8),
                _controlBtn(Icons.close, () => Navigator.of(context).pop()),
              ]),
            ),
            Positioned(
              top: 40,
              left: isRtl ? null : 20,
              right: isRtl ? 20 : null,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20)),
                child: Text(widget.title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _controlBtn(IconData icon, VoidCallback onPressed) {
    return Container(
      decoration: BoxDecoration(
          color: Colors.black54, borderRadius: BorderRadius.circular(30)),
      child: IconButton(
          icon: Icon(icon, color: Colors.white, size: 28),
          onPressed: onPressed),
    );
  }
}