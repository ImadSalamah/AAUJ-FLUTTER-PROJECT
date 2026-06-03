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

class EditPatientPage extends StatefulWidget {
  final Map<String, dynamic> patient;
  const EditPatientPage({super.key, required this.patient});

  @override
  State<EditPatientPage> createState() => _EditPatientPageState();
}

class _EditPatientPageState extends State<EditPatientPage> {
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

  @override
  void initState() {
    _originalIdNumber = widget.patient['idNumber']?.toString().trim();
    // تاريخ الميلاد
    if (widget.patient['birthDate'] != null) {
      try {
        final b = widget.patient['birthDate'];
        if (b is String) {
          // Parse as UTC then convert to local
          final parsed = DateTime.tryParse(b);
          if (parsed != null) {
            // If the string ends with Z, it's UTC; convert to local
            birthDate = b.endsWith('Z') ? parsed.toLocal() : parsed;
          }
        } else if (b is int) {
          // Milliseconds since epoch - already correct
          birthDate = DateTime.fromMillisecondsSinceEpoch(b);
        } else if (b is double) {
          // Milliseconds since epoch - already correct
          birthDate = DateTime.fromMillisecondsSinceEpoch(b.toInt());
        }
      } catch (e) {
        debugPrint('Error parsing birthDate: $e');
        birthDate = null;
      }
    }
    debugPrint('📅 Parsed birthDate: $birthDate from ${widget.patient['birthDate']}');
    // الجنس
    if (widget.patient['gender'] != null &&
        widget.patient['gender'].toString().isNotEmpty) {
      final g = widget.patient['gender'].toString().toLowerCase();
      if (g == 'male' || g == 'ذكر') {
        gender = 'male';
      } else if (g == 'female' || g == 'أنثى') {
        gender = 'female';
      } else {
        gender = null;
      }
    }
    // صورة الهوية
    final idImageValue = widget.patient['idImage'];
    if (idImageValue != null &&
        idImageValue is String &&
        idImageValue.trim().isNotEmpty &&
        _looksLikeHttpUrl(idImageValue)) {
      idImageUrl = idImageValue.trim();
    }
    super.initState();
    firstNameController = TextEditingController(
        text: widget.patient['firstName']?.toString() ?? '');
    fatherNameController = TextEditingController(
        text: widget.patient['fatherName']?.toString() ?? '');
    grandfatherNameController = TextEditingController(
        text: widget.patient['grandfatherName']?.toString() ?? '');
    familyNameController = TextEditingController(
        text: widget.patient['familyName']?.toString() ?? '');
    phoneController =
        TextEditingController(text: widget.patient['phone']?.toString() ?? '');
    addressController = TextEditingController(
        text: widget.patient['address']?.toString() ?? '');
    idNumberController = TextEditingController(
        text: widget.patient['idNumber']?.toString() ?? '');
    _setupIdNumberListener();
    // جلب صورة الإقرار من declaration أو من المرفقات
    String? iqrarValue;
    final declarationValue = widget.patient['declaration'];
    if (declarationValue != null &&
        declarationValue is String &&
        declarationValue.isNotEmpty) {
      iqrarValue = declarationValue;
    } else if (widget.patient['attachments'] != null &&
        widget.patient['attachments'] is Map) {
      final attachments = widget.patient['attachments'] as Map;
      for (final att in attachments.values) {
        if (att is Map &&
            (att['isIqrar'] == true || att['isIqrar'] == 'true')) {
          final url = att['url']?.toString().trim();
          if (url != null && url.isNotEmpty) {
            iqrarValue = url;
            break;
          }
        }
      }
    } else if (widget.patient['iqrar'] != null &&
        widget.patient['iqrar'] is String &&
        widget.patient['iqrar'].toString().isNotEmpty) {
      iqrarValue = widget.patient['iqrar'];
    }
    if (iqrarValue != null &&
        iqrarValue.isNotEmpty &&
        _looksLikeHttpUrl(iqrarValue)) {
      _initialIqrarValue = iqrarValue.trim();
      iqrarImageUrl = _initialIqrarValue;
    }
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
              const SnackBar(content: Text('❌ حجم الصورة كبير جداً')),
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
          _isIdValid = false;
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
      final checkUrl =
          Uri.parse('${ApiConfig.baseUrl}/API/patients/check-id/$idNumber');
      final checkResponse = await http.get(checkUrl);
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

      final pendingCheckUrl =
          Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/check-id');
      final pendingCheckResponse = await http.post(
        pendingCheckUrl,
        body: json.encode({'idNumber': idNumber}),
        headers: {'Content-Type': 'application/json'},
      );

      if (pendingCheckResponse.statusCode == 409) {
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
      setState(() {
        _checkingId = false;
      });
    }
  }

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
    final phoneNum = phoneController.text.trim();
    if (phoneNum.length < 9) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('رقم الهاتف يجب أن يكون 9 أرقام على الأقل')),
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
    // حفظ البيانات في قاعدة البيانات عبر API (مسموح فقط بالحقول التي يقبلها السيرفر)
    final patientId = widget.patient['PATIENT_UID'] ??
      widget.patient['patientUid'] ??
      widget.patient['patient_uid'] ??
      widget.patient['USER_UID'] ??
      widget.patient['userUid'] ??
      widget.patient['id'] ??
      widget.patient['userId'] ??
      widget.patient['USER_ID'] ??
      widget.patient['uid'] ??
      widget.patient['UID'];
    if (patientId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يوجد معرف للمريض!')),
      );
      return;
    }
    // الحقول التي يقبلها السيرفر: firstName, fatherName, grandfatherName, familyName,
    // birthDate (yyyy-MM-dd), gender, address, phone, idImage, iqrar
    Map<String, dynamic> updateData = {
      'firstName': firstNameController.text.trim(),
      'fatherName': fatherNameController.text.trim(),
      'grandfatherName': grandfatherNameController.text.trim(),
      'familyName': familyNameController.text.trim(),
      'idNumber': idNum,
      'phone': phoneController.text.trim(),
      'address': addressController.text.trim(),
      'birthDate': birthDate != null
          ? "${birthDate!.year.toString().padLeft(4, '0')}-${birthDate!.month.toString().padLeft(2, '0')}-${birthDate!.day.toString().padLeft(2, '0')}"
          : null,
      'gender': gender,
    };
    
    debugPrint('📅 Saving birthDate: ${updateData['birthDate']} from $birthDate');
    // رفع الصور إلى التخزين الخارجي فقط عند التعديل
    if (_idImageModified && idImageBytes != null) {
      final uploadedIdImage =
          await _uploadImageBytesToServer(idImageBytes!, 'id');
      if (uploadedIdImage == null) {
        return;
      }
      updateData['idImage'] = uploadedIdImage;
    }
    if (_iqrarImageModified && iqrarImageBytes != null) {
      final uploadedIqrarImage =
          await _uploadImageBytesToServer(iqrarImageBytes!, 'iqrar');
      if (uploadedIqrarImage == null) {
        return;
      }
      updateData['iqrar'] = uploadedIqrarImage;
    } else if (!_iqrarImageModified &&
        _initialIqrarValue != null &&
        _initialIqrarValue!.isNotEmpty &&
        _looksLikeHttpUrl(_initialIqrarValue!)) {
      updateData['iqrar'] = _initialIqrarValue!.trim();
    }
    try {
      final response = await http.put(
        Uri.parse('${ApiConfig.baseUrl}/API/patients/$patientId'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(updateData),
      );
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ بيانات المريض')),
        );
        final updatedPatient = Map<String, dynamic>.from(widget.patient);
        updatedPatient['firstName'] = updateData['firstName'];
        updatedPatient['fatherName'] = updateData['fatherName'];
        updatedPatient['grandfatherName'] = updateData['grandfatherName'];
        updatedPatient['familyName'] = updateData['familyName'];
        updatedPatient['idNumber'] = updateData['idNumber'];
        updatedPatient['phone'] = updateData['phone'];
        updatedPatient['address'] = updateData['address'];
        updatedPatient['birthDate'] = updateData['birthDate'];
        updatedPatient['gender'] = updateData['gender'];
        if (updateData.containsKey('idImage')) {
          updatedPatient['idImage'] = updateData['idImage'];
        }
        if (updateData.containsKey('iqrar')) {
          updatedPatient['iqrar'] = updateData['iqrar'];
        }
        Navigator.pop(context, updatedPatient);
      } else {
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
            final double horizontalPadding =
                isWide ? constraints.maxWidth * 0.12 : 16;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding, vertical: 20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // صور الهوية والإقرار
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
                    // المعلومات الشخصية
                    _buildSection(
                      title: 'المعلومات الشخصية',
                      child: Column(
                        children: [
                          _buildTwoFieldsRow(
                            isWide: isWide,
                            first: _buildTextFormField(
                              controller: firstNameController,
                              label: 'الاسم الأول *',
                              icon: Icons.person,
                              validator: _requiredValidator,
                            ),
                            second: _buildTextFormField(
                              controller: fatherNameController,
                              label: 'اسم الأب *',
                              icon: Icons.person,
                              validator: _requiredValidator,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildTwoFieldsRow(
                            isWide: isWide,
                            first: _buildTextFormField(
                              controller: grandfatherNameController,
                              label: 'اسم الجد *',
                              icon: Icons.person,
                              validator: _requiredValidator,
                            ),
                            second: _buildTextFormField(
                              controller: familyNameController,
                              label: 'اسم العائلة *',
                              icon: Icons.person,
                              validator: _requiredValidator,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildTwoFieldsRow(
                            isWide: isWide,
                            first: _buildTextFormField(
                              controller: idNumberController,
                              label: 'رقم الهوية *',
                              icon: Icons.credit_card,
                              keyboardType: TextInputType.number,
                              maxLength: 9,
                              suffixIcon: _checkingId
                                  ? Padding(
                                      padding: const EdgeInsets.only(right: 12),
                                      child: SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: primaryColor),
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
                                  color: _idValidationMessage!.startsWith('✅')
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
                    // معلومات التواصل
                    _buildSection(
                      title: 'معلومات التواصل',
                      child: Column(
                        children: [
                          _buildTwoFieldsRow(
                            isWide: isWide,
                            first: _buildTextFormField(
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
                            second: _buildTextFormField(
                              controller: addressController,
                              label: 'العنوان *',
                              icon: Icons.location_on,
                              validator: _requiredValidator,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : savePatient,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2.5))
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
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildTwoFieldsRow(
      {required bool isWide, required Widget first, required Widget second}) {
    if (!isWide) {
      return Column(
        children: [
          first,
          const SizedBox(height: 10),
          second,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: first),
        const SizedBox(width: 12),
        Expanded(child: second),
      ],
    );
  }

  Widget _buildTextFormField({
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
            borderSide: BorderSide(color: Colors.grey.shade300)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: primaryColor, width: 2)),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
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
          prefixIcon: Icon(Icons.calendar_today, color: primaryColor),
          filled: true,
          fillColor: Colors.grey[50],
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade300)),
          contentPadding:
              const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
        ),
        child: Text(
          birthDate != null
              ? "${birthDate!.year}-${birthDate!.month.toString().padLeft(2, '0')}-${birthDate!.day.toString().padLeft(2, '0')}"
              : 'اختر التاريخ',
          style: TextStyle(
              color: birthDate == null ? Colors.grey[600] : Colors.black),
        ),
      ),
    );
  }

  Widget _buildGenderSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('الجنس *',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
                              ? Image.memory(imageBytes, fit: BoxFit.cover)
                              : Image.network(imageUrl!, fit: BoxFit.cover),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: ClipOval(
                              child: Material(
                                color: Colors.black45,
                                child: InkWell(
                                  onTap: () {
                                    onPreview();
                                  },
                                  child: const Padding(
                                    padding: EdgeInsets.all(6),
                                    child: Icon(Icons.remove_red_eye,
                                        size: 20, color: Colors.white),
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
                                style: TextStyle(color: primaryColor)),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(title,
            style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold)),
      ],
    );
  }

  bool _looksLikeHttpUrl(String value) {
    final trimmed = value.trim();
    return trimmed.startsWith('http://') || trimmed.startsWith('https://');
  }

  Future<String?> _uploadImageBytesToServer(
      Uint8List bytes, String prefix) async {
    try {
      final compressedImage = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: 800,
        minHeight: 800,
        quality: 70,
      );

      final fileName = '$prefix-${DateTime.now().millisecondsSinceEpoch}.jpg';
      final uploadedUrl = await uploadImageToServer(
        Uint8List.fromList(compressedImage),
        fileName: fileName,
      );
      if (uploadedUrl == null) {
        throw Exception('Server upload returned null');
      }
      return uploadedUrl;
    } catch (e) {
      debugPrint('Failed to upload image to server: $e');
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر رفع الصورة، حاول مرة أخرى')),
      );
      return null;
    }
  }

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

  void _previewImage(Uint8List? bytes, String? url) {
    if (bytes == null && (url == null || url.isEmpty)) return;
    final Widget content = bytes != null
        ? Image.memory(bytes, fit: BoxFit.contain)
        : Image.network(url!, fit: BoxFit.contain);
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: InteractiveViewer(child: content),
      ),
    );
  }
}
