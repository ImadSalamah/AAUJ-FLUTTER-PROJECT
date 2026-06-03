// ignore_for_file: use_build_context_synchronously
import 'dart:async';
import 'dart:convert';

import 'package:dcs/config/api_config.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:dcs/services/upload_image_to_server.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:dcs/services/image_processing_service.dart';

import '../auth_service.dart';
import '../providers/language_provider.dart';
import 'quick_patient_booking.dart';
import 'edit_patient_student_page.dart';

class StudentPendingPatientsPage extends StatefulWidget {
  const StudentPendingPatientsPage({super.key});

  @override
  State<StudentPendingPatientsPage> createState() =>
      _StudentPendingPatientsPageState();
}

class _StudentPendingPatientsPageState
    extends State<StudentPendingPatientsPage> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _pendingPatients = [];
  final Map<String, DateTime> _appointmentDates = {};
  final ImagePicker _picker = ImagePicker();
  String? _activeDeclarationUploadUid;
  bool _isUploadInProgress = false;

  final Color primaryColor = const Color(0xFF2A7A94);

  final Map<String, Map<String, String>> _translations = {
    'title': {'ar': 'المرضى المعلّقين', 'en': 'Pending patients'},
    'missingDocuments': {'ar': 'الوثائق الناقصة', 'en': 'Missing documents'},
    'missingIdPhoto': {'ar': 'صورة الهوية', 'en': 'ID photo'},
    'missingDeclaration': {'ar': 'الإقرار', 'en': 'Declaration'},
    'noPatients': {
      'ar': 'لا يوجد مرضى قيد الموافقة خاصّين بك حالياً.',
      'en': 'No pending patients for you right now.'
    },
    'retry': {'ar': 'أعد المحاولة', 'en': 'Try again'},
    'errorLoading': {'ar': 'فشل تحميل البيانات', 'en': 'Failed to load data'},
    'studentIdMissing': {
      'ar': 'لم يتم تحديد هوية الطالب، يرجى تسجيل الدخول مرة أخرى.',
      'en': 'Student identifier missing, please log in again.'
    },
    'statusLabel': {'ar': 'الحالة', 'en': 'Status'},
    'bookNow': {'ar': 'انتقل للحجز', 'en': 'Book now'},
    'addedOn': {'ar': 'أضيف بتاريخ', 'en': 'Added on'},
    'appointmentDateLabel': {'ar': 'تاريخ الحجز', 'en': 'Appointment date'},
    'alreadyBooked': {'ar': 'تم الحجز بالفعل', 'en': 'Already booked'},
    'uploadDeclaration': {'ar': 'رفع الإقرار', 'en': 'Upload declaration'},
    'editDeclaration': {'ar': 'تعديل الإقرار', 'en': 'Edit declaration'},
    'uploadSuccess': {
      'ar': 'تم رفع الإقرار بنجاح',
      'en': 'Declaration uploaded successfully'
    },
    'uploadFailed': {
      'ar': 'فشل رفع الإقرار',
      'en': 'Failed to upload declaration'
    },
    'uploadTimeout': {
      'ar': 'انتهت مهلة الرفع، تحقق من ظهور الإقرار أو حاول مرة أخرى',
      'en': 'Upload timed out, check if declaration appeared or try again'
    },
    'uploadError': {
      'ar': 'حدث خطأ أثناء رفع الإقرار:',
      'en': 'Error occurred while uploading declaration:'
    },
    'imageTooLarge': {
      'ar': 'الصورة كبيرة جداً، اختر صورة أصغر من 20MB',
      'en': 'Image too large, please select an image smaller than 20MB'
    },
    'noImageSelected': {'ar': 'لم يتم اختيار صورة', 'en': 'No image selected'},
    'idLabel': {'ar': 'رقم الهوية', 'en': 'ID number'},
    'pending': {'ar': 'قيد المراجعة', 'en': 'Pending'},
    'approved': {'ar': 'معتمد', 'en': 'Approved'},
    'editData': {'ar': 'تعديل البيانات', 'en': 'Edit data'},
    'firstName': {'ar': 'الاسم الأول', 'en': 'First name'},
    'fatherName': {'ar': 'اسم الأب', 'en': 'Father name'},
    'grandfatherName': {'ar': 'اسم الجد', 'en': 'Grandfather name'},
    'familyName': {'ar': 'اسم العائلة', 'en': 'Family name'},
    'birthDate': {'ar': 'تاريخ الميلاد', 'en': 'Birth date'},
    'profileImage': {'ar': 'الصورة', 'en': 'Profile image'},
    'selectDate': {'ar': 'اختر التاريخ', 'en': 'Select date'},
    'editSuccess': {
      'ar': 'تم تحديث البيانات بنجاح',
      'en': 'Data updated successfully'
    },
    'editFailed': {'ar': 'فشل تحديث البيانات', 'en': 'Failed to update data'},
    'phone': {'ar': 'رقم الهاتف', 'en': 'Phone'},
    'address': {'ar': 'مكان السكن', 'en': 'Address'},
    'male': {'ar': 'ذكر', 'en': 'Male'},
    'female': {'ar': 'أنثى', 'en': 'Female'},
    'save': {'ar': 'حفظ', 'en': 'Save'},
    'cancel': {'ar': 'إلغاء', 'en': 'Cancel'},
    'selectImageSource': {
      'ar': 'اختر مصدر الصورة',
      'en': 'Select image source'
    },
    'camera': {'ar': 'الكاميرا', 'en': 'Camera'},
    'cameraSubtitle': {'ar': 'التقط صورة جديدة', 'en': 'Take a new photo'},
    'gallery': {'ar': 'معرض الصور', 'en': 'Photo gallery'},
    'gallerySubtitle': {'ar': 'اختر من صورك', 'en': 'Choose from your photos'},
    'idMustBe9Digits': {
      'ar': 'يجب أن يكون رقم الهوية 9 أرقام',
      'en': 'ID number must be 9 digits'
    },
    'phoneMustBe10Digits': {
      'ar': 'يجب أن يكون رقم الهاتف 10 أرقام',
      'en': 'Phone must be 10 digits'
    },
    'checkingId': {
      'ar': 'جاري التحقق من رقم الهوية...',
      'en': 'Checking ID number...'
    },
    'idUnavailable': {
      'ar': '❌ رقم الهوية غير متاح',
      'en': 'ID number is unavailable'
    },
    'idPending': {
      'ar': '❌ رقم الهوية موجود في قائمة الانتظار',
      'en': 'ID number pending approval'
    },
    'delete': {'ar': 'حذف', 'en': 'Delete'},
    'deletePatient': {'ar': 'حذف المريض', 'en': 'Delete Patient'},
    'deleteConfirmation': {
      'ar':
          'هل تريد بالفعل حذف هذا المريض بشكل كامل؟ سيتم حذفه من قائمة المرضى والحجوزات.',
      'en':
          'Are you sure you want to delete this patient completely? They will be removed from patients list and all appointments.'
    },
    'deleteSuccess': {
      'ar': 'تم حذف المريض بنجاح',
      'en': 'Patient deleted successfully'
    },
    'deleteFailed': {'ar': 'فشل حذف المريض', 'en': 'Failed to delete patient'},
    'rejectionReason': {'ar': 'سبب الرفض', 'en': 'Rejection Reason'},
  };

  @override
  void initState() {
    super.initState();
    _loadPendingPatients();
  }

  String _translate(String key) {
    final languageProvider =
        Provider.of<LanguageProvider>(context, listen: false);
    final locale = languageProvider.isEnglish ? 'en' : 'ar';
    return _translations[key]?[locale] ?? key;
  }

  // ── اختيار مصدر الصورة (كاميرا أو معرض) ─────────────────────────────────
  Future<XFile?> _showImageSourcePicker() async {
    // الويب → مباشرة للمعرض
    if (kIsWeb) {
      return await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
    }

    // موبايل → Bottom Sheet
    XFile? result;
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                _translate('selectImageSource'),
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: primaryColor.withOpacity(0.1),
                  child: Icon(Icons.camera_alt, color: primaryColor),
                ),
                title: Text(_translate('camera')),
                subtitle: Text(_translate('cameraSubtitle')),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: primaryColor.withOpacity(0.1),
                  child: Icon(Icons.photo_library, color: primaryColor),
                ),
                title: Text(_translate('gallery')),
                subtitle: Text(_translate('gallerySubtitle')),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    ).then((source) async {
      if (source == null) return;
      result = await _picker.pickImage(
        source: source as ImageSource,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
    });

    return result;
  }

  Future<Set<String>> _collectStudentIdentifiers() async {
    final Set<String> identifiers = {};
    final languageProvider =
        Provider.of<LanguageProvider>(context, listen: false);
    final providerId = languageProvider.currentUserId?.trim();
    if (providerId != null && providerId.isNotEmpty) {
      identifiers.add(providerId);
    }

    final userData = await AuthService.getUserData();
    if (userData != null) {
      const candidateKeys = [
        'STUDENT_UID',
        'studentUid',
        'student_uid',
        'STUDENT_ID',
        'studentId',
        'student_id',
        'STUDENTID',
        'USER_UID',
        'userUid',
        'USER_ID',
        'userId',
      ];
      for (final key in candidateKeys) {
        final value = userData[key];
        if (value == null) continue;
        final trimmed = value.toString().trim();
        if (trimmed.isNotEmpty) identifiers.add(trimmed);
      }
    }
    return identifiers;
  }

  Future<void> _loadPendingPatients() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final studentIdentifiers = await _collectStudentIdentifiers();
    if (studentIdentifiers.isEmpty) {
      setState(() {
        _pendingPatients = [];
        _errorMessage = _translate('studentIdMissing');
        _isLoading = false;
      });
      return;
    }

    final studentId = studentIdentifiers.first;

    try {
      final response = await http
          .get(Uri.parse(
              '${ApiConfig.baseUrl}/API/student-pending-patients/$studentId'))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        setState(() => _errorMessage = _translate('errorLoading'));
        return;
      }

      final data = json.decode(response.body);
      final List<dynamic> raw = data['data'] ?? [];
      final patients = raw
          .whereType<Map>()
          .map((p) => Map<String, dynamic>.from(p))
          .toList();

      final Map<String, DateTime> datesFromData = {};
      for (final patient in patients) {
        final uid = _resolvePatientUid(patient);
        if (uid.isEmpty) continue;
        final rawDate = patient['LAST_APPOINTMENT_DATE'];
        if (rawDate == null) continue;
        final date = DateTime.tryParse(rawDate.toString());
        if (date != null) datesFromData[uid] = date.toLocal();
      }

      setState(() {
        _pendingPatients = patients;
        _appointmentDates
          ..clear()
          ..addAll(datesFromData);
      });

      final withoutDate = patients
          .where((p) => !datesFromData.containsKey(_resolvePatientUid(p)))
          .toList();
      if (withoutDate.isNotEmpty) {
        await _loadAppointmentDatesFor(withoutDate);
      }
    } catch (e) {
      setState(() => _errorMessage = _translate('errorLoading'));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _updatePatientLocally(Map<String, dynamic> updatedPatient) {
    final uid = _resolvePatientUid(updatedPatient);
    if (uid.isEmpty) return;
    final index = _pendingPatients.indexWhere(
      (patient) => _resolvePatientUid(patient) == uid,
    );
    if (index == -1) return;

    final merged = Map<String, dynamic>.from(_pendingPatients[index])
      ..addAll(updatedPatient);
    final updatedList = List<Map<String, dynamic>>.from(_pendingPatients);
    updatedList[index] = merged;

    if (!mounted) return;
    setState(() {
      _pendingPatients = updatedList;
    });
  }

  Future<void> _refreshAppointmentDateFor(
      Map<String, dynamic> patient) async {
    final uid = _resolvePatientUid(patient);
    final idNumber = _getIdNumber(patient).trim();
    if (uid.isEmpty) return;

    if (idNumber.isEmpty) {
      if (!mounted) return;
      setState(() {
        _appointmentDates.remove(uid);
      });
      return;
    }

    final appointmentDate =
        await _fetchAppointmentDateByIdNumber(idNumber);
    if (!mounted) return;
    setState(() {
      if (appointmentDate == null) {
        _appointmentDates.remove(uid);
      } else {
        _appointmentDates[uid] = appointmentDate;
      }
    });
  }

  Future<void> _loadAppointmentDatesFor(
      List<Map<String, dynamic>> patients) async {
    final Map<String, DateTime> loadedDates = {};
    for (final patient in patients) {
      final idNumber = _getIdNumber(patient).trim();
      final uid = _resolvePatientUid(patient);
      if (idNumber.isEmpty || uid.isEmpty) continue;
      try {
        final appointmentDate =
            await _fetchAppointmentDateByIdNumber(idNumber);
        if (appointmentDate != null) loadedDates[uid] = appointmentDate;
      } catch (e) {
        debugPrint('❌ Error loading appointment for $uid: $e');
      }
    }
    if (!mounted) return;
    if (loadedDates.isNotEmpty)
      setState(() {
        _appointmentDates.addAll(loadedDates);
      });
  }

  Future<DateTime?> _fetchAppointmentDateByIdNumber(
      String idNumber) async {
    try {
      final url = Uri.parse(
          '${ApiConfig.baseUrl}/API/appointments/by-patient-id-number/${Uri.encodeComponent(idNumber)}');
      final response = await http.get(url);
      if (response.statusCode != 200) return null;
      final trimmed = response.body.trim();
      if (trimmed.isEmpty || trimmed == 'null') return null;
      final data = json.decode(response.body);
      if (data is Map<String, dynamic>) {
        final raw =
            data['APPOINTMENT_DATE'] ?? data['appointment_date'];
        if (raw == null) return null;
        return DateTime.tryParse(raw.toString())?.toLocal();
      }
    } catch (_) {}
    return null;
  }


  String _resolvePatientUid(Map<String, dynamic> patient) {
    final rawUid = patient['USER_UID'] ??
        patient['patient_uid'] ??
        patient['PATIENT_UID'] ??
        patient['id'] ??
        patient['uid'];
    return rawUid?.toString().trim() ?? '';
  }

  String _getIdNumber(Map<String, dynamic> patient) {
    return (patient['IDNUMBER'] ??
            patient['idNumber'] ??
            patient['ID_NUMBER'] ??
            '')
        .toString();
  }

  String _buildFullName(Map<String, dynamic> patient) {
    String pickValue(List<String> keys) {
      for (final key in keys) {
        final value = patient[key];
        if (value == null) continue;
        final text = value.toString().trim();
        if (text.isEmpty) continue;
        final normalized = text.toLowerCase();
        if (normalized == 'null' || normalized == 'undefined') continue;
        return text;
      }
      return '';
    }

    final parts = [
      pickValue(['FIRSTNAME', 'firstName', 'FIRST_NAME', 'first_name']),
      pickValue(['FATHERNAME', 'fatherName', 'FATHER_NAME', 'father_name']),
      pickValue([
        'GRANDFATHERNAME',
        'grandfatherName',
        'GRANDFATHER_NAME',
        'grandfather_name'
      ]),
      pickValue(['FAMILYNAME', 'familyName', 'FAMILY_NAME', 'family_name']),
    ].where((part) => part.isNotEmpty).toList();
    if (parts.isNotEmpty) return parts.join(' ');
    final fullName = pickValue(
        ['fullName', 'FULL_NAME', 'FULLNAME', 'PATIENT_NAME', 'name', 'NAME']);
    return fullName.isNotEmpty ? fullName : '—';
  }

  String _localizedStatus(Map<String, dynamic> patient) {
    final source = patient['_source'] ?? '';
    final statusValue =
        (patient['STATUS'] ?? patient['status'] ?? 'pending')
            .toString()
            .trim()
            .toLowerCase();
    if (source == 'patients') return _translate('approved');
    if (statusValue == 'pending' || statusValue == 'waiting')
      return _translate('pending');
    if (statusValue == 'approved') return _translate('approved');
    return statusValue;
  }

  bool _isSecretaryApproved(Map<String, dynamic> patient) {
    final source = patient['_source'] ?? '';
    if (source == 'patients') return true;
    final statusValue =
        (patient['STATUS'] ?? patient['status'] ?? '')
            .toString()
            .trim()
            .toUpperCase();
    return statusValue == 'APPROVED';
  }

  bool _isDeclarationMissing(Map<String, dynamic> patient) {
    final iqrar =
        (patient['IQRAR'] ?? patient['iqrar'] ?? '').toString().trim();
    return iqrar.isEmpty || iqrar.toLowerCase() == 'null';
  }

  bool _isDeclarationUploadedButNotApproved(
      Map<String, dynamic> patient) {
    final iqrar =
        (patient['IQRAR'] ?? patient['iqrar'] ?? '').toString().trim();
    final hasIqrar =
        iqrar.isNotEmpty && iqrar.toLowerCase() != 'null';
    if (!hasIqrar) return false;
    final declarationStatus = (patient['DECLARATION_APPROVAL_STATUS'] ??
            patient['declaration_approval_status'] ??
            patient['declarationApprovalStatus'] ??
            patient['DECLARATION_STATUS'] ??
            patient['declaration_status'] ??
            'pending')
        .toString()
        .toLowerCase()
        .trim();
    final isApproved = declarationStatus.contains('approved') ||
        declarationStatus == 'done' ||
        declarationStatus == 'accepted';
    return !isApproved;
  }

  bool _isIdImageMissing(Map<String, dynamic> patient) {
    final idImage =
        (patient['IDIMAGE'] ?? patient['idImage'] ?? '').toString().trim();
    return idImage.isEmpty || idImage.toLowerCase() == 'null';
  }

  List<String> _missingDocuments(Map<String, dynamic> patient) {
    final List<String> missing = [];
    if (_isIdImageMissing(patient)) missing.add(_translate('missingIdPhoto'));
    if (_isDeclarationMissing(patient)) {
      missing.add(_translate('missingDeclaration'));
    } else if (_isDeclarationUploadedButNotApproved(patient)) {
      missing.add(
          '${_translate('missingDeclaration')} - ${_translate('pending')}');
    }
    return missing;
  }

  String _formatCreatedAt(Map<String, dynamic> patient) {
    final raw = patient['CREATEDAT'] ??
        patient['createdAt'] ??
        patient['CREATED_AT'] ??
        patient['created_at'];
    if (raw == null) return '';
    final parsed = DateTime.tryParse(raw.toString());
    if (parsed != null) {
      final local = parsed.toLocal();
      return '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}';
    }
    return raw.toString().trim();
  }

  String _formatDate(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> _navigateToBooking(Map<String, dynamic> patient) async {
    final uid = _resolvePatientUid(patient);
    if (uid.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PrimaryExamBookingPage(
          patientUid: uid,
          patientName: _buildFullName(patient),
          patientIdNumber: _getIdNumber(patient),
        ),
      ),
    );
    if (mounted) await _loadAppointmentDatesFor(_pendingPatients);
  }

  Future<void> _deletePatient(Map<String, dynamic> patient) async {
    final uid = _resolvePatientUid(patient);
    final source = patient['_source'] ?? '';

    // ✅ المرضى الموافق عليهم (patients) لا يمكن حذفهم من قِبَل الطالب
    if (source == 'patients') return;

    if (uid.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_translate('studentIdMissing'))));
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_translate('deletePatient')),
        content: Text(_translate('deleteConfirmation')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(_translate('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(_translate('delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      // ✅ حذف الحجوزات إجباري — لو فشل نوقف العملية
      final idNumber = _getIdNumber(patient).trim();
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
                    '${_translate('deleteFailed')} (${appointmentResponse.statusCode})')));
          return;
        }
      }

      // ✅ حذف المريض من pendingUsers فقط
      final deleteUrl =
          Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/$uid');
      final response = await http.delete(deleteUrl);

      if (response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 204) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(_translate('deleteSuccess')),
              backgroundColor: Colors.green));
        await _loadPendingPatients();
      } else {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  '${_translate('deleteFailed')} (${response.statusCode})')));
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                '${_translate('deleteFailed')}: ${e.toString()}')));
    }
  }

  // ── رفع الإقرار ──────────────────────────────────────────────────────────
  Future<void> _startDeclarationUpload(
      Map<String, dynamic> patient) async {
    final uid = _resolvePatientUid(patient);
    final source = patient['_source'] ?? 'pending';

    if (uid.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_translate('studentIdMissing'))));
      return;
    }

    // ✅ اختر الصورة أولاً قبل ما نشغّل الـ loading
    final XFile? pickedImage = await _showImageSourcePicker();

    if (pickedImage == null) {
      // المستخدم ألغى الاختيار — بصمت
      return;
    }

    // ✅ الـ loading يشتغل بس بعد ما تأكدنا إن في صورة
    if (mounted) {
      setState(() {
        _activeDeclarationUploadUid = uid;
        _isUploadInProgress = true;
      });
    }

    try {
      // ✅ تحقق من حجم الصورة الخام قبل المعالجة
      final rawSize = await pickedImage.length();
      if (rawSize > 20 * 1024 * 1024) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(_translate('imageTooLarge')),
              backgroundColor: Colors.orange));
        return;
      }

      debugPrint(
          '📦 حجم الصورة قبل المعالجة: ${(rawSize / (1024 * 1024)).toStringAsFixed(2)} MB');

      final bytes = await ImageProcessingService.processImage(
        image: pickedImage,
        quality: 'high',
      );

      // ✅ الإصلاح الرئيسي: ضغط الصورة مثل ما تعمل السكرتيرة تماماً
      // هذا هو سبب نجاح السكرتيرة من أول مرة — حجم أصغر بكثير
      Uint8List finalBytes = bytes;
      if (!kIsWeb) {
        try {
          final compressed = await FlutterImageCompress.compressWithList(
            bytes,
            minWidth: 800,
            minHeight: 800,
            quality: 70,
          );
          if (compressed.isNotEmpty) {
            finalBytes = Uint8List.fromList(compressed);
            debugPrint(
                '✅ ضغط الصورة: ${(bytes.length / 1024).toStringAsFixed(0)}KB → ${(finalBytes.length / 1024).toStringAsFixed(0)}KB');
          }
        } catch (e) {
          debugPrint('⚠️ فشل الضغط الإضافي، استخدام الأصلية: $e');
        }
      }

      final fileName =
          'declaration-${DateTime.now().millisecondsSinceEpoch}.jpg';

      String? imageUrl;
      try {
        imageUrl = await uploadImageToServer(finalBytes, fileName: fileName);
      } on TimeoutException {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(_translate('uploadTimeout')),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 5)));
        return;
      }

      if (imageUrl == null) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(_translate('uploadFailed')),
              backgroundColor: Colors.red));
        return;
      }

      http.Response response;
      if (source == 'patients') {
        response = await http.put(
          Uri.parse('${ApiConfig.baseUrl}/API/patients/$uid'),
          body: json.encode({'iqrar': imageUrl}),
          headers: {'Content-Type': 'application/json'},
        );
      } else {
        response = await http.put(
          Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/$uid'),
          body: json.encode({'IQRAR': imageUrl}),
          headers: {'Content-Type': 'application/json'},
        );
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(_translate('uploadSuccess')),
              backgroundColor: Colors.green));
        _updatePatientLocally({
          ...patient,
          'iqrar': imageUrl,
          'IQRAR': imageUrl,
          'DECLARATION_APPROVAL_STATUS': 'pending',
          'declaration_approval_status': 'pending',
          'declarationApprovalStatus': 'pending',
        });
      } else {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  '${_translate('uploadFailed')} (${response.statusCode})'),
              backgroundColor: Colors.red));
      }
    } catch (e) {
      debugPrint('❌ Declaration upload error: $e');
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${_translate('uploadError')} ${e.toString()}'),
            backgroundColor: Colors.red));
    } finally {
      // ✅ finally دايماً بيشتغل مهما صار — الزر ما بيتجمد أبداً
      if (mounted) {
        setState(() {
          _activeDeclarationUploadUid = null;
          _isUploadInProgress = false;
        });
      }
    }
  }

  Widget _buildPatientCard(Map<String, dynamic> patient) {
    final name = _buildFullName(patient);
    final statusLabel = _localizedStatus(patient);
    final missingDocs = _missingDocuments(patient);
    final idNumber = _getIdNumber(patient);
    final createdAt = _formatCreatedAt(patient);
    final uid = _resolvePatientUid(patient);

    final secretaryApproved = _isSecretaryApproved(patient);
    final declarationMissing = _isDeclarationMissing(patient);
    final declarationUploadedButNotApproved =
        _isDeclarationUploadedButNotApproved(patient);
    final isDeclarationUploading =
        uid.isNotEmpty && _activeDeclarationUploadUid == uid;

    final isDeclarationApproved =
        !declarationMissing && !declarationUploadedButNotApproved;
    if (isDeclarationApproved) return const SizedBox.shrink();

    final appointmentDate =
        uid.isNotEmpty ? _appointmentDates[uid] : null;
    final hasAppointment = appointmentDate != null;

    return Card(
      elevation: 2,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      child: Padding(
        padding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: primaryColor,
                  child: Text(name.isNotEmpty ? name[0] : '?',
                      style: const TextStyle(color: Colors.white)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 5),
                      Text(
                          '${_translate('statusLabel')}: $statusLabel'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
                '${_translate('addedOn')}: ${createdAt.isEmpty ? '—' : createdAt}'),
            const SizedBox(height: 6),
            Text('${_translate('idLabel')}: $idNumber'),
            if (hasAppointment) ...[
              const SizedBox(height: 4),
              Text(
                  '${_translate('appointmentDateLabel')}: ${_formatDate(appointmentDate)}'),
            ],
            // عرض سبب الرفض إذا موجود
            if ((patient['REJECTIONREASON'] ?? '')
                .toString()
                .trim()
                .isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  border: Border.all(color: Colors.red[300]!),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _translate('rejectionReason'),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red[900],
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      (patient['REJECTIONREASON'] ?? '')
                          .toString()
                          .trim(),
                      style: TextStyle(
                          color: Colors.red[800], fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
            if (missingDocs.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(_translate('missingDocuments'),
                  style:
                      const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: missingDocs
                    .map((doc) => Chip(
                          label: Text(doc),
                          backgroundColor: Colors.orange.shade50,
                          labelStyle: TextStyle(
                              color: Colors.orange.shade900,
                              fontWeight: FontWeight.w600),
                        ))
                    .toList(),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!secretaryApproved)
                  ElevatedButton(
                    // ✅ تعطيل زر التعديل أثناء الرفع
                    onPressed: uid.isEmpty || _isUploadInProgress
                        ? null
                        : () async {
                            final updated =
                                await Navigator.push<Map<String, dynamic>?>(
                              context,
                              MaterialPageRoute(
                                  builder: (context) =>
                                      EditPatientStudentPage(
                                          patient: patient)),
                            );
                            if (updated == null) return;
                            final merged =
                                Map<String, dynamic>.from(patient)
                                  ..addAll(updated);
                            _updatePatientLocally(merged);
                            await _refreshAppointmentDateFor(merged);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(_translate('editData')),
                  ),
                if (declarationMissing)
                  ElevatedButton(
                    onPressed: isDeclarationUploading
                        ? null
                        : () => _startDeclarationUpload(patient),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: isDeclarationUploading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : Text(_translate('uploadDeclaration')),
                  )
                else if (declarationUploadedButNotApproved)
                  ElevatedButton(
                    onPressed: isDeclarationUploading
                        ? null
                        : () => _startDeclarationUpload(patient),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade600,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: isDeclarationUploading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : Text(_translate('editDeclaration')),
                  ),
                if (!declarationMissing &&
                    !declarationUploadedButNotApproved)
                  const SizedBox.shrink()
                else if (hasAppointment)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_translate('alreadyBooked')}: ${_formatDate(appointmentDate)}',
                      style: TextStyle(
                          color: Colors.green.shade900,
                          fontWeight: FontWeight.bold),
                    ),
                  )
                else
                  ElevatedButton(
                    onPressed: uid.isEmpty
                        ? null
                        : () => _navigateToBooking(patient),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(_translate('bookNow')),
                  ),
                if (!declarationMissing &&
                    !declarationUploadedButNotApproved)
                  const SizedBox.shrink()
                else if (!secretaryApproved)
                  ElevatedButton.icon(
                    // ✅ تعطيل زر الحذف أثناء الرفع
                    onPressed: uid.isEmpty || _isUploadInProgress
                        ? null
                        : () => _deletePatient(patient),
                    icon: const Icon(Icons.delete),
                    label: Text(_translate('delete')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade400,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: primaryColor,
          title: Text(_translate('title')),
        ),
        body: RefreshIndicator(
          onRefresh: _loadPendingPatients,
          color: primaryColor,
          child: _isLoading
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 24),
                  children: const [
                    SizedBox(height: 120),
                    Center(child: CircularProgressIndicator())
                  ],
                )
              : _errorMessage != null
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 24),
                      children: [
                        const SizedBox(height: 40),
                        Center(
                            child: Text(_errorMessage!,
                                style: const TextStyle(
                                    fontSize: 16, color: Colors.red),
                                textAlign: TextAlign.center)),
                        const SizedBox(height: 20),
                        Center(
                            child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor),
                          onPressed: _loadPendingPatients,
                          child: Text(_translate('retry')),
                        )),
                      ],
                    )
                  : _pendingPatients.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 24),
                          children: [
                            const SizedBox(height: 40),
                            Center(
                                child: Text(_translate('noPatients'),
                                    textAlign: TextAlign.center,
                                    style:
                                        const TextStyle(fontSize: 16))),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 24),
                          itemCount: _pendingPatients.length,
                          itemBuilder: (context, index) =>
                              _buildPatientCard(_pendingPatients[index]),
                        ),
        ),
      ),
    );
  }
}