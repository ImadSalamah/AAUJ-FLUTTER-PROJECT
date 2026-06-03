// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dcs/services/upload_image_to_server.dart';
import '../../providers/language_provider.dart';
import 'student_sidebar.dart';
import 'student_xray_upload_page.dart';
import 'package:flutter/services.dart';
import 'quick_patient_booking.dart';
import 'package:dcs/config/api_config.dart';
import '../utils/friendly_error.dart';
import '../utils/name_utils.dart';
import '../utils/patient_validators.dart';
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image/image.dart' as img;

class StudentAddPatientPage extends StatefulWidget {
  const StudentAddPatientPage({super.key});

  @override
  State<StudentAddPatientPage> createState() => _StudentAddPatientPageState();
}

class ImageUploadException implements Exception {
  final String message;
  ImageUploadException(this.message);
  @override
  String toString() => message;
}

class _StudentAddPatientPageState extends State<StudentAddPatientPage> {
  final _formKey = GlobalKey<FormState>();

  // ── Controllers ──────────────────────────────────────────────────────────
  final _firstNameController       = TextEditingController();
  final _fatherNameController      = TextEditingController();
  final _grandfatherNameController = TextEditingController();
  final _familyNameController      = TextEditingController();
  final _idNumberController        = TextEditingController();
  final _addressController         = TextEditingController();
  final _phoneController           = TextEditingController();

  // ── FocusNodes (ترتيب التنقل بالكيبورد) ─────────────────────────────────
  final _firstNameFocus       = FocusNode();
  final _fatherNameFocus      = FocusNode();
  final _grandfatherNameFocus = FocusNode();
  final _familyNameFocus      = FocusNode();
  final _idNumberFocus        = FocusNode();
  final _phoneFocus           = FocusNode();
  final _addressFocus         = FocusNode();

  DateTime? _birthDate;
  String?   _gender;
  dynamic   _idImage;

  // فصل loading الصورة عن loading الإرسال
  bool _isLoading      = false; // أثناء إرسال البيانات
  bool _isPickingImage = false; // أثناء اختيار/معالجة الصورة

  late final VoidCallback _idNumberListener;

  void _safeSetState(VoidCallback callback) {
    if (!mounted) return;
    setState(callback);
  }

  bool    _checkingId          = false;
  String? _idValidationMessage;
  bool    _isIdValid           = false;
  bool    _shouldCheckId       = true;
  String? _lastCheckedId;       // لمنع race condition
  Timer?  _debounceTimer;       // debounce على التحقق

  String? _studentName;
  String? _studentImageUrl;
  String? _studentId;

  final Color primaryColor = const Color(0xFF2A7A94);
  final Color accentColor  = const Color(0xFF4AB8D8);
  final ImagePicker _picker = ImagePicker();

  // ── حساب العمر الصحيح ────────────────────────────────────────────────────
  int _calculateAge(DateTime birth) {
    final now = DateTime.now();
    int age = now.year - birth.year;
    if (now.month < birth.month ||
        (now.month == birth.month && now.day < birth.day)) {
      age--;
    }
    return age;
  }

  @override
  void initState() {
    super.initState();
    _fetchStudentInfo();
    _setupIdNumberListener();
  }

  void _setupIdNumberListener() {
    _idNumberListener = () {
      final text = _idNumberController.text;
      if (!_shouldCheckId) return;

      if (text.length == 9) {
        // debounce: انتظر 500ms قبل التحقق
        _debounceTimer?.cancel();
        _debounceTimer = Timer(const Duration(milliseconds: 500), () {
          if (_idNumberController.text == text) {
            _checkIdNumber(text);
          }
        });
      } else {
        _debounceTimer?.cancel();
        _safeSetState(() {
          _idValidationMessage = null;
          _isIdValid           = false;
          _lastCheckedId       = null;
        });
      }
    };
    _idNumberController.addListener(_idNumberListener);
  }

  Future<void> _checkIdNumber(String idNumber) async {
    if (_checkingId) return;
    if (_lastCheckedId == idNumber) return;

    _safeSetState(() {
      _checkingId          = true;
      _lastCheckedId       = idNumber;
      _idValidationMessage = 'جاري التحقق من رقم الهوية...';
    });

    try {
      final checkPatientsUrl =
          Uri.parse('${ApiConfig.baseUrl}/API/patients/check-id/$idNumber');
      final checkPatientsResponse = await http.get(checkPatientsUrl);

      if (!mounted || _idNumberController.text != idNumber) return;

      if (checkPatientsResponse.statusCode == 200) {
        final result = json.decode(checkPatientsResponse.body);
        if (result['exists'] == true) {
          _safeSetState(() {
            _idValidationMessage = '❌ رقم الهوية مسجل مسبقاً في النظام';
            _isIdValid           = false;
          });
          return;
        }
      }

      final pendingCheckUrl =
          Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/check-id/$idNumber');
      final pendingCheckResponse = await http.get(pendingCheckUrl);

      if (!mounted || _idNumberController.text != idNumber) return;

      if (pendingCheckResponse.statusCode == 409) {
        _safeSetState(() {
          _idValidationMessage =
              '❌ رقم الهوية موجود في قائمة الانتظار - الرجاء انتظار الموافقة';
          _isIdValid = false;
        });
        return;
      }

      if (pendingCheckResponse.statusCode == 200) {
        _safeSetState(() {
          _idValidationMessage = '✅ رقم الهوية متاح';
          _isIdValid           = true;
        });
        return;
      }

      _safeSetState(() {
        _idValidationMessage = '⚠️ فشل التحقق - حاول مرة أخرى';
        _isIdValid           = false;
      });
    } catch (e) {
      if (!mounted) return;
      _safeSetState(() {
        _idValidationMessage = '⚠️ فشل التحقق - حاول مرة أخرى';
        _isIdValid           = false;
        _lastCheckedId       = null;
      });
    } finally {
      if (mounted) _safeSetState(() => _checkingId = false);
    }
  }

  Future<void> _fetchStudentInfo() async {
    try {
      final languageProvider =
          Provider.of<LanguageProvider>(context, listen: false);
      String? resolvedId   = languageProvider.currentUserId;
      String resolvedName  = languageProvider.userName ?? '';
      String resolvedImage = languageProvider.userImage ?? '';

      final prefs        = await SharedPreferences.getInstance();
      final userDataJson = prefs.getString('userData');

      Map<String, dynamic> userData = {};
      if (userDataJson != null) {
        userData   = json.decode(userDataJson);
        resolvedId ??= userData['USER_ID']?.toString();
      }

      final fullName  = userData.isNotEmpty
          ? extractFullName(Map<String, dynamic>.from(userData))
          : resolvedName;
      final imageData = userData['IMAGE']?.toString().trim() ?? resolvedImage;
      String imageUrl = '';
      if (imageData.isNotEmpty &&
          (imageData.startsWith('http://') ||
              imageData.startsWith('https://'))) {
        imageUrl = imageData;
      }

      _safeSetState(() {
        _studentId       = resolvedId;
        _studentName     = fullName.isNotEmpty ? fullName : 'الطالب';
        _studentImageUrl = imageUrl.isNotEmpty ? imageUrl : null;
      });
    } catch (e) {
      _safeSetState(() {
        _studentName     = 'الطالب';
        _studentImageUrl = null;
      });
    }
  }

  void _openStudentXrayUpload(BuildContext context) {
    final studentId = _studentId;
    if (studentId == null || studentId.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StudentXrayUploadPage(
          studentId:       studentId,
          studentName:     _studentName,
          studentImageUrl: _studentImageUrl,
        ),
      ),
    );
  }

  final Map<String, String> _arabicTexts = {
    'add_patient_title':       'إضافة مريض جديد',
    'first_name':              'الاسم الأول',
    'father_name':             'اسم الأب',
    'grandfather_name':        'اسم الجد',
    'family_name':             'اسم العائلة',
    'id_number':               'رقم الهوية',
    'birth_date':              'تاريخ الميلاد',
    'gender':                  'الجنس',
    'male':                    'ذكر',
    'female':                  'أنثى',
    'phone':                   'رقم الهاتف',
    'address':                 'مكان السكن',
    'add_patient_button':      'إضافة المريض',
    'add_id_photo':            'إضافة صورة الهوية (إجباري)',
    'personal_info':           'المعلومات الشخصية',
    'contact_info':            'معلومات التواصل',
    'select_date':             'اختر التاريخ',
    'validation_required':     'هذا الحقل مطلوب',
    'validation_arabic_only':  'يرجى إدخال الحروف العربية فقط',
    'validation_digits_only':  'يرجى إدخال الأرقام الإنجليزية فقط',
    'validation_id_length':    'رقم الهوية يجب أن يكون 9 أرقام',
    'validation_phone_length': 'رقم الهاتف يجب أن يكون 10 أرقام',
    'validation_gender':       'الرجاء اختيار الجنس',
    'validation_id_image':     'صورة الهوية مطلوبة',
    'add_success':             'تمت إضافة المريض بنجاح',
    'add_error':               'حدث خطأ أثناء إضافة المريض',
    'image_error':             'حدث خطأ في تحميل الصورة',
    'connection_error':        'تعذر الاتصال، يرجى المحاولة مرة أخرى',
    'validation_age_minimum':  'المريض يجب أن يكون عمره 5 سنوات على الأقل',
  };

  String _translate(String key) => _arabicTexts[key] ?? key;

  // ── اختيار مصدر الصورة ───────────────────────────────────────────────────
  Future<void> _showImageSourcePicker({required bool isId}) async {
    if (kIsWeb) {
      await _pickImage(isId: isId, source: ImageSource.gallery);
      return;
    }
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
                width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color:        Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text('اختر مصدر الصورة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: primaryColor.withOpacity(0.1),
                  child: Icon(Icons.camera_alt, color: primaryColor),
                ),
                title:    const Text('الكاميرا'),
                subtitle: const Text('التقط صورة جديدة'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(isId: isId, source: ImageSource.camera);
                },
              ),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: primaryColor.withOpacity(0.1),
                  child: Icon(Icons.photo_library, color: primaryColor),
                ),
                title:    const Text('معرض الصور'),
                subtitle: const Text('اختر من صورك'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(isId: isId, source: ImageSource.gallery);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  // ── معالجة الصورة (HEIC/JPEG/PNG على iOS وAndroid) ───────────────────────
  Future<Uint8List?> _processImage(Uint8List rawBytes) async {
    try {
      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) return null;

      img.Image resized = decoded;
      if (decoded.width > 1920 || decoded.height > 1920) {
        resized = img.copyResize(
          decoded,
          width:         decoded.width > decoded.height ? 1920 : null,
          height:        decoded.height >= decoded.width ? 1920 : null,
          interpolation: img.Interpolation.linear,
        );
      }

      final jpegBytes = img.encodeJpg(resized, quality: 82);
      return Uint8List.fromList(jpegBytes);
    } catch (e) {
      debugPrint('❌ خطأ في معالجة الصورة: $e');
      return null;
    }
  }

  // ── اختيار الصورة ────────────────────────────────────────────────────────
  Future<void> _pickImage(
      {required bool isId, ImageSource source = ImageSource.gallery}) async {
    try {
      _safeSetState(() => _isPickingImage = true);

      final XFile? picked = await _picker
          .pickImage(source: source)
          .timeout(const Duration(seconds: 30), onTimeout: () => null);

      if (picked == null) {
        _safeSetState(() => _isPickingImage = false);
        return;
      }

      Uint8List rawBytes = await picked.readAsBytes().timeout(
        const Duration(seconds: 30),
        onTimeout: () => Uint8List(0),
      );

      if (rawBytes.isEmpty) {
        _showSnack('الصورة فارغة أو لم تُحمّل بشكل صحيح');
        _safeSetState(() => _isPickingImage = false);
        return;
      }

      Uint8List? finalBytes;
      if (kIsWeb) {
        finalBytes = rawBytes;
      } else {
        finalBytes = await _processImage(rawBytes);
        if (finalBytes == null || finalBytes.isEmpty) {
          finalBytes = rawBytes;
        }
      }

      if (finalBytes.length > 50 * 1024 * 1024) {
        _showSnack('حجم الصورة كبير جداً (أكثر من 50MB)');
        _safeSetState(() => _isPickingImage = false);
        return;
      }

      _safeSetState(() {
        _idImage        = finalBytes;
        _isPickingImage = false;
      });
    } on TimeoutException {
      if (!mounted) return;
      _safeSetState(() => _isPickingImage = false);
      _showSnack('انتهت مهلة الوقت - حاول مرة أخرى');
    } catch (e) {
      if (!mounted) return;
      _safeSetState(() => _isPickingImage = false);
      _showSnack(friendlyErrorMessage(
        defaultMessage:    _translate('image_error'),
        connectionMessage: _translate('connection_error'),
        error: e,
      ));
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content:         Text(msg),
      backgroundColor: isError ? Colors.red[700] : null,
    ));
  }

  Future<void> _selectBirthDate() async {
    final DateTime? picked = await showDatePicker(
      context:     context,
      initialDate: DateTime.now(),
      firstDate:   DateTime(1900),
      lastDate:    DateTime.now(),
      builder: (context, child) => Theme(
        data: ThemeData.light().copyWith(
          colorScheme: ColorScheme.light(
            primary:   primaryColor,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && picked != _birthDate) {
      _safeSetState(() => _birthDate = picked);
    }
  }

  // ── رفع الصورة مع retry ───────────────────────────────────────────────────
  Future<String?> _uploadPatientImage({
    required dynamic image,
    required String  prefix,
    required bool    requiredImage,
  }) async {
    if (image == null) return null;
    if (image is Uint8List && image.isEmpty) {
      throw ImageUploadException('الصورة فارغة');
    }

    const maxAttempts = 3;
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        debugPrint('📤 محاولة رفع $attempt/$maxAttempts...');
        final fileName    = '$prefix-${DateTime.now().millisecondsSinceEpoch}.jpg';
        final uploadedUrl = await uploadImageToServer(image, fileName: fileName)
            .timeout(const Duration(seconds: 120), onTimeout: () => null);

        if (uploadedUrl != null) return uploadedUrl;

        if (attempt < maxAttempts) {
          await Future.delayed(Duration(seconds: attempt * 2));
          continue;
        }
        if (requiredImage) {
          throw ImageUploadException(
              'فشل رفع الصورة بعد $maxAttempts محاولات - تحقق من الاتصال');
        }
        return null;
      } on TimeoutException {
        if (attempt >= maxAttempts) {
          if (requiredImage) {
            throw ImageUploadException(
                'انتهت مهلة رفع الصورة - تحقق من سرعة الإنترنت');
          }
          return null;
        }
        await Future.delayed(Duration(seconds: attempt * 2));
      } catch (e) {
        if (attempt >= maxAttempts) {
          if (requiredImage) rethrow;
          return null;
        }
        await Future.delayed(Duration(seconds: attempt * 2));
      }
    }
    return null;
  }

  Future<void> _addPatient() async {
    if (_isLoading) return;

    if (_idNumberController.text.length == 9 && !_isIdValid) {
      _showSnack('يجب أن يكون رقم الهوية متاحاً قبل الإرسال');
      return;
    }

    _safeSetState(() => _isLoading = true);
    try {
      if (!_formKey.currentState!.validate()) {
        _safeSetState(() => _isLoading = false);
        return;
      }
      if (_gender == null) {
        _showSnack(_translate('validation_gender'));
        _safeSetState(() => _isLoading = false);
        return;
      }
      if (_idImage == null) {
        _showSnack(_translate('validation_id_image'));
        _safeSetState(() => _isLoading = false);
        return;
      }
      if (_birthDate == null) {
        _showSnack(_translate('validation_required'));
        _safeSetState(() => _isLoading = false);
        return;
      }

      // ✅ حساب العمر الصحيح
      if (_calculateAge(_birthDate!) < 5) {
        _showSnack(_translate('validation_age_minimum'));
        _safeSetState(() => _isLoading = false);
        return;
      }

      final idNumber = _idNumberController.text.trim();

      // ✅ استخدام _studentId المحفوظ مسبقاً
      String? studentId = _studentId;
      if (studentId == null || studentId.isEmpty) {
        try {
          final languageProvider =
              Provider.of<LanguageProvider>(context, listen: false);
          studentId = languageProvider.currentUserId;
          if (studentId == null || studentId.isEmpty) {
            final prefs = await SharedPreferences.getInstance();
            studentId   = prefs.getString('USER_ID');
            if (studentId == null) {
              final userDataStr = prefs.getString('userData');
              if (userDataStr != null) {
                final userData = json.decode(userDataStr);
                if (userData is Map && userData['USER_ID'] != null) {
                  studentId = userData['USER_ID'].toString();
                }
              }
            }
          }
        } catch (_) {}
      }

      // ✅ احفظ الاسم قبل reset() لأن reset() بيمسح الـ controllers
      final savedName = [
        _firstNameController.text.trim(),
        _fatherNameController.text.trim(),
        _grandfatherNameController.text.trim(),
        _familyNameController.text.trim(),
      ].where((e) => e.isNotEmpty).join(' ');

      final idImageUrl = await _uploadPatientImage(
        image:         _idImage,
        prefix:        'id',
        requiredImage: true,
      );

      final patientData = {
        'firstName':       _firstNameController.text.trim(),
        'fatherName':      _fatherNameController.text.trim(),
        'grandfatherName': _grandfatherNameController.text.trim(),
        'familyName':      _familyNameController.text.trim(),
        'idNumber':        idNumber,
        'birthDate':       DateFormat('yyyy-MM-dd').format(_birthDate!),
        'gender':          _gender,
        'address':         _addressController.text.trim(),
        'phone':           _phoneController.text.trim(),
        'idImage':         idImageUrl,
        'createdAt':       DateTime.now().toIso8601String(),
        'status':          'pending',
        'role':            'patient',
        'authUid':         idNumber,
        'studentId':       studentId ?? 'unknown_student_id',
      };

      final addUrl      = Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers');
      final addResponse = await http.post(
        addUrl,
        body:    json.encode({'uid': idNumber, ...patientData}),
        headers: {'Content-Type': 'application/json'},
      );

      if (addResponse.statusCode != 200 && addResponse.statusCode != 201) {
        throw Exception('API error: ${addResponse.body}');
      }

      if (!mounted) return;
      _showSnack(_translate('add_success'));

      _formKey.currentState!.reset();
      _safeSetState(() {
        _idImage             = null;
        _birthDate           = null;
        _gender              = null;
        _idValidationMessage = null;
        _isIdValid           = false;
        _lastCheckedId       = null;
      });
      _shouldCheckId = false;

      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => PrimaryExamBookingPage(
            patientUid:      idNumber,
            patientName:     savedName, // ✅ الاسم المحفوظ قبل reset
            patientIdNumber: idNumber,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final defaultMessage = e is ImageUploadException
          ? e.message
          : _translate('add_error');
      _showSnack(friendlyErrorMessage(
        defaultMessage:    defaultMessage,
        connectionMessage: _translate('connection_error'),
        error: e,
      ));
      _safeSetState(() => _isLoading = false);
    }
  }

  // ── عرض الصورة ───────────────────────────────────────────────────────────
  Widget _buildImageWidget({required bool isId}) {
    final image = _idImage;

    // ✅ loading منفصل للصورة
    if (_isPickingImage) {
      return const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 8),
          Text('جاري معالجة الصورة...', style: TextStyle(fontSize: 13)),
        ],
      );
    }

    if (image == null) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_a_photo, size: 50, color: Colors.red),
          const SizedBox(height: 8),
          Text(_translate('add_id_photo'),
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center),
        ],
      );
    }

    if (image is! Uint8List || image.isEmpty) {
      return const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.warning_amber_rounded, size: 40, color: Colors.orange),
          SizedBox(height: 8),
          Text('صيغة الصورة غير صحيحة'),
        ],
      );
    }

    return Stack(
      children: [
        Image.memory(
          image,
          width:           150,
          height:          150,
          fit:             BoxFit.cover,
          gaplessPlayback: true,
          filterQuality:   FilterQuality.high,
        ),
        Positioned(
          bottom: 8, right: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color:        Colors.green.withOpacity(0.8),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text('✓ تم التحميل',
                style: TextStyle(
                  color:      Colors.white,
                  fontSize:   12,
                  fontWeight: FontWeight.bold,
                )),
          ),
        ),
      ],
    );
  }

  // ── حقل نص مع FocusNode و TextInputAction ────────────────────────────────
  Widget _buildTextFormField({
    required TextEditingController controller,
    required String                labelText,
    required FocusNode             focusNode,
    FocusNode?                     nextFocus,
    TextInputAction                textInputAction = TextInputAction.next,
    TextInputType?                 keyboardType,
    bool                           obscureText = false,
    String? Function(String?)?     validator,
    Widget?                        prefixIcon,
    int?                           maxLength,
    List<TextInputFormatter>?      inputFormatters,
  }) {
    return TextFormField(
      controller:      controller,
      focusNode:       focusNode,
      keyboardType:    keyboardType,
      obscureText:     obscureText,
      maxLength:       maxLength,
      inputFormatters: inputFormatters,
      textInputAction: textInputAction,
      onFieldSubmitted: (_) {
        if (nextFocus != null) {
          FocusScope.of(context).requestFocus(nextFocus);
        } else {
          FocusScope.of(context).unfocus();
        }
      },
      decoration: InputDecoration(
        labelText:  labelText,
        labelStyle: TextStyle(color: primaryColor.withAlpha(204)),
        prefixIcon: prefixIcon,
        filled:     true,
        fillColor:  Colors.grey[50],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide:   BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide:   BorderSide(color: primaryColor, width: 2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      ),
      validator: validator,
    );
  }

  String? _validateArabicNameField(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return _translate('validation_required');
    if (!PatientValidators.isArabicName(trimmed)) {
      return _translate('validation_arabic_only');
    }
    return null;
  }

  // ── حقل رقم الهوية مع FocusNode ──────────────────────────────────────────
  Widget _buildIdNumberField({FocusNode? nextFocus}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 60,
          child: TextFormField(
            controller:      _idNumberController,
            focusNode:       _idNumberFocus,
            keyboardType:    TextInputType.phone,
            maxLength:       9,
            textInputAction: nextFocus != null
                ? TextInputAction.next
                : TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9]'))
            ],
            onFieldSubmitted: (_) {
              if (nextFocus != null) {
                FocusScope.of(context).requestFocus(nextFocus);
              } else {
                FocusScope.of(context).unfocus();
              }
            },
            decoration: InputDecoration(
              labelText:  _translate('id_number'),
              labelStyle: TextStyle(color: primaryColor.withAlpha(204)),
              prefixIcon: Icon(Icons.credit_card, color: accentColor),
              filled:     true,
              fillColor:  Colors.grey[50],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide:   BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide:   BorderSide(color: primaryColor, width: 2),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return _translate('validation_required');
              }
              if (!PatientValidators.isAsciiDigits(value)) {
                return _translate('validation_digits_only');
              }
              if (value.length < 9) return _translate('validation_id_length');
              if (!_isIdValid && value.length == 9) {
                return 'يجب التحقق من رقم الهوية أولاً';
              }
              return null;
            },
          ),
        ),
        if (_idValidationMessage != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              if (_checkingId)
                const SizedBox(
                  width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              if (_checkingId) const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _idValidationMessage!,
                  style: TextStyle(
                    color:      _isIdValid ? Colors.green : Colors.red,
                    fontSize:   14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildGenderRadioButtons() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: Text(_translate('gender'),
              style: const TextStyle(
                color:      Colors.black87,
                fontSize:   17,
                fontWeight: FontWeight.bold,
              )),
        ),
        Row(
          children: [
            Expanded(
              child: RadioListTile<String>(
                title:      Text(_translate('male')),
                value:      'male',
                groupValue: _gender,
                activeColor: primaryColor,
                onChanged: (value) => setState(() => _gender = value),
              ),
            ),
            Expanded(
              child: RadioListTile<String>(
                title:      Text(_translate('female')),
                value:      'female',
                groupValue: _gender,
                activeColor: primaryColor,
                onChanged: (value) => setState(() => _gender = value),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: Builder(
            builder: (context) => IconButton(
              icon:      const Icon(Icons.menu),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
          title:           Text(_translate('add_patient_title')),
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          actions:         const [],
        ),
        drawer: StudentSidebar(
          allowedFeatures: const <String>[
            'view_examinations',
            'add_patient',
            'appointments',
            'xray_upload',
          ],
          studentName:     _studentName,
          studentImageUrl: _studentImageUrl,
          studentId:       _studentId,
          onFeatureTap: (context, feature) {
            if (feature == 'xray_upload') _openStudentXrayUpload(context);
          },
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 700;
            final double horizontalPadding =
                isWide ? constraints.maxWidth * 0.15 : 16;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding, vertical: 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [

                    // ── صورة الهوية ─────────────────────────────────────
                    GestureDetector(
                      onTap: (_isLoading || _isPickingImage)
                          ? null
                          : () => _showImageSourcePicker(isId: true),
                      child: Container(
                        width: 170, height: 170,
                        decoration: BoxDecoration(
                          color:        Colors.grey[100],
                          border:       Border.all(color: Colors.red),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: _buildImageWidget(isId: true),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // ── المعلومات الشخصية ───────────────────────────────
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        border:       Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: [
                          Text(_translate('personal_info'),
                              style: const TextStyle(
                                fontSize:   18,
                                fontWeight: FontWeight.bold,
                                color:      Colors.black87,
                              )),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color:        Colors.blue[50],
                              border:       Border.all(color: Colors.blue[200]!),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: const [
                                  Icon(Icons.info, color: Colors.blue, size: 20),
                                  SizedBox(width: 8),
                                  Expanded(child: Text(
                                    'ملاحظة: جميع أسماء المريض يجب أن تكون باللغة العربية',
                                    style: TextStyle(fontSize: 13, color: Colors.blue, fontWeight: FontWeight.w500),
                                  )),
                                ]),
                                const SizedBox(height: 6),
                                Row(children: const [
                                  Icon(Icons.info, color: Colors.blue, size: 20),
                                  SizedBox(width: 8),
                                  Expanded(child: Text(
                                    'جميع الأرقام يجب أن تكون بالأرقام الإنجليزية (0-9)',
                                    style: TextStyle(fontSize: 13, color: Colors.blue, fontWeight: FontWeight.w500),
                                  )),
                                ]),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),

                          // حقول الاسم — ترتيب التنقل:
                          // الاسم الأول ← اسم الأب ← اسم الجد ← العائلة ← رقم الهوية
                          isWide
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: SizedBox(height: 60, child: _buildTextFormField(
                                      controller: _firstNameController,
                                      focusNode:  _firstNameFocus,
                                      nextFocus:  _fatherNameFocus,
                                      labelText:  _translate('first_name'),
                                      prefixIcon: Icon(Icons.person, color: accentColor),
                                      validator:  _validateArabicNameField,
                                    ))),
                                    const SizedBox(width: 16),
                                    Expanded(child: SizedBox(height: 60, child: _buildTextFormField(
                                      controller: _fatherNameController,
                                      focusNode:  _fatherNameFocus,
                                      nextFocus:  _grandfatherNameFocus,
                                      labelText:  _translate('father_name'),
                                      prefixIcon: Icon(Icons.person, color: accentColor),
                                      validator:  _validateArabicNameField,
                                    ))),
                                    const SizedBox(width: 16),
                                    Expanded(child: SizedBox(height: 60, child: _buildTextFormField(
                                      controller: _grandfatherNameController,
                                      focusNode:  _grandfatherNameFocus,
                                      nextFocus:  _familyNameFocus,
                                      labelText:  _translate('grandfather_name'),
                                      prefixIcon: Icon(Icons.person, color: accentColor),
                                      validator:  _validateArabicNameField,
                                    ))),
                                    const SizedBox(width: 16),
                                    Expanded(child: SizedBox(height: 60, child: _buildTextFormField(
                                      controller: _familyNameController,
                                      focusNode:  _familyNameFocus,
                                      nextFocus:  _idNumberFocus,
                                      labelText:  _translate('family_name'),
                                      prefixIcon: Icon(Icons.person, color: accentColor),
                                      validator:  _validateArabicNameField,
                                    ))),
                                  ],
                                )
                              : Column(children: [
                                  SizedBox(height: 60, child: _buildTextFormField(
                                    controller: _firstNameController,
                                    focusNode:  _firstNameFocus,
                                    nextFocus:  _fatherNameFocus,
                                    labelText:  _translate('first_name'),
                                    prefixIcon: Icon(Icons.person, color: accentColor),
                                    validator:  _validateArabicNameField,
                                  )),
                                  const SizedBox(height: 10),
                                  SizedBox(height: 60, child: _buildTextFormField(
                                    controller: _fatherNameController,
                                    focusNode:  _fatherNameFocus,
                                    nextFocus:  _grandfatherNameFocus,
                                    labelText:  _translate('father_name'),
                                    prefixIcon: Icon(Icons.person, color: accentColor),
                                    validator:  _validateArabicNameField,
                                  )),
                                  const SizedBox(height: 10),
                                  SizedBox(height: 60, child: _buildTextFormField(
                                    controller: _grandfatherNameController,
                                    focusNode:  _grandfatherNameFocus,
                                    nextFocus:  _familyNameFocus,
                                    labelText:  _translate('grandfather_name'),
                                    prefixIcon: Icon(Icons.person, color: accentColor),
                                    validator:  _validateArabicNameField,
                                  )),
                                  const SizedBox(height: 10),
                                  SizedBox(height: 60, child: _buildTextFormField(
                                    controller: _familyNameController,
                                    focusNode:  _familyNameFocus,
                                    nextFocus:  _idNumberFocus,
                                    labelText:  _translate('family_name'),
                                    prefixIcon: Icon(Icons.person, color: accentColor),
                                    validator:  _validateArabicNameField,
                                  )),
                                ]),

                          const SizedBox(height: 15),

                          // رقم الهوية + تاريخ الميلاد
                          // التنقل: رقم الهوية ← هاتف
                          isWide
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: _buildIdNumberField(nextFocus: _phoneFocus)),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: SizedBox(height: 60,
                                        child: InkWell(
                                          onTap: _selectBirthDate,
                                          child: InputDecorator(
                                            decoration: InputDecoration(
                                              labelText:  _translate('birth_date'),
                                              labelStyle: TextStyle(color: primaryColor.withAlpha(204)),
                                              prefixIcon: Icon(Icons.calendar_today, color: accentColor),
                                              filled:     true,
                                              fillColor:  Colors.grey[50],
                                              border: OutlineInputBorder(
                                                borderRadius: BorderRadius.circular(10),
                                                borderSide:   BorderSide(color: Colors.grey.shade300),
                                              ),
                                              contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                                            ),
                                            child: Text(
                                              _birthDate == null
                                                  ? _translate('select_date')
                                                  : DateFormat('yyyy-MM-dd').format(_birthDate!),
                                              style: TextStyle(fontSize: 16,
                                                  color: _birthDate == null ? Colors.grey[600] : Colors.black),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : Column(children: [
                                  _buildIdNumberField(nextFocus: _phoneFocus),
                                  const SizedBox(height: 10),
                                  SizedBox(height: 60,
                                    child: InkWell(
                                      onTap: _selectBirthDate,
                                      child: InputDecorator(
                                        decoration: InputDecoration(
                                          labelText:  _translate('birth_date'),
                                          labelStyle: TextStyle(color: primaryColor.withAlpha(204)),
                                          prefixIcon: Icon(Icons.calendar_today, color: accentColor),
                                          filled:     true,
                                          fillColor:  Colors.grey[50],
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(10),
                                            borderSide:   BorderSide(color: Colors.grey.shade300),
                                          ),
                                          contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                                        ),
                                        child: Text(
                                          _birthDate == null
                                              ? _translate('select_date')
                                              : DateFormat('yyyy-MM-dd').format(_birthDate!),
                                          style: TextStyle(fontSize: 16,
                                              color: _birthDate == null ? Colors.grey[600] : Colors.black),
                                        ),
                                      ),
                                    ),
                                  ),
                                ]),

                          const SizedBox(height: 15),
                          _buildGenderRadioButtons(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // ── معلومات التواصل ─────────────────────────────────
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        border:       Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: [
                          Text(_translate('contact_info'),
                              style: const TextStyle(
                                fontSize:   18,
                                fontWeight: FontWeight.bold,
                                color:      Colors.black87,
                              )),
                          const SizedBox(height: 20),
                          // التنقل: هاتف ← عنوان (done)
                          isWide
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: SizedBox(height: 60, child: _buildTextFormField(
                                      controller:     _phoneController,
                                      focusNode:      _phoneFocus,
                                      nextFocus:      _addressFocus,
                                      labelText:      _translate('phone'),
                                      keyboardType:   TextInputType.phone,
                                      maxLength:      10,
                                      prefixIcon:     Icon(Icons.phone, color: accentColor),
                                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9]'))],
                                      validator: (value) {
                                        if (value == null || value.isEmpty) return _translate('validation_required');
                                        if (!PatientValidators.isAsciiDigits(value)) return _translate('validation_digits_only');
                                        if (value.length < 10) return _translate('validation_phone_length');
                                        return null;
                                      },
                                    ))),
                                    const SizedBox(width: 16),
                                    Expanded(child: SizedBox(height: 60, child: _buildTextFormField(
                                      controller:      _addressController,
                                      focusNode:       _addressFocus,
                                      nextFocus:       null,
                                      textInputAction: TextInputAction.done,
                                      labelText:       _translate('address'),
                                      prefixIcon:      Icon(Icons.location_on, color: accentColor),
                                      validator: (value) {
                                        if (value == null || value.isEmpty) return _translate('validation_required');
                                        return null;
                                      },
                                    ))),
                                  ],
                                )
                              : Column(children: [
                                  SizedBox(height: 60, child: _buildTextFormField(
                                    controller:     _phoneController,
                                    focusNode:      _phoneFocus,
                                    nextFocus:      _addressFocus,
                                    labelText:      _translate('phone'),
                                    keyboardType:   TextInputType.phone,
                                    maxLength:      10,
                                    prefixIcon:     Icon(Icons.phone, color: accentColor),
                                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9]'))],
                                    validator: (value) {
                                      if (value == null || value.isEmpty) return _translate('validation_required');
                                      if (!PatientValidators.isAsciiDigits(value)) return _translate('validation_digits_only');
                                      if (value.length < 10) return _translate('validation_phone_length');
                                      return null;
                                    },
                                  )),
                                  const SizedBox(height: 10),
                                  SizedBox(height: 60, child: _buildTextFormField(
                                    controller:      _addressController,
                                    focusNode:       _addressFocus,
                                    nextFocus:       null,
                                    textInputAction: TextInputAction.done,
                                    labelText:       _translate('address'),
                                    prefixIcon:      Icon(Icons.location_on, color: accentColor),
                                    validator:       _validateArabicNameField,
                                  )),
                                ]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),

                    // ── زر الإضافة ──────────────────────────────────────
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _addPatient,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child: _isLoading
                            ? const CircularProgressIndicator(color: Colors.white)
                            : Text(
                                _translate('add_patient_button'),
                                style: const TextStyle(
                                  fontSize:   18,
                                  color:      Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _idNumberController.removeListener(_idNumberListener);

    // Controllers
    _firstNameController.dispose();
    _fatherNameController.dispose();
    _grandfatherNameController.dispose();
    _familyNameController.dispose();
    _idNumberController.dispose();
    _addressController.dispose();
    _phoneController.dispose();

    // FocusNodes
    _firstNameFocus.dispose();
    _fatherNameFocus.dispose();
    _grandfatherNameFocus.dispose();
    _familyNameFocus.dispose();
    _idNumberFocus.dispose();
    _phoneFocus.dispose();
    _addressFocus.dispose();

    super.dispose();
  }
}