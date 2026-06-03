// ignore_for_file: use_build_context_synchronously, deprecated_member_use

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dcs/providers/language_provider.dart';
import 'package:dcs/services/upload_image_to_server.dart';
import 'secretary_sidebar.dart';
import '../Admin/admin_sidebar.dart';
import 'package:dcs/config/api_config.dart';
import 'package:dcs/utils/friendly_error.dart';

class PatientAttachmentsPage extends StatefulWidget {
  final String userRole;
  const PatientAttachmentsPage({super.key, required this.userRole});

  @override
  State<PatientAttachmentsPage> createState() => _PatientAttachmentsPageState();
}

class _PatientAttachmentsPageState extends State<PatientAttachmentsPage> {
  final Color primaryColor = const Color(0xFF2A7A94);
  final Color accentColor = const Color(0xFF4AB8D8);

  // ── Search state ──────────────────────────────────────────────────
  List<Map<String, dynamic>> _patients = [];
  Map<String, dynamic>? _selectedPatient;
  List<Map<String, dynamic>> _attachments = [];
  
  // ── Loading & Error state ─────────────────────────────────────────
  bool _isSearching = false;
  bool _isLoadingAttachments = false;
  bool _isUploading = false;
  String? _errorMessage;

  // ── Pagination ────────────────────────────────────────────────────
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalCount = 0;
  static const int _pageLimit = 10;

  // ── Search & file selection ───────────────────────────────────────
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _debounce;
  XFile? _selectedFile;
  final ImagePicker _picker = ImagePicker();

  // ── Sidebar data ──────────────────────────────────────────────────
  String _userName = '';
  String _userImageUrl = '';

  final Map<String, Map<String, String>> _translations = {
    'patient_attachments': {'ar': 'مرفقات المريض', 'en': 'Patient Attachments'},
    'search_patient': {'ar': 'البحث عن المريض...', 'en': 'Search patient...'},
    'search': {'ar': 'بحث', 'en': 'Search'},
    'patient_info': {'ar': 'معلومات المريض', 'en': 'Patient Info'},
    'name': {'ar': 'الاسم', 'en': 'Name'},
    'id_number': {'ar': 'رقم الهوية', 'en': 'ID Number'},
    'phone': {'ar': 'الهاتف', 'en': 'Phone'},
    'attachments': {'ar': 'المرفقات', 'en': 'Attachments'},
    'no_patient_selected': {'ar': 'لم يتم اختيار مريض', 'en': 'No patient selected'},
    'no_attachments': {'ar': 'لا توجد مرفقات', 'en': 'No attachments found'},
    'file_name': {'ar': 'اسم الملف', 'en': 'File Name'},
    'uploaded_at': {'ar': 'تاريخ الرفع', 'en': 'Uploaded At'},
    'uploaded_by': {'ar': 'رفع بواسطة', 'en': 'Uploaded By'},
    'delete': {'ar': 'حذف', 'en': 'Delete'},
    'download': {'ar': 'تحميل', 'en': 'Download'},
    'add_attachment': {'ar': 'إضافة مرفق', 'en': 'Add Attachment'},
    'upload': {'ar': 'رفع', 'en': 'Upload'},
    'cancel': {'ar': 'إلغاء', 'en': 'Cancel'},
    'choose_file': {'ar': 'اختر ملف', 'en': 'Choose File'},
    'from_gallery': {'ar': 'من الصور', 'en': 'From Gallery'},
    'from_camera': {'ar': 'من الكاميرا', 'en': 'From Camera'},
    'no_file_selected': {'ar': 'لم يتم اختيار ملف', 'en': 'No file selected'},
    'file_selected': {'ar': 'تم اختيار الملف', 'en': 'File selected'},
    'uploading': {'ar': 'جاري الرفع...', 'en': 'Uploading...'},
    'upload_success': {'ar': 'تم رفع المرفق بنجاح', 'en': 'Attachment uploaded successfully'},
    'upload_error': {'ar': 'خطأ في رفع المرفق', 'en': 'Error uploading attachment'},
    'delete_confirm': {'ar': 'هل تريد حذف هذا المرفق؟', 'en': 'Delete this attachment?'},
    'delete_success': {'ar': 'تم حذف المرفق بنجاح', 'en': 'Attachment deleted successfully'},
    'delete_error': {'ar': 'خطأ في حذف المرفق', 'en': 'Error deleting attachment'},
    'no_patients_found': {'ar': 'لم يتم العثور على مرضى', 'en': 'No patients found'},
    'error_loading': {'ar': 'خطأ في تحميل البيانات', 'en': 'Error loading data'},
    'retry': {'ar': 'إعادة المحاولة', 'en': 'Retry'},
    'secretary': {'ar': 'سكرتير', 'en': 'Secretary'},
    'page': {'ar': 'صفحة', 'en': 'Page'},
    'of': {'ar': 'من', 'en': 'of'},
    'previous': {'ar': 'السابق', 'en': 'Previous'},
    'next': {'ar': 'التالي', 'en': 'Next'},
    'close': {'ar': 'إغلاق', 'en': 'Close'},
    'admin': {'ar': 'مدير', 'en': 'Admin'},
  };

  @override
  void initState() {
    super.initState();
    _loadSecretaryData();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), () {
      _currentPage = 1;
      _searchPatients();
    });
  }

  Future<void> _loadSecretaryData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userDataJson = prefs.getString('userData');
      if (userDataJson != null) {
        final userData = json.decode(userDataJson);
        setState(() {
          _userName = _extractName(userData);
          _userImageUrl = userData['IMAGE']?.toString().trim() ?? '';
        });
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
    }
  }

  String _extractName(Map<String, dynamic> userData) {
    final parts = [
      userData['FIRSTNAME'],
      userData['FATHERNAME'],
      userData['GRANDFATHERNAME'],
      userData['FAMILYNAME'],
    ].where((p) => p != null && p.toString().isNotEmpty).map((p) => p.toString());
    return parts.join(' ').isNotEmpty ? parts.join(' ') : _translate(context, 'secretary');
  }

  Future<void> _searchPatients() async {
    if (_searchController.text.trim().isEmpty) {
      setState(() => _patients = []);
      return;
    }

    setState(() {
      _isSearching = true;
      _errorMessage = null;
    });

    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/API/search-patients-with-attachments').replace(
        queryParameters: {
          'search': _searchController.text.trim(),
          'limit': _pageLimit.toString(),
          'offset': ((_currentPage - 1) * _pageLimit).toString(),
        },
      );

      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _patients = List<Map<String, dynamic>>.from(data['data'] ?? []);
          _totalPages = data['pagination']['totalPages'] ?? 1;
          _totalCount = data['pagination']['totalCount'] ?? 0;
          _selectedPatient = null;
          _attachments = [];
        });
      } else {
        setState(() {
          _errorMessage = friendlyErrorMessage(
            defaultMessage: 'Error searching patients',
            error: response.body,
          );
          _patients = [];
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Connection error: $e';
        _patients = [];
      });
    } finally {
      setState(() => _isSearching = false);
    }
  }

  Future<void> _loadAttachments(String patientId) async {
    setState(() {
      _isLoadingAttachments = true;
      _errorMessage = null;
    });

    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/API/patient-attachments/$patientId');
      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _attachments = List<Map<String, dynamic>>.from(data['data'] ?? []);
        });
      } else {
        setState(() {
          _errorMessage = friendlyErrorMessage(
            defaultMessage: 'Error loading attachments',
            error: response.body,
          );
          _attachments = [];
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Connection error: $e';
        _attachments = [];
      });
    } finally {
      setState(() => _isLoadingAttachments = false);
    }
  }

  Future<void> _pickFile(bool fromGallery) async {
    try {
      XFile? file;
      if (fromGallery) {
        file = await _picker.pickImage(source: ImageSource.gallery);
      } else {
        file = await _picker.pickImage(source: ImageSource.camera);
      }

      if (file != null) {
        setState(() => _selectedFile = file);
        _showUploadDialog();
      }
    } catch (e) {
      _showErrorSnackBar('Error picking file: $e');
    }
  }

  Future<void> _uploadAttachment() async {
    if (_selectedFile == null || _selectedPatient == null) {
      _showErrorSnackBar(_translate(context, 'no_file_selected'));
      return;
    }

    setState(() => _isUploading = true);

    try {
      final patientId = _selectedPatient!['PATIENT_UID'].toString();
      final fileName = _selectedFile!.name;
      final fileBytes = await _selectedFile!.readAsBytes();
      
      debugPrint('📤 Step 1: Uploading image to /API/upload');
      debugPrint('  - fileName: $fileName');
      debugPrint('  - fileSize: ${fileBytes.length} bytes');

      // ════ STEP 1: Upload image to /API/upload ════
      final imageUrl = await uploadImageToServer(
        fileBytes,
        fileName: fileName,
      );

      if ((imageUrl ?? '').isEmpty) {
        throw Exception('Failed to upload image');
      }

      debugPrint('📥 Step 1 Success: Image URL = $imageUrl');
      debugPrint('📤 Step 2: Creating attachment with fileUrl');

      // ════ STEP 2: Create attachment metadata ════
      final attachmentPayload = jsonEncode({
        'patientId': patientId,
        'fileName': fileName,
        'fileUrl': imageUrl,
      });

      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/API/patient-attachments'),
        headers: {'Content-Type': 'application/json'},
        body: attachmentPayload,
      );

      debugPrint('📥 Step 2 Response status: ${response.statusCode}');
      debugPrint('📥 Step 2 Response body: ${response.body}');

      if (response.statusCode == 201 || response.statusCode == 200) {
        _showSuccessSnackBar(_translate(context, 'upload_success'));
        _selectedFile = null;
        if (mounted) Navigator.pop(context);
        await _loadAttachments(patientId);
      } else if (response.statusCode == 401) {
        _showErrorSnackBar('Session expired. Please log in again.');
      } else {
        final errorMsg = friendlyErrorMessage(
          defaultMessage: 'Error creating attachment',
          error: response.body,
        );
        _showErrorSnackBar(errorMsg);
      }
    } catch (e) {
      _showErrorSnackBar(_translate(context, 'upload_error'));
      debugPrint('❌ Upload error: $e');
    } finally {
      setState(() => _isUploading = false);
    }
  }

  Future<void> _deleteAttachment(String attachmentId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_translate(context, 'delete')),
        content: Text(_translate(context, 'delete_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_translate(context, 'cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_translate(context, 'delete'), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/API/patient-attachments/$attachmentId');
      final response = await http.delete(uri);

      if (response.statusCode == 200) {
        _showSuccessSnackBar(_translate(context, 'delete_success'));
        if (_selectedPatient != null) {
          await _loadAttachments(_selectedPatient!['PATIENT_UID'].toString());
        }
      } else {
        _showErrorSnackBar(friendlyErrorMessage(
          defaultMessage: 'Error deleting attachment',
          error: response.body,
        ));
      }
    } catch (e) {
      _showErrorSnackBar(_translate(context, 'delete_error'));
    }
  }

  void _showUploadDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_translate(context, 'add_attachment')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_selectedFile != null)
              Text(
                _selectedFile!.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            const SizedBox(height: 20),
            Text(_translate(context, 'uploading')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _isUploading ? null : () => Navigator.pop(context),
            child: Text(_translate(context, 'cancel')),
          ),
          ElevatedButton(
            onPressed: _isUploading ? null : _uploadAttachment,
            style: ElevatedButton.styleFrom(backgroundColor: primaryColor),
            child: _isUploading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_translate(context, 'upload')),
          ),
        ],
      ),
    );
  }

  /// Build a network image with loading and error handling
  Widget _buildNetworkImage(String url, {bool showErrorUrl = false}) {
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      headers: const {'Accept': 'image/*'},
      loadingBuilder: (_, child, p) => p == null
          ? child
          : Center(
              child: CircularProgressIndicator(
                value: p.expectedTotalBytes != null
                    ? p.cumulativeBytesLoaded / p.expectedTotalBytes!
                    : null,
              ),
            ),
      errorBuilder: (_, __, ___) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 30, color: Colors.red[300]),
            const SizedBox(height: 4),
            Text(
              'Load Failed',
              style: TextStyle(fontSize: 10, color: Colors.red[400]),
            ),
            if (showErrorUrl) ...[
              const SizedBox(height: 4),
              Text(
                url.length > 40 ? '${url.substring(0, 40)}…' : url,
                style: const TextStyle(fontSize: 8, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Show image in a full-screen viewer (like examination page)
  void _showImageDialog(BuildContext context, String imageUrl, String title) {
    if (imageUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No image available')),
      );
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

  /// Check if URL is valid image URL
  bool _isValidImageUrl(dynamic url) {
    if (url == null) return false;
    final str = url.toString().trim();
    if (str.isEmpty) return false;
    return str.startsWith('http://') || str.startsWith('https://');
  }

  String _translate(BuildContext context, String key) {
    final lang = Provider.of<LanguageProvider>(context, listen: false).currentLocale.languageCode;
    return _translations[key]?[lang] ?? _translations[key]?['en'] ?? key;
  }

  bool _isArabic(BuildContext context) {
    return Provider.of<LanguageProvider>(context, listen: false).currentLocale.languageCode == 'ar';
  }

  void _showErrorSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red, duration: const Duration(seconds: 3)),
    );
  }

  void _showSuccessSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.green, duration: const Duration(seconds: 2)),
    );
  }

  void _goToPage(int page) {
    if (page < 1 || page > _totalPages) return;
    setState(() => _currentPage = page);
    _searchPatients();
  }

  String _formatDate(dynamic date) {
    if (date == null) return '';
    try {
      return date.toString().split('T')[0];
    } catch (_) {
      return date.toString();
    }
  }

  String _getFullName(Map<String, dynamic> patient) {
    return [
      patient['FIRSTNAME']?.toString().trim() ?? '',
      patient['FATHERNAME']?.toString().trim() ?? '',
      patient['GRANDFATHERNAME']?.toString().trim() ?? '',
      patient['FAMILYNAME']?.toString().trim() ?? '',
    ].where((s) => s.isNotEmpty).join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic(context);

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: WillPopScope(
        onWillPop: () async {
          ScaffoldMessenger.of(context).clearMaterialBanners();
          return true;
        },
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: primaryColor,
            title: Text(
              _translate(context, 'patient_attachments'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            centerTitle: true,
            leading: Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.menu, color: Colors.white),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
          ),
          drawer: widget.userRole == 'admin'
              ? AdminSidebar(
                  primaryColor: primaryColor,
                  accentColor: accentColor,
                  userName: _userName.isNotEmpty ? _userName : _translate(context, 'admin'),
                  userImageUrl: _userImageUrl,
                  onLogout: () {},
                  parentContext: context,
                  collapsed: false,
                  translate: (ctx, key) => _translate(context, key),
                  userRole: 'admin',
                )
              : SecretarySidebar(
                  primaryColor: primaryColor,
                  accentColor: accentColor,
                  userName: _userName.isNotEmpty ? _userName : _translate(context, 'secretary'),
                  userImageUrl: _userImageUrl,
                  onLogout: () {},
                  parentContext: context,
                  collapsed: false,
                  translate: (ctx, key) => _translate(context, key),
                  pendingAccountsCount: 0,
                  userRole: 'secretary',
                ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Search Section ────────────────────────────────────
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _translate(context, 'search_patient'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          decoration: InputDecoration(
                            hintText: _translate(context, 'search_patient'),
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _isSearching ? const CircularProgressIndicator() : null,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        if (_errorMessage != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(color: Colors.red, fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // ── Patients List ─────────────────────────────────────
                if (_patients.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_translate(context, 'search')} ($_totalCount)',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _patients.length,
                        itemBuilder: (context, index) {
                          final patient = _patients[index];
                          final isSelected = _selectedPatient?['PATIENT_UID'] == patient['PATIENT_UID'];

                          return Card(
                            elevation: isSelected ? 4 : 1,
                            color: isSelected ? accentColor.withOpacity(0.1) : Colors.white,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            child: ListTile(
                              onTap: () {
                                setState(() => _selectedPatient = patient);
                                _loadAttachments(patient['PATIENT_UID'].toString());
                              },
                              title: Text(
                                _getFullName(patient),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${_translate(context, 'id_number')}: ${patient['IDNUMBER'] ?? 'N/A'}'),
                                  Text('${_translate(context, 'phone')}: ${patient['PHONE'] ?? 'N/A'}'),
                                ],
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.attachment, size: 20),
                                  Text(
                                    '${patient['ATTACHMENT_COUNT'] ?? 0}',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      if (_totalPages > 1)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (_currentPage > 1)
                                ElevatedButton(
                                  onPressed: () => _goToPage(_currentPage - 1),
                                  child: Text(_translate(context, 'previous')),
                                ),
                              const SizedBox(width: 8),
                              Text('${_translate(context, 'page')} $_currentPage ${_translate(context, 'of')} $_totalPages'),
                              const SizedBox(width: 8),
                              if (_currentPage < _totalPages)
                                ElevatedButton(
                                  onPressed: () => _goToPage(_currentPage + 1),
                                  child: Text(_translate(context, 'next')),
                                ),
                            ],
                          ),
                        ),
                    ],
                  )
                else if (_searchController.text.isNotEmpty && !_isSearching)
                  Center(
                    child: Text(
                      _translate(context, 'no_patients_found'),
                      style: const TextStyle(color: Colors.grey, fontSize: 16),
                    ),
                  )
                else if (_searchController.text.isEmpty)
                  Center(
                    child: Text(
                      _translate(context, 'search_patient'),
                      style: const TextStyle(color: Colors.grey, fontSize: 16),
                    ),
                  ),

                const SizedBox(height: 20),

                // ── Selected Patient Attachments ──────────────────────
                if (_selectedPatient != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        color: Colors.blue.withOpacity(0.05),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _translate(context, 'patient_info'),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '${_translate(context, 'name')}: ${_getFullName(_selectedPatient!)}',
                              ),
                              Text(
                                '${_translate(context, 'id_number')}: ${_selectedPatient!['IDNUMBER'] ?? 'N/A'}',
                              ),
                              Text(
                                '${_translate(context, 'phone')}: ${_selectedPatient!['PHONE'] ?? 'N/A'}',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _translate(context, 'attachments'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          ElevatedButton.icon(
                            onPressed: () => showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: Text(_translate(context, 'choose_file')),
                                content: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ListTile(
                                      leading: const Icon(Icons.image),
                                      title: Text(_translate(context, 'from_gallery')),
                                      onTap: () {
                                        Navigator.pop(context);
                                        _pickFile(true);
                                      },
                                    ),
                                    ListTile(
                                      leading: const Icon(Icons.camera_alt),
                                      title: Text(_translate(context, 'from_camera')),
                                      onTap: () {
                                        Navigator.pop(context);
                                        _pickFile(false);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.add),
                            label: Text(_translate(context, 'add_attachment')),
                            style: ElevatedButton.styleFrom(backgroundColor: primaryColor),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_isLoadingAttachments)
                        const Center(child: CircularProgressIndicator())
                      else if (_attachments.isEmpty)
                        Center(
                          child: Text(
                            _translate(context, 'no_attachments'),
                            style: const TextStyle(color: Colors.grey),
                          ),
                        )
                      else
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _attachments.length,
                          itemBuilder: (context, index) {
                            final attachment = _attachments[index];
                            final fileUrl = attachment['FILE_URL']?.toString() ?? '';
                            final isValidImage = _isValidImageUrl(fileUrl);

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Image thumbnail (clickable if valid URL)
                                  if (isValidImage)
                                    GestureDetector(
                                      onTap: () => _showImageDialog(
                                        context,
                                        fileUrl,
                                        attachment['FILE_NAME']?.toString() ?? 'Attachment',
                                      ),
                                      child: Container(
                                        width: double.infinity,
                                        height: 200,
                                        decoration: BoxDecoration(
                                          color: Colors.grey[200],
                                          borderRadius: const BorderRadius.only(
                                            topLeft: Radius.circular(8),
                                            topRight: Radius.circular(8),
                                          ),
                                        ),
                                        child: ClipRRect(
                                          borderRadius: const BorderRadius.only(
                                            topLeft: Radius.circular(8),
                                            topRight: Radius.circular(8),
                                          ),
                                          child: Stack(
                                            children: [
                                              _buildNetworkImage(fileUrl),
                                              Positioned(
                                                bottom: 8,
                                                right: 8,
                                                child: Container(
                                                  padding: const EdgeInsets.all(4),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black54,
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: const Icon(
                                                    Icons.zoom_in,
                                                    color: Colors.white,
                                                    size: 20,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  // Metadata
                                  ListTile(
                                    leading: const Icon(Icons.attach_file, color: Colors.blue),
                                    title: Text(
                                      attachment['FILE_NAME']?.toString() ?? 'Unnamed',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _formatDate(attachment['UPLOADED_AT']),
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        if (attachment['UPLOADED_BY'] != null)
                                          Text(
                                            'By: ${attachment['UPLOADED_BY']}',
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                      ],
                                    ),
                                    trailing: PopupMenuButton(
                                      itemBuilder: (context) => [
                                        PopupMenuItem(
                                          child: Text(_translate(context, 'delete')),
                                          onTap: () => _deleteAttachment(
                                            attachment['ATTACHMENT_ID'].toString(),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                    ],
                  )
                else if (_searchController.text.isNotEmpty && !_isSearching)
                  const SizedBox.shrink()
                else
                  Center(
                    child: Text(
                      _translate(context, 'no_patient_selected'),
                      style: const TextStyle(color: Colors.grey, fontSize: 16),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(color: color, fontSize: 9),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
