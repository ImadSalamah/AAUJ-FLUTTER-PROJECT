// ignore_for_file: use_build_context_synchronously, empty_catches, deprecated_member_use

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/language_provider.dart';
import '../../providers/secretary_provider.dart';
import '../Secretry/secretary_sidebar.dart';
import '../Admin/admin_sidebar.dart';
import 'package:dcs/config/api_config.dart';
import 'edit_patient_page.dart';

class PatientFilesPage extends StatefulWidget {
  final String userRole;
  const PatientFilesPage({super.key, required this.userRole});

  @override
  State<PatientFilesPage> createState() => _PatientFilesPageState();
}

class _PatientFilesPageState extends State<PatientFilesPage> {
  final Color primaryColor = const Color(0xFF2A7A94);
  final Color accentColor  = const Color(0xFF4AB8D8);

  // ── Pagination state ──────────────────────────────────────────────
  List<Map<String, dynamic>> _patients     = [];
  bool   _isLoading   = true;
  int    _currentPage = 1;
  int    _totalPages  = 1;
  int    _totalCount  = 0;
  static const int _pageLimit = 20;

  // ── Search & filter ───────────────────────────────────────────────
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer?  _debounce;
  String  _selectedStatusFilter = 'all';

  // ── Sidebar data ──────────────────────────────────────────────────
  String _adminName     = '';
  String _adminImageUrl = '';

  final Map<String, Map<String, String>> _translations = {
    'patient_files':        {'ar': 'ملفات المرضى',                    'en': 'Patient Files'},
    'all_patients':         {'ar': 'مريض',                            'en': 'Patient(s)'},
    'name':                 {'ar': 'الاسم',                           'en': 'Name'},
    'phone':                {'ar': 'الهاتف',                          'en': 'Phone'},
    'id_number':            {'ar': 'رقم الهوية',                      'en': 'ID Number'},
    'medical_record':       {'ar': 'رقم الملف الطبي',                 'en': 'Medical Record'},
    'view_details':         {'ar': 'عرض التفاصيل',                    'en': 'View Details'},
    'no_patients':          {'ar': 'لا يوجد مرضى',                    'en': 'No patients found'},
    'error_loading':        {'ar': 'خطأ في تحميل البيانات',            'en': 'Error loading data'},
    'retry':                {'ar': 'إعادة المحاولة',                   'en': 'Retry'},
    'search_hint':          {'ar': 'ابحث بالاسم أو رقم الهوية...',    'en': 'Search by name or ID...'},
    'id_image':             {'ar': 'صورة الهوية',                     'en': 'ID Image'},
    'iqrar_image':          {'ar': 'صورة الإقرار',                    'en': 'IQRAR Image'},
    'patient_details':      {'ar': 'تفاصيل المريض',                   'en': 'Patient Details'},
    'edit_patient':         {'ar': 'تعديل بيانات المريض',              'en': 'Edit Patient'},
    'add_to_waiting_list':  {'ar': 'إضافة إلى قائمة الانتظار',        'en': 'Add to Waiting List'},
    'select_date':          {'ar': 'اختر التاريخ',                    'en': 'Select Date'},
    'add_notes':            {'ar': 'إضافة ملاحظات',                   'en': 'Add Notes'},
    'add':                  {'ar': 'إضافة',                           'en': 'Add'},
    'cancel':               {'ar': 'إلغاء',                           'en': 'Cancel'},
    'added_to_waiting':     {'ar': 'تمت الإضافة إلى قائمة الانتظار',  'en': 'Added to waiting list'},
    'close':                {'ar': 'إغلاق',                           'en': 'Close'},
    'already_in_waiting':   {'ar': 'المريض موجود في قائمة الانتظار بالفعل', 'en': 'Patient already in waiting list'},
    'gender':               {'ar': 'الجنس',                           'en': 'Gender'},
    'address':              {'ar': 'العنوان',                         'en': 'Address'},
    'status':               {'ar': 'الحالة',                          'en': 'Status'},
    'birth_date':           {'ar': 'تاريخ الميلاد',                   'en': 'Birth Date'},
    'filter_all':           {'ar': 'الكل',                            'en': 'All'},
    'filter_examined':      {'ar': 'مفحوص',                           'en': 'Examined'},
    'filter_not_examined':  {'ar': 'غير مفحوص',                       'en': 'Not Examined'},
    'delete_patient':       {'ar': 'حذف المريض',                      'en': 'Delete Patient'},
    'delete_patient_confirm':{'ar': 'هل تريد حذف هذا المريض بشكل نهائي من النظام؟', 'en': 'Permanently delete this patient from the system?'},
    'warning':              {'ar': 'تحذير',                           'en': 'Warning'},
    'this_action_cannot_be_undone': {'ar': 'هذا الإجراء لا يمكن التراجع عنه', 'en': 'This action cannot be undone'},
    'delete':               {'ar': 'حذف',                             'en': 'Delete'},
    'patient_deleted_successfully': {'ar': 'تم حذف المريض بنجاح',    'en': 'Patient deleted successfully'},
    'error_deleting_patient':{'ar': 'خطأ في حذف المريض',              'en': 'Error deleting patient'},
    'page':                 {'ar': 'صفحة',                            'en': 'Page'},
    'of':                   {'ar': 'من',                              'en': 'of'},
    'previous':             {'ar': 'السابق',                          'en': 'Previous'},
    'next':                 {'ar': 'التالي',                          'en': 'Next'},
  };

  // ── Lifecycle ─────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _fetchPatients();
    _searchController.addListener(_onSearchChanged);
    if (widget.userRole == 'secretary') {
      _loadSecretaryDataToProvider();
    } else if (widget.userRole == 'admin') {
      _loadAdminData();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  // ── Search debounce ───────────────────────────────────────────────
  void _onSearchChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), () {
      final cursorPos = _searchController.selection;
      setState(() => _currentPage = 1);
      _fetchPatients();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_searchFocusNode.canRequestFocus) {
          _searchFocusNode.requestFocus();
          _searchController.selection = cursorPos;
        }
      });
    });
  }

  // ── Core fetch ────────────────────────────────────────────────────
  Future<void> _fetchPatients({bool showLoader = true}) async {
    if (showLoader) setState(() => _isLoading = true);

    final search = _searchController.text.trim();
    final uri = Uri.parse('${ApiConfig.baseUrl}/API/all-patients').replace(
      queryParameters: {
        'page':   '$_currentPage',
        'limit':  '$_pageLimit',
        if (search.isNotEmpty) 'search': search,
        'status': _selectedStatusFilter,
      },
    );

    try {
      final response = await http.get(uri);
      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        final List<dynamic> rawList = body['data'] ?? [];
        final pagination = body['pagination'] ?? {};

        final patients = rawList
            .whereType<Map>()
            .map((r) => _normalizePatient(Map<String, dynamic>.from(r)))
            .toList();

        setState(() {
          _patients    = patients;
          _totalPages  = pagination['totalPages']  ?? 1;
          _totalCount  = pagination['totalCount']  ?? patients.length;
          _isLoading   = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint('❌ Error fetching patients: $e');
      setState(() => _isLoading = false);
    }
  }

  // ── Pagination actions ────────────────────────────────────────────
  void _goToPage(int page) {
    if (page < 1 || page > _totalPages) return;
    setState(() => _currentPage = page);
    _fetchPatients();
  }

  // ── Normalize ─────────────────────────────────────────────────────
  Map<String, dynamic> _normalizePatient(Map<String, dynamic> raw) {
    String pick(List<String> keys) {
      for (final k in keys) {
        final v = raw[k];
        if (v != null) {
          final s = v.toString().trim();
          if (s.isNotEmpty && s != 'null') return s;
        }
      }
      return '';
    }

    return {
      'id':             pick(['id', 'PATIENT_UID', 'patient_uid']),
      'PATIENT_UID':    pick(['PATIENT_UID', 'patient_uid', 'id']),
      'patient_uid':    pick(['patient_uid', 'PATIENT_UID', 'id']),
      'firstName':      pick(['FIRSTNAME',  'firstName']),
      'fatherName':     pick(['FATHERNAME', 'fatherName']),
      'grandfatherName':pick(['GRANDFATHERNAME', 'grandfatherName']),
      'familyName':     pick(['FAMILYNAME', 'familyName']),
      'idNumber':       pick(['IDNUMBER',   'idNumber']),
      'IDNUMBER':       pick(['IDNUMBER',   'idNumber']),
      'birthDate':      raw['BIRTHDATE']  ?? raw['birthDate'],
      'gender':         pick(['GENDER',    'gender']),
      'address':        pick(['ADDRESS',   'address']),
      'phone':          pick(['PHONE',     'phone']),
      'medicalRecordNo':pick(['MEDICAL_RECORD_NO', 'medicalRecordNo']),
      'status':         pick(['STATUS',    'status']),
      'createdAt':      raw['CREATEDAT']  ?? raw['createdAt'],
      'iqrar':          pick(['IQRAR',     'iqrar']),
      'image':          pick(['IMAGE',     'image']),
      'idImage':        pick(['IDIMAGE',   'idImage']),
      'approvedDate':   raw['APPROVED_DATE']  ?? raw['approvedDate'],
      'approvedBy':     pick(['APPROVED_BY',   'approvedBy']),
      'declarationApprovalStatus': pick(['DECLARATION_APPROVAL_STATUS', 'declarationApprovalStatus']),
      'ADDED_BY_NAME':         pick(['ADDED_BY_NAME', 'addedByName']),
      'LAST_APPOINTMENT_DATE': raw['LAST_APPOINTMENT_DATE'] ?? raw['lastAppointmentDate'],
    };
  }

  // ── Filter button pressed ─────────────────────────────────────────
  void _onFilterChanged(String filter) {
    setState(() {
      _selectedStatusFilter = filter;
      _currentPage = 1;
    });
    _fetchPatients();
  }

  // ── Helpers ───────────────────────────────────────────────────────
  String? _resolvePatientUid(Map<String, dynamic> patient) {
    final candidate = patient['PATIENT_UID'] ?? patient['patient_uid'] ?? patient['id'];
    if (candidate == null) return null;
    final t = candidate.toString().trim();
    return t.isEmpty ? null : t;
  }

  String _getFullName(Map<String, dynamic> patient) {
    return [
      patient['firstName']?.toString().trim() ?? '',
      patient['fatherName']?.toString().trim() ?? '',
      patient['grandfatherName']?.toString().trim() ?? '',
      patient['familyName']?.toString().trim() ?? '',
    ].where((s) => s.isNotEmpty).join(' ');
  }

  String _translate(BuildContext context, String key) {
    final lang = Provider.of<LanguageProvider>(context, listen: false)
        .currentLocale
        .languageCode;
    return _translations[key]?[lang] ?? _translations[key]?['en'] ?? key;
  }

  String _formatDate(dynamic date) {
    if (date == null) return '';
    try { return date.toString().split('T')[0]; } catch (_) { return date.toString(); }
  }

  // ── Snack bars ────────────────────────────────────────────────────
  void _showErrorSnackBar(String msg) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red, duration: const Duration(seconds: 3)));

  void _showSuccessSnackBar(String msg) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.green, duration: const Duration(seconds: 2)));

  // ── Sidebar loaders ───────────────────────────────────────────────
  Future<void> _loadAdminData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        _adminName     = prefs.getString('userName')     ?? '';
        _adminImageUrl = prefs.getString('userImageUrl') ?? '';
      });
    } catch (_) {}
  }

  Future<void> _loadSecretaryDataToProvider() async {
    try {
      final prefs    = await SharedPreferences.getInstance();
      final token    = prefs.getString('token') ?? '';
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/API/secretary/profile'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          Provider.of<SecretaryProvider>(context, listen: false).setSecretaryData(data);
        }
      }
    } catch (_) {}
  }

  // ✅ إصلاح: الـ endpoint الصحيح هو /waitingList مش /API/waiting-list
  Future<bool> _isPatientAlreadyInWaitingList(String patientUid) async {
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/API/waitingList'),
      );
      if (response.statusCode == 200) {
        final body = json.decode(response.body);
        // الـ backend يرجع { success, count, data: [...] }
        final List<dynamic> waitingList = body['data'] ?? [];
        return waitingList.any((item) =>
            item['PATIENT_UID']?.toString() == patientUid ||
            item['patientUid']?.toString() == patientUid);
      }
    } catch (_) {}
    return false;
  }

  // ── Apply local edit after EditPatientPage returns ────────────────
  void _applyUpdatedPatient(Map<String, dynamic> updated) {
    final uid = _resolvePatientUid(updated);
    if (uid == null) return;
    setState(() {
      final idx = _patients.indexWhere((p) => _resolvePatientUid(p) == uid);
      if (idx != -1) _patients[idx] = {..._patients[idx], ...updated};
    });
  }

  // ── Delete ────────────────────────────────────────────────────────
  Future<void> _deletePatientCompletely(Map<String, dynamic> patient) async {
    final uid = _resolvePatientUid(patient);
    if (uid == null) { _showErrorSnackBar('Patient ID not found'); return; }
    try {
      final response = await http.delete(
        Uri.parse('${ApiConfig.baseUrl}/API/patients/complete/$uid'),
      );
      if (response.statusCode == 200) {
        _showSuccessSnackBar(_translate(context, 'patient_deleted_successfully'));
        setState(() => _patients.removeWhere((p) => _resolvePatientUid(p) == uid));
        _totalCount = (_totalCount - 1).clamp(0, 999999);
      } else {
        final err = json.decode(response.body);
        _showErrorSnackBar(err['message'] ?? _translate(context, 'error_deleting_patient'));
      }
    } catch (e) {
      _showErrorSnackBar('${_translate(context, 'error_deleting_patient')}: $e');
    }
  }

  // ── Waiting list ──────────────────────────────────────────────────
  Future<void> _addToWaitingList(Map<String, dynamic> patient) async {
    final patientUid = _resolvePatientUid(patient);
    if (patientUid != null) {
      final already = await _isPatientAlreadyInWaitingList(patientUid);
      if (already) { _showErrorSnackBar(_translate(context, 'already_in_waiting')); return; }
    }

    DateTime? selectedDate = DateTime.now();
    String notes = '';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(_translate(context, 'add_to_waiting_list'),
              style: TextStyle(color: primaryColor)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_getFullName(patient),
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: primaryColor)),
              const SizedBox(height: 16),
              Text(_translate(context, 'select_date')),
              const SizedBox(height: 8),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate!,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) setS(() => selectedDate = picked);
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: primaryColor),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(children: [
                    Icon(Icons.calendar_today, color: primaryColor, size: 18),
                    const SizedBox(width: 8),
                    Text(selectedDate != null
                        ? '${selectedDate!.year}-${selectedDate!.month.toString().padLeft(2,'0')}-${selectedDate!.day.toString().padLeft(2,'0')}'
                        : _translate(context, 'select_date')),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: InputDecoration(
                  labelText: _translate(context, 'add_notes'),
                  border: const OutlineInputBorder(),
                ),
                maxLines: 2,
                onChanged: (v) => notes = v,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_translate(context, 'cancel'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  final uid = _resolvePatientUid(patient);
                  if (uid == null) {
                    _showErrorSnackBar('❌ لم يتم العثور على رقم المريض');
                    return;
                  }

                  // ✅ إصلاح: الـ endpoint الصحيح + أسماء الحقول بـ UPPER_CASE كما يتوقعها الـ backend
                  final response = await http.post(
                    Uri.parse('${ApiConfig.baseUrl}/API/waitingList'),
                    headers: {'Content-Type': 'application/json'},
                    body: json.encode({
                      'PATIENT_UID':      uid,
                      'PATIENT_NAME':     _getFullName(patient),
                      'APPOINTMENT_DATE': selectedDate != null
                          ? '${selectedDate!.year}-${selectedDate!.month.toString().padLeft(2,'0')}-${selectedDate!.day.toString().padLeft(2,'0')}'
                          : '',
                      'PHONE':            patient['phone'] ?? '',
                      'NOTES':            notes,
                      'STATUS':           'WAITING',
                    }),
                  );

                  if (response.statusCode == 200 || response.statusCode == 201) {
                    _showSuccessSnackBar(_translate(context, 'added_to_waiting'));
                  } else {
                    final err = json.decode(response.body);
                    _showErrorSnackBar(err['message'] ?? 'Error: ${response.statusCode}');
                  }
                } catch (e) {
                  _showErrorSnackBar('Error: $e');
                }
              },
              child: Text(_translate(context, 'add')),
            ),
          ],
        ),
      ),
    );
  }

  // ── Dialogs ───────────────────────────────────────────────────────
  void _showIDImage(String url) {
    if (url.isEmpty || url == 'null') { _showErrorSnackBar('لا توجد صورة هوية'); return; }
    _showImageDialog(_translate(context, 'id_image'), url);
  }

  void _showIqrarImage(String url) {
    if (url.isEmpty || url == 'null') { _showErrorSnackBar('لا توجد صورة إقرار'); return; }
    _showImageDialog(_translate(context, 'iqrar_image'), url);
  }

  void _showImageDialog(String title, String url) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 300, height: 300,
          child: Image.network(url, fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.error, size: 50, color: Colors.red)),
            loadingBuilder: (_, child, progress) =>
                progress == null ? child : const Center(child: CircularProgressIndicator()),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_translate(context, 'close')))],
      ),
    );
  }

  void _showPatientDetails(Map<String, dynamic> patient) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_translate(context, 'patient_details'),
            style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('الاسم',           _getFullName(patient)),
              _buildDetailRow('رقم الهوية',       patient['idNumber']?.toString() ?? ''),
              _buildDetailRow('رقم الملف الطبي', patient['medicalRecordNo']?.toString() ?? ''),
              _buildDetailRow('الجنس',            patient['gender']?.toString() ?? ''),
              _buildDetailRow('الهاتف',           patient['phone']?.toString() ?? ''),
              _buildDetailRow('العنوان',          patient['address']?.toString() ?? ''),
              _buildDetailRow('الحالة',           patient['status']?.toString() ?? ''),
              if (patient['birthDate'] != null)
                _buildDetailRow('تاريخ الميلاد', _formatDate(patient['birthDate'])),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_translate(context, 'close')))],
      ),
    );
  }

  void _showDeletePatientDialog(Map<String, dynamic> patient) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning, color: Colors.red, size: 32),
        title: Text(_translate(context, 'warning'),
            style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_translate(context, 'delete_patient_confirm')),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red[50],
                border: Border.all(color: Colors.red[200]!),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(children: [
                Text(_translate(context, 'this_action_cannot_be_undone'),
                    style: TextStyle(color: Colors.red[700], fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(_getFullName(patient), style: const TextStyle(fontWeight: FontWeight.bold)),
              ]),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_translate(context, 'cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async { Navigator.pop(ctx); await _deletePatientCompletely(patient); },
            child: Text(_translate(context, 'delete')),
          ),
        ],
      ),
    );
  }

  // ── Popup menu ────────────────────────────────────────────────────
  Future<void> _handlePopupMenuSelection(String value, Map<String, dynamic> patient) async {
    switch (value) {
      case 'add_to_waiting': _addToWaitingList(patient); break;
      case 'view_details':   _showPatientDetails(patient); break;
      case 'view_id_image':  _showIDImage(patient['idImage'] ?? ''); break;
      case 'view_iqrar_image': _showIqrarImage(patient['iqrar'] ?? ''); break;
      case 'edit_patient':
        final updated = await Navigator.push<Map<String, dynamic>?>(
          context,
          MaterialPageRoute(builder: (_) => EditPatientPage(patient: patient)),
        );
        if (updated != null) _applyUpdatedPatient(updated);
        break;
      case 'delete_patient': _showDeletePatientDialog(patient); break;
    }
  }

  // ── Sidebar ───────────────────────────────────────────────────────
  Widget _buildSidebar(BuildContext context) {
    if (widget.userRole == 'secretary') {
      final sp = Provider.of<SecretaryProvider>(context);
      return SecretarySidebar(
        primaryColor: primaryColor, accentColor: accentColor,
        parentContext: context, translate: _translate,
        userRole: widget.userRole, userName: sp.fullName, userImageUrl: sp.imageUrl,
      );
    } else if (widget.userRole == 'admin') {
      return AdminSidebar(
        primaryColor: primaryColor, accentColor: accentColor,
        userName: _adminName.isNotEmpty ? _adminName : null,
        userImageUrl: _adminImageUrl.isNotEmpty ? _adminImageUrl : null,
        parentContext: context, translate: _translate, userRole: 'admin',
      );
    }
    return const SizedBox.shrink();
  }

  // ── Build ─────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_translate(context, 'patient_files'),
              style: const TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: primaryColor,
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => _fetchPatients(),
              tooltip: _translate(context, 'retry'),
            ),
          ],
        ),
        drawer: _buildSidebar(context),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    // ── Search ──────────────────────────────────────
                    TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      decoration: InputDecoration(
                        labelText: _translate(context, 'search_hint'),
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _currentPage = 1);
                                  _fetchPatients();
                                },
                              )
                            : null,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: Colors.grey[50],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // ── Status filters ──────────────────────────────
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        _buildFilterButton(context, 'all',          _translate(context, 'filter_all'),          Icons.people),
                        const SizedBox(width: 8),
                        _buildFilterButton(context, 'examined',     _translate(context, 'filter_examined'),     Icons.check_circle),
                        const SizedBox(width: 8),
                        _buildFilterButton(context, 'not_examined', _translate(context, 'filter_not_examined'), Icons.cancel),
                      ]),
                    ),
                    const SizedBox(height: 12),

                    // ── Count + page info ───────────────────────────
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$_totalCount ${_translate(context, 'all_patients')}',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: primaryColor),
                          ),
                          Text(
                            '${_translate(context, 'page')} $_currentPage ${_translate(context, 'of')} $_totalPages',
                            style: TextStyle(fontSize: 13, color: primaryColor),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // ── List ────────────────────────────────────────
                    Expanded(
                      child: _patients.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.people_outline, size: 64, color: Colors.grey[400]),
                                  const SizedBox(height: 16),
                                  Text(_translate(context, 'no_patients'),
                                      style: TextStyle(fontSize: 18, color: Colors.grey[600])),
                                  if (_searchController.text.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'لم يتم العثور على نتائج للبحث: "${_searchController.text}"',
                                      style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                          backgroundColor: primaryColor, foregroundColor: Colors.white),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _currentPage = 1);
                                        _fetchPatients();
                                      },
                                      child: const Text('مسح البحث'),
                                    ),
                                  ],
                                ],
                              ),
                            )
                          : ListView.builder(
                              itemCount: _patients.length,
                              itemBuilder: (_, i) => _buildPatientCard(_patients[i]),
                            ),
                    ),

                    // ── Pagination controls ─────────────────────────
                    if (_totalPages > 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              onPressed: _currentPage > 1 ? () => _goToPage(_currentPage - 1) : null,
                              icon: const Icon(Icons.chevron_right), // RTL
                              color: primaryColor,
                              disabledColor: Colors.grey[300],
                            ),
                            ..._buildPageNumbers(),
                            IconButton(
                              onPressed: _currentPage < _totalPages ? () => _goToPage(_currentPage + 1) : null,
                              icon: const Icon(Icons.chevron_left), // RTL
                              color: primaryColor,
                              disabledColor: Colors.grey[300],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  // ── Page number buttons ───────────────────────────────────────────
  List<Widget> _buildPageNumbers() {
    final pages = <Widget>[];
    int start = (_currentPage - 2).clamp(1, _totalPages);
    int end   = (start + 4).clamp(1, _totalPages);
    if (end - start < 4) start = (end - 4).clamp(1, _totalPages);

    if (start > 1) {
      pages.add(_pageBtn(1));
      if (start > 2) pages.add(const Text('...', style: TextStyle(fontSize: 16)));
    }

    for (int p = start; p <= end; p++) {
      pages.add(_pageBtn(p));
    }

    if (end < _totalPages) {
      if (end < _totalPages - 1) pages.add(const Text('...', style: TextStyle(fontSize: 16)));
      pages.add(_pageBtn(_totalPages));
    }

    return pages;
  }

  Widget _pageBtn(int page) {
    final isActive = page == _currentPage;
    return GestureDetector(
      onTap: () => _goToPage(page),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: isActive ? primaryColor : Colors.grey[300]!),
        ),
        child: Text(
          '$page',
          style: TextStyle(
            color: isActive ? Colors.white : Colors.black87,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  // ── Card ──────────────────────────────────────────────────────────
  Widget _buildPatientCard(Map<String, dynamic> patient) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_getFullName(patient),
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: primaryColor)),
                      if ((patient['medicalRecordNo'] ?? '').toString().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text('الملف الطبي: ${patient['medicalRecordNo']}',
                              style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) => _handlePopupMenuSelection(v, patient),
                  icon: Icon(Icons.more_vert, color: primaryColor),
                  itemBuilder: (_) => [
                    _popupItem('add_to_waiting', _translate(context, 'add_to_waiting_list'), Icons.access_time, Colors.orange),
                    const PopupMenuDivider(),
                    _popupItem('edit_patient',   _translate(context, 'edit_patient'),        Icons.edit,         Colors.blue),
                    const PopupMenuDivider(),
                    _popupItem('view_details',   _translate(context, 'view_details'),        Icons.info_outline, null),
                    _popupItem('view_id_image',  _translate(context, 'id_image'),            Icons.credit_card,  null),
                    _popupItem('view_iqrar_image',_translate(context, 'iqrar_image'),        Icons.description,  null),
                    if (widget.userRole == 'admin') ...[
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'delete_patient',
                        child: Row(children: [
                          const Icon(Icons.delete, size: 20, color: Colors.red),
                          const SizedBox(width: 8),
                          Text(_translate(context, 'delete_patient'),
                              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                        ]),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                if ((patient['idNumber'] ?? '').toString().isNotEmpty)
                  _buildInfoChip(Icons.credit_card, '${_translate(context, 'id_number')}: ${patient['idNumber']}'),
                if ((patient['phone'] ?? '').toString().isNotEmpty)
                  _buildInfoChip(Icons.phone, '${_translate(context, 'phone')}: ${patient['phone']}'),
                if ((patient['gender'] ?? '').toString().isNotEmpty)
                  _buildInfoChip(Icons.person, '${_translate(context, 'gender')}: ${patient['gender']}'),
                if ((patient['status'] ?? '').toString().isNotEmpty)
                  _buildInfoChip(Icons.circle, '${_translate(context, 'status')}: ${patient['status']}',
                      color: (patient['status'] ?? '').toString().toLowerCase() == 'examined' ? Colors.green : Colors.orange),
              ],
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _popupItem(String value, String label, IconData icon, Color? color) {
    return PopupMenuItem(
      value: value,
      child: Row(children: [
        Icon(icon, size: 20, color: color ?? primaryColor),
        const SizedBox(width: 8),
        Text(label),
      ]),
    );
  }

  Widget _buildInfoChip(IconData icon, String text, {Color? color}) {
    return Chip(
      avatar: Icon(icon, size: 16, color: color ?? primaryColor),
      label: Text(text, style: TextStyle(fontSize: 12, color: color ?? Colors.black87)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      backgroundColor: Colors.grey[50],
      side: BorderSide(color: Colors.grey[300]!),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontWeight: FontWeight.bold, color: primaryColor, fontSize: 14)),
          const SizedBox(height: 2),
          Text(value.isNotEmpty ? value : 'غير محدد', style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }

  Widget _buildFilterButton(BuildContext context, String filterValue, String label, IconData icon) {
    final isSelected = _selectedStatusFilter == filterValue;
    return ElevatedButton.icon(
      onPressed: () => _onFilterChanged(filterValue),
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: isSelected ? primaryColor : Colors.grey[300],
        foregroundColor: isSelected ? Colors.white : Colors.black87,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        elevation: isSelected ? 4 : 0,
      ),
    );
  }
}