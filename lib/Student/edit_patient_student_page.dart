// ignore_for_file: use_build_context_synchronously, deprecated_member_use

import 'package:flutter/material.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:convert';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:dcs/config/api_config.dart';
import 'package:dcs/services/upload_image_to_server.dart';
import 'package:dcs/services/image_processing_service.dart';

class EditPatientStudentPage extends StatefulWidget {
  final Map<String, dynamic> patient;
  const EditPatientStudentPage({super.key, required this.patient});

  @override
  State<EditPatientStudentPage> createState() => _EditPatientStudentPageState();
}

class _EditPatientStudentPageState extends State<EditPatientStudentPage> {
  final _formKey = GlobalKey<FormState>();
  DateTime? birthDate;
  String? gender;
  late TextEditingController firstNameController;
  late TextEditingController fatherNameController;
  late TextEditingController grandfatherNameController;
  late TextEditingController familyNameController;
  late TextEditingController phoneController;
  late TextEditingController addressController;
  late TextEditingController idNumberController;
  bool _isSaving = false;
  Uint8List? iqrarImageBytes;
  Uint8List? idImageBytes;
  bool _iqrarImageModified = false;
  bool _idImageModified = false;
  String? idImageUrl;
  String? iqrarImageUrl;
  String? _initialIqrarValue;
  final ImagePicker _picker = ImagePicker();
  final Color primaryColor = const Color(0xFF2A7A94);
  bool _checkingId = false;
  String? _idValidationMessage;
  bool _isIdValid = true;
  String? _originalIdNumber;
  late VoidCallback _idNumberListener;

  // ✅ تحديد نوع الجدول من الستيتس مرة واحدة
  bool get _isPending {
    final statusRaw =
        widget.patient['status'] ?? widget.patient['STATUS'] ?? widget.patient['state'];
    final status = statusRaw?.toString().toLowerCase() ?? '';
    return status.contains('pending');
  }

  @override
  void initState() {
    super.initState();

    _originalIdNumber = _pickFromMap(widget.patient, ['idNumber', 'IDNUMBER', 'id_number']);

    // birthDate parsing من الـ widget.patient الأولي
    _parseBirthDate(widget.patient['birthDate'] ?? widget.patient['BIRTHDATE']);

    // gender mapping
    _parseGender(widget.patient['gender'] ?? widget.patient['GENDER']);

    // id image
    final idImageValue = _pickFromMap(widget.patient, ['idImage', 'IDIMAGE', 'id_image']);
    if (idImageValue.isNotEmpty && _looksLikeHttpUrl(idImageValue)) {
      idImageUrl = idImageValue;
    }

    // Controllers
    firstNameController = TextEditingController(
        text: _pickFromMap(widget.patient, ['firstName', 'FIRSTNAME', 'first_name']));
    fatherNameController = TextEditingController(
        text: _pickFromMap(widget.patient, ['fatherName', 'FATHERNAME', 'father_name']));
    grandfatherNameController = TextEditingController(
        text: _pickFromMap(widget.patient,
            ['grandfatherName', 'GRANDFATHERNAME', 'grandfather_name']));
    familyNameController = TextEditingController(
        text: _pickFromMap(widget.patient, ['familyName', 'FAMILYNAME', 'family_name']));
    phoneController = TextEditingController(
        text: _pickFromMap(widget.patient, ['phone', 'PHONE']));
    addressController = TextEditingController(
        text: _pickFromMap(widget.patient, ['address', 'ADDRESS']));
    idNumberController = TextEditingController(
        text: _pickFromMap(widget.patient, ['idNumber', 'IDNUMBER', 'id_number']));

    _setupIdNumberListener();

    // iqrar
    final iqrarValue =
        _pickFromMap(widget.patient, ['iqrar', 'IQRAR', 'declaration']);
    if (iqrarValue.isNotEmpty && _looksLikeHttpUrl(iqrarValue)) {
      _initialIqrarValue = iqrarValue;
      iqrarImageUrl = iqrarValue;
    }

    // بعد ما تتبنى الـ controllers، حمّل البيانات من السيرفر
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadFromServer());
  }

  @override
  void dispose() {
    idNumberController.removeListener(_idNumberListener);
    firstNameController.dispose();
    fatherNameController.dispose();
    grandfatherNameController.dispose();
    familyNameController.dispose();
    phoneController.dispose();
    addressController.dispose();
    idNumberController.dispose();
    super.dispose();
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  String _pickFromMap(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      final v = map[k];
      if (v == null) continue;
      final s = v.toString().trim();
      if (s.isNotEmpty && s.toLowerCase() != 'null' && s.toLowerCase() != 'undefined') {
        return s;
      }
    }
    return '';
  }

  void _parseBirthDate(dynamic b) {
    if (b == null) return;
    try {
      if (b is String) {
        final parsed = DateTime.tryParse(b);
        if (parsed != null) birthDate = b.endsWith('Z') ? parsed.toLocal() : parsed;
      } else if (b is int) {
        birthDate = DateTime.fromMillisecondsSinceEpoch(b);
      } else if (b is double) {
        birthDate = DateTime.fromMillisecondsSinceEpoch(b.toInt());
      }
    } catch (e) {
      debugPrint('Error parsing birthDate: $e');
    }
  }

  void _parseGender(dynamic g) {
    if (g == null) return;
    final val = g.toString().toLowerCase();
    if (val == 'male' || val == 'ذكر') {
      gender = 'male';
    } else if (val == 'female' || val == 'أنثى') {
      gender = 'female';
    }
  }

  String? _getPatientId() {
    final keys = [
      'USER_UID', 'userUid', 'PATIENT_UID', 'patientUid',
      'patient_uid', 'id', 'USER_ID', 'uid'
    ];
    for (final k in keys) {
      final v = widget.patient[k];
      if (v != null) {
        final s = v.toString().trim();
        if (s.isNotEmpty) return s;
      }
    }
    return null;
  }

  bool _looksLikeHttpUrl(String value) {
    final t = value.trim();
    return t.startsWith('http://') || t.startsWith('https://');
  }

  // ─── ID Validation ────────────────────────────────────────────────────────

  void _setupIdNumberListener() {
    _idNumberListener = () {
      final text = idNumberController.text.trim();
      if (text.length == 9) {
        if (_originalIdNumber != null && text == _originalIdNumber) {
          setState(() {
            _idValidationMessage = null;
            _isIdValid = true;
          });
        } else {
          _checkIdNumberAvailability(text);
        }
      } else {
        setState(() {
          _idValidationMessage = null;
          _isIdValid = text.isNotEmpty ? false : true;
        });
      }
    };
    idNumberController.addListener(_idNumberListener);
  }

  Future<void> _checkIdNumberAvailability(String idNumber) async {
    if (_checkingId) return;
    setState(() {
      _checkingId = true;
      _idValidationMessage = 'جاري التحقق من رقم الهوية...';
      _isIdValid = false;
    });
    try {
      // تحقق من جدول PATIENTS
      final checkResponse = await http
          .get(Uri.parse('${ApiConfig.baseUrl}/API/patients/check-id/$idNumber'));
      if (checkResponse.statusCode == 200) {
        final result = json.decode(checkResponse.body);
        if (result is Map && result['exists'] == true) {
          setState(() {
            _idValidationMessage = '❌ رقم الهوية مسجل مسبقاً في النظام';
            _isIdValid = false;
          });
          return;
        }
      }

      // تحقق من جدول PENDINGUSERS
      final pendingResponse = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/check-id'),
        body: json.encode({'idNumber': idNumber}),
        headers: {'Content-Type': 'application/json'},
      );
      if (pendingResponse.statusCode == 409) {
        setState(() {
          _idValidationMessage = '❌ رقم الهوية موجود في قائمة الانتظار';
          _isIdValid = false;
        });
        return;
      }

      setState(() {
        _idValidationMessage = '✅ رقم الهوية متاح';
        _isIdValid = true;
      });
    } catch (e) {
      setState(() {
        _idValidationMessage = '⚠️ فشل التحقق - حاول مرة أخرى';
        _isIdValid = false;
      });
    } finally {
      setState(() => _checkingId = false);
    }
  }

  // ─── Load from server ─────────────────────────────────────────────────────

  Future<void> _maybeLoadFromServer() async {
    final patientId = _getPatientId();
    if (patientId == null) return;

    try {
      final http.Response resp;

      if (_isPending) {
        // ✅ pending → PENDINGUSERS
        resp = await http
            .get(Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/$patientId'));
      } else {
        // ✅ active / approved → PATIENTS
        resp = await http
            .get(Uri.parse('${ApiConfig.baseUrl}/API/patients/$patientId'));
      }

      if (resp.statusCode == 200 && mounted) {
        final raw = json.decode(resp.body);
        final Map<String, dynamic>? data = raw is List
            ? (raw.isNotEmpty ? Map<String, dynamic>.from(raw.first) : null)
            : (raw is Map<String, dynamic> ? raw : null);
        if (data != null) _fillFormFromData(data);
      }
    } catch (e) {
      debugPrint('Failed to load patient data from server: $e');
    }
  }

  void _fillFormFromData(Map<String, dynamic> data) {
    String pick(List<String> keys) {
      for (final k in keys) {
        final v = data[k];
        if (v == null) continue;
        final s = v.toString().trim();
        if (s.isNotEmpty && s.toLowerCase() != 'null' && s.toLowerCase() != 'undefined') {
          return s;
        }
      }
      return '';
    }

    setState(() {
      firstNameController.text =
          pick(['FIRSTNAME', 'firstName', 'first_name']);
      fatherNameController.text =
          pick(['FATHERNAME', 'fatherName', 'father_name']);
      grandfatherNameController.text =
          pick(['GRANDFATHERNAME', 'grandfatherName', 'grandfather_name']);
      familyNameController.text =
          pick(['FAMILYNAME', 'familyName', 'family_name']);
      phoneController.text = pick(['PHONE', 'phone']);
      addressController.text = pick(['ADDRESS', 'address']);

      final idNum = pick(['IDNUMBER', 'idNumber', 'id_number']);
      idNumberController.text = idNum;
      // حدّث الـ original بعد تحميل البيانات من السيرفر
      if (idNum.isNotEmpty) _originalIdNumber = idNum;

      // birthDate
      _parseBirthDate(data['BIRTHDATE'] ?? data['birthDate']);

      // gender
      _parseGender(data['GENDER'] ?? data['gender']);

      // id image
      final idImg = pick(['IDIMAGE', 'idImage', 'id_image']);
      if (idImg.isNotEmpty && _looksLikeHttpUrl(idImg)) idImageUrl = idImg;

      // iqrar
      final iqrar = pick(['IQRAR', 'iqrar', 'declaration']);
      if (iqrar.isNotEmpty && _looksLikeHttpUrl(iqrar)) {
        _initialIqrarValue = iqrar;
        iqrarImageUrl = iqrar;
      }
    });
  }

  // ─── Save ─────────────────────────────────────────────────────────────────

  Future<void> savePatient() async {
    if (!_formKey.currentState!.validate()) return;

    if (gender == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الرجاء اختيار الجنس')),
      );
      return;
    }

    final idNum = idNumberController.text.trim();
    if (idNum.length < 9) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('رقم الهوية يجب أن يكون 9 أرقام')),
      );
      return;
    }

    if (phoneController.text.trim().length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('رقم الهاتف يجب أن يكون 10 أرقام')),
      );
      return;
    }

    if (!_isIdValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('رقم الهوية غير متاح')),
      );
      return;
    }

    if (_isSaving) return;
    setState(() => _isSaving = true);

    final patientId = _getPatientId();
    if (patientId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يوجد معرف للمريض!')),
      );
      setState(() => _isSaving = false);
      return;
    }

    // بناء الـ payload
  // ابحث عن هاد السطر في savePatient:
final Map<String, dynamic> updateData = {
  'firstName': firstNameController.text.trim(),
  'fatherName': fatherNameController.text.trim(),
  'grandfatherName': grandfatherNameController.text.trim(),
  'familyName': familyNameController.text.trim(),
  'idNumber': idNum,
  'phone': phoneController.text.trim(),
  'address': addressController.text.trim(),
  'gender': gender,
  'birthDate': birthDate != null
      ? "${birthDate!.year.toString().padLeft(4, '0')}-"
          "${birthDate!.month.toString().padLeft(2, '0')}-"
          "${birthDate!.day.toString().padLeft(2, '0')}"
      : null,
};

// ✅ أضف هذا السطر مباشرة بعد بناء updateData:
// لو المريض pending وتغير idNumber، لازم USER_UID يتغير كمان
if (_isPending && idNum != _originalIdNumber) {
  updateData['newUserUid'] = idNum; // نبعت الـ UID الجديد للسيرفر
}

    // رفع صورة الهوية لو تغيرت
    if (_idImageModified && idImageBytes != null) {
      final url = await _uploadImageBytesToServer(idImageBytes!, 'id');
      if (url == null) {
        setState(() => _isSaving = false);
        return;
      }
      updateData['idImage'] = url;
    }

    // رفع الإقرار لو تغير
    if (_iqrarImageModified && iqrarImageBytes != null) {
      final url = await _uploadImageBytesToServer(iqrarImageBytes!, 'iqrar');
      if (url == null) {
        setState(() => _isSaving = false);
        return;
      }
      // ⚠️ لو pending لا ترسل iqrar هنا - السيرفر بيحذف المريض من PENDINGUSERS تلقائياً
      // الـ iqrar بيُرفع بشكل منفصل من StudentPendingPatientsPage
      if (!_isPending) {
        updateData['iqrar'] = url;
      }
    } else if (!_iqrarImageModified &&
        !_isPending &&
        _initialIqrarValue != null &&
        _initialIqrarValue!.isNotEmpty &&
        _looksLikeHttpUrl(_initialIqrarValue!)) {
      // للمرضى الـ active: احتفظ بالـ iqrar الموجود
      updateData['iqrar'] = _initialIqrarValue!;
    }

    try {
      final http.Response response;

      if (_isPending) {
        // ✅ pending → pendingUsers مباشرة
        response = await http.put(
          Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/$patientId'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(updateData),
        );
      } else {
        // ✅ active → patients مباشرة
        response = await http.put(
          Uri.parse('${ApiConfig.baseUrl}/API/patients/$patientId'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(updateData),
        );
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ بيانات المريض بنجاح')),
        );
        
        // ✅ تحديث الحجزات برقم الهوية والبيانات الجديدة
        try {
          await _updateAppointmentsForPatient(patientId, idNum, updateData);
        } catch (e) {
          debugPrint('⚠️ تحذير: فشل تحديث بعض الحجوزات: $e');
          // لا نوقف الحفظ إذا فشل تحديث الحجوزات
        }
        
        // أرجع الداتا المحدّثة للصفحة السابقة
        final updatedPatient = Map<String, dynamic>.from(widget.patient)
          ..addAll(updateData);
        Navigator.pop(context, updatedPatient);
      } else {
        debugPrint('❌ Save failed: ${response.statusCode} - ${response.body}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء الحفظ: ${response.body}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء الحفظ: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ─── Update Appointments ──────────────────────────────────────────────────

  Future<void> _updateAppointmentsForPatient(
    String patientId,
    String newIdNumber,
    Map<String, dynamic> updatedPatientData,
  ) async {
    try {
      // 1️⃣ جلب كل الحجوزات لهذا المريض
      final appointmentsResponse = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/API/appointments'),
      );

      if (appointmentsResponse.statusCode != 200) {
        debugPrint('❌ فشل جلب الحجوزات');
        return;
      }

      final appointmentsData = json.decode(appointmentsResponse.body);
      List<dynamic> appointmentsList = [];
      
      if (appointmentsData is List) {
        appointmentsList = appointmentsData;
      } else if (appointmentsData is Map && appointmentsData['data'] is List) {
        appointmentsList = appointmentsData['data'];
      }

      // 2️⃣ البحث عن الحجوزات التابعة لهذا المريض
      List<Map<String, dynamic>> patientAppointments = [];
      for (final apt in appointmentsList) {
        final aptMap = Map<String, dynamic>.from(apt);
        
        // تطابق الحجز بـ PATIENT_UID أو IDNUMBER
        final aptPatientUid = (aptMap['PATIENT_UID'] ?? aptMap['patient_uid'] ?? '').toString().trim();
        final aptIdNumber = (aptMap['PATIENT_ID_NUMBER'] ?? aptMap['patient_id_number'] ?? 
                             aptMap['IDNUMBER'] ?? aptMap['idNumber'] ?? '').toString().trim();
        
        // هل هذا الحجز لنفس المريض؟
        if (aptPatientUid == patientId || aptIdNumber == _originalIdNumber) {
          patientAppointments.add(aptMap);
        }
      }

      debugPrint('🔍 وجدنا ${patientAppointments.length} حجز للمريض $patientId');

      // 3️⃣ تحديث كل حجز
      for (final apt in patientAppointments) {
        final appointmentId = apt['APPOINTMENT_ID'] ?? 
                             apt['appointment_id'] ?? 
                             apt['ID'] ?? 
                             apt['id'];
        
        if (appointmentId == null) {
          debugPrint('⚠️ الحجز بدون معرف، سكيب');
          continue;
        }

        // بناء بيانات التحديث للحجز
        final appointmentUpdate = {
          'PATIENT_ID_NUMBER': newIdNumber,
          'PATIENT_NAME': '${updatedPatientData['firstName']} ${updatedPatientData['familyName']}'.trim(),
          'FULL_NAME': '${updatedPatientData['firstName']} '
                      '${updatedPatientData['fatherName']} '
                      '${updatedPatientData['grandfatherName']} '
                      '${updatedPatientData['familyName']}'.trim(),
          'FIRSTNAME': updatedPatientData['firstName'],
          'FATHERNAME': updatedPatientData['fatherName'],
          'GRANDFATHERNAME': updatedPatientData['grandfatherName'],
          'FAMILYNAME': updatedPatientData['familyName'],
          'PHONE': updatedPatientData['phone'],
        };

        try {
          final updateResponse = await http.put(
            Uri.parse('${ApiConfig.baseUrl}/appointments/$appointmentId'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(appointmentUpdate),
          );

          if (updateResponse.statusCode == 200 || updateResponse.statusCode == 201) {
            debugPrint('✅ تم تحديث الحجز $appointmentId');
          } else {
            debugPrint('⚠️ فشل تحديث الحجز $appointmentId: ${updateResponse.statusCode}');
          }
        } catch (e) {
          debugPrint('❌ خطأ في تحديث الحجز $appointmentId: $e');
        }
      }
    } catch (e) {
      debugPrint('❌ خطأ في عملية تحديث الحجوزات: $e');
    }
  }

  // ─── Save Patient ───────────────────────────────────────────────────────

  Future<void> _pickIdImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      try {
        final bytes = await ImageProcessingService.processImage(
          image: image,
          quality: 'high',
        );

        if (!ImageProcessingService.isFileSizeValid(bytes)) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('❌ حجم الصورة كبير جداً (أكثر من 50MB)')),
            );
          }
          return;
        }

        setState(() {
          idImageBytes = bytes;
          idImageUrl = null;
          _idImageModified = true;
        });
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ خطأ في معالجة الصورة: $e'),
              backgroundColor: Colors.red[600],
            ),
          );
        }
      }
    }
  }

  Future<void> pickIqrarImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      try {
        final bytes = await ImageProcessingService.processImage(
          image: image,
          quality: 'high',
        );

        if (!ImageProcessingService.isFileSizeValid(bytes)) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('❌ حجم الصورة كبير جداً (أكثر من 50MB)')),
            );
          }
          return;
        }

        setState(() {
          iqrarImageBytes = bytes;
          iqrarImageUrl = null;
          _iqrarImageModified = true;
        });
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ خطأ في معالجة الصورة: $e'),
              backgroundColor: Colors.red[600],
            ),
          );
        }
      }
    }
  }

  Future<String?> _uploadImageBytesToServer(
      Uint8List bytes, String prefix) async {
    try {
      final compressed = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: 800,
        minHeight: 800,
        quality: 70,
      );
      final fileName = '$prefix-${DateTime.now().millisecondsSinceEpoch}.jpg';
      final uploadedUrl = await uploadImageToServer(
        Uint8List.fromList(compressed),
        fileName: fileName,
      );
      if (uploadedUrl == null) throw Exception('Server upload returned null');
      return uploadedUrl;
    } catch (e) {
      debugPrint('Failed to upload image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر رفع الصورة، حاول مرة أخرى')),
        );
      }
      return null;
    }
  }

  void _previewImage(Uint8List? bytes, String? url) {
    if (bytes == null && (url == null || url.isEmpty)) return;
    final Widget content = bytes != null
        ? Image.memory(bytes, fit: BoxFit.contain)
        : Image.network(url!, fit: BoxFit.contain);
    showDialog(
      context: context,
      builder: (context) => Dialog(child: InteractiveViewer(child: content)),
    );
  }

  // ─── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width > 700;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('تعديل بيانات المريض'),
          backgroundColor: primaryColor,
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final double hPad =
                isWide ? constraints.maxWidth * 0.12 : 16;
            return SingleChildScrollView(
              padding:
                  EdgeInsets.symmetric(horizontal: hPad, vertical: 20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // ── صور الهوية والإقرار ──
                    isWide
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _buildImageCard(
                                title: 'صورة الهوية',
                                imageBytes: idImageBytes,
                                imageUrl: idImageUrl,
                                onTap: _pickIdImage,
                                onPreview: () =>
                                    _previewImage(idImageBytes, idImageUrl),
                              ),
                              _buildImageCard(
                                title: 'صورة الإقرار',
                                imageBytes: iqrarImageBytes,
                                imageUrl: iqrarImageUrl,
                                onTap: pickIqrarImage,
                                onPreview: () => _previewImage(
                                    iqrarImageBytes, iqrarImageUrl),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              _buildImageCard(
                                title: 'صورة الهوية',
                                imageBytes: idImageBytes,
                                imageUrl: idImageUrl,
                                onTap: _pickIdImage,
                                onPreview: () =>
                                    _previewImage(idImageBytes, idImageUrl),
                              ),
                              const SizedBox(height: 16),
                              _buildImageCard(
                                title: 'صورة الإقرار',
                                imageBytes: iqrarImageBytes,
                                imageUrl: iqrarImageUrl,
                                onTap: pickIqrarImage,
                                onPreview: () => _previewImage(
                                    iqrarImageBytes, iqrarImageUrl),
                              ),
                            ],
                          ),

                    const SizedBox(height: 24),

                    // ── المعلومات الشخصية ──
                    _buildSection(
                      title: 'المعلومات الشخصية',
                      child: Column(
                        children: [
                          _buildTwoFieldsRow(
                            isWide: isWide,
                            first: _buildTextField(
                              controller: firstNameController,
                              label: 'الاسم الأول *',
                              icon: Icons.person,
                              validator: _requiredValidator,
                            ),
                            second: _buildTextField(
                              controller: fatherNameController,
                              label: 'اسم الأب *',
                              icon: Icons.person,
                              validator: _requiredValidator,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildTwoFieldsRow(
                            isWide: isWide,
                            first: _buildTextField(
                              controller: grandfatherNameController,
                              label: 'اسم الجد *',
                              icon: Icons.person,
                              validator: _requiredValidator,
                            ),
                            second: _buildTextField(
                              controller: familyNameController,
                              label: 'اسم العائلة *',
                              icon: Icons.person,
                              validator: _requiredValidator,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildTwoFieldsRow(
                            isWide: isWide,
                            first: _buildTextField(
                              controller: idNumberController,
                              label: 'رقم الهوية *',
                              icon: Icons.credit_card,
                              keyboardType: TextInputType.number,
                              maxLength: 9,
                              suffixIcon: _checkingId
                                  ? Padding(
                                      padding:
                                          const EdgeInsets.only(right: 12),
                                      child: SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: primaryColor,
                                        ),
                                      ),
                                    )
                                  : null,
                              validator: (val) {
                                if (val == null || val.isEmpty) {
                                  return 'هذا الحقل مطلوب';
                                }
                                if (val.length < 9) {
                                  return 'رقم الهوية يجب أن يكون 9 أرقام';
                                }
                                return null;
                              },
                            ),
                            second: _buildDatePickerField(),
                          ),
                          if (_idValidationMessage != null) ...[
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                _idValidationMessage!,
                                style: TextStyle(
                                  color: _idValidationMessage!
                                          .startsWith('✅')
                                      ? Colors.green
                                      : Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          _buildGenderSelector(),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ── معلومات التواصل ──
                    _buildSection(
                      title: 'معلومات التواصل',
                      child: _buildTwoFieldsRow(
                        isWide: isWide,
                        first: _buildTextField(
                          controller: phoneController,
                          label: 'رقم الهاتف *',
                          icon: Icons.phone,
                          keyboardType: TextInputType.phone,
                          maxLength: 10,
                          validator: (val) {
                            if (val == null || val.isEmpty) {
                              return 'هذا الحقل مطلوب';
                            }
                            if (val.length < 10) {
                              return 'رقم الهاتف يجب أن يكون 10 أرقام';
                            }
                            return null;
                          },
                        ),
                        second: _buildTextField(
                          controller: addressController,
                          label: 'العنوان *',
                          icon: Icons.location_on,
                          validator: _requiredValidator,
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── زر الحفظ ──
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : savePatient,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          padding:
                              const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text(
                                'حفظ التعديلات',
                                style: TextStyle(
                                    fontSize: 18, color: Colors.white),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ─── UI Widgets ───────────────────────────────────────────────────────────

  Widget _buildSection({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildTwoFieldsRow(
      {required bool isWide,
      required Widget first,
      required Widget second}) {
    if (!isWide) {
      return Column(
          children: [first, const SizedBox(height: 10), second]);
    }
    return Row(children: [
      Expanded(child: first),
      const SizedBox(width: 12),
      Expanded(child: second)
    ]);
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int? maxLength,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLength: maxLength,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: primaryColor),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.grey[50],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: primaryColor, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
            vertical: 14, horizontal: 14),
      ),
      validator: validator,
    );
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.isEmpty) return 'هذا الحقل مطلوب';
    return null;
  }

  Widget _buildDatePickerField() {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: birthDate ?? DateTime(2000, 1, 1),
          firstDate: DateTime(1900),
          lastDate: DateTime.now(),
        );
        if (picked != null) setState(() => birthDate = picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'تاريخ الميلاد *',
          prefixIcon:
              Icon(Icons.calendar_today, color: primaryColor),
          filled: true,
          fillColor: Colors.grey[50],
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          contentPadding: const EdgeInsets.symmetric(
              vertical: 14, horizontal: 14),
        ),
        child: Text(
          birthDate != null
              ? "${birthDate!.year}-"
                  "${birthDate!.month.toString().padLeft(2, '0')}-"
                  "${birthDate!.day.toString().padLeft(2, '0')}"
              : 'اختر التاريخ',
          style: TextStyle(
            color:
                birthDate == null ? Colors.grey[600] : Colors.black,
          ),
        ),
      ),
    );
  }

  Widget _buildGenderSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('الجنس *',
            style:
                TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        Row(
          children: [
            Expanded(
              child: RadioListTile<String>(
                title: const Text('ذكر'),
                value: 'male',
                groupValue: gender,
                activeColor: primaryColor,
                onChanged: (val) => setState(() => gender = val),
              ),
            ),
            Expanded(
              child: RadioListTile<String>(
                title: const Text('أنثى'),
                value: 'female',
                groupValue: gender,
                activeColor: primaryColor,
                onChanged: (val) => setState(() => gender = val),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildImageCard({
    required String title,
    required Uint8List? imageBytes,
    String? imageUrl,
    required VoidCallback onTap,
    required VoidCallback onPreview,
  }) {
    final hasImage =
        imageBytes != null || (imageUrl != null && imageUrl.isNotEmpty);
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 170,
              height: 170,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                border: Border.all(color: primaryColor),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: hasImage
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          imageBytes != null
                              ? Image.memory(imageBytes,
                                  fit: BoxFit.cover)
                              : Image.network(imageUrl!,
                                  fit: BoxFit.cover),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: ClipOval(
                              child: Material(
                                color: Colors.black45,
                                child: InkWell(
                                  onTap: onPreview,
                                  child: const Padding(
                                    padding: EdgeInsets.all(6),
                                    child: Icon(
                                      Icons.remove_red_eye,
                                      size: 20,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.add_a_photo,
                                size: 40, color: Colors.grey),
                            const SizedBox(height: 6),
                            Text('اضغط للإضافة',
                                style:
                                    TextStyle(color: primaryColor)),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(title,
            style: TextStyle(
                color: primaryColor, fontWeight: FontWeight.bold)),
      ],
    );
  }
}