// ignore_for_file: use_build_context_synchronously, empty_catches

import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../providers/language_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'admin_sidebar.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../utils/name_utils.dart';
import 'package:dcs/config/api_config.dart';

class AdminPrescriptionPage extends StatefulWidget {
  final String uid;
  const AdminPrescriptionPage({super.key, this.uid = ''});

  @override
  State<AdminPrescriptionPage> createState() => _AdminPrescriptionPageState();
}

class _AdminPrescriptionPageState extends State<AdminPrescriptionPage> {
  final String apiBaseUrl = ApiConfig.baseUrl;
  String? _currentAdminId;
  
  final List<String> medicines = [
    'Amoxicillin',
    'Metronidazole',
    'Ibuprofen',
    'Paracetamol',
    'Clindamycin',
    'Augmentin',
    'Naproxen',
    'Diclofenac',
    'Mefenamic Acid',
    'Chlorhexidine',
    'Aspirin',
    'Ciprofloxacin',
    'Other',
  ];
  
  final List<Map<String, dynamic>> prescriptions = [];
  String? selectedMedicine;
  final TextEditingController searchController = TextEditingController();
  final TextEditingController customController = TextEditingController();
  final TextEditingController patientSearchController = TextEditingController();
  final TextEditingController timeController = TextEditingController();
  final TextEditingController quantityController = TextEditingController();
  
  List<Map<String, dynamic>> patients = [];
  List<Map<String, dynamic>> foundPatients = [];
  int? selectedPatientIndex;
  String? patientError;
  bool isSearchingPatient = false;
  List<Map<String, dynamic>> _doctors = [];
  String? _selectedDoctorId;
  String? _selectedDoctorName;

  List<Map<String, String>> tempMedicines = [];

  String? _adminName;
  String? _adminImageUrl;
  bool _isLoading = true;

  bool _isMounted = false;

  // إضافة GlobalKey للـ Scaffold
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  List<String> get filteredMedicines {
    if (searchController.text.isEmpty) return medicines;
    return medicines
        .where((m) => m.toLowerCase().contains(searchController.text.toLowerCase()))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _isMounted = true;
    _loadInitialData();
  }

  @override
  void dispose() {
    _isMounted = false;
    searchController.dispose();
    customController.dispose();
    patientSearchController.dispose();
    timeController.dispose();
    quantityController.dispose();
    super.dispose();
  }

  void _safeSetState(VoidCallback callback) {
    if (_isMounted) {
      setState(callback);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (_isMounted && ScaffoldMessenger.of(context).mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Colors.red : Colors.green,
        ),
      );
    }
  }

  Future<void> _resolveCurrentAdminId() async {
    final languageProvider = Provider.of<LanguageProvider>(context, listen: false);
    final prefs = await SharedPreferences.getInstance();

    final providerId = languageProvider.currentUserId;
    final prefsId = prefs.getString('USER_ID');

    String? userDataId;
    final userDataString = prefs.getString('userData');
    if (userDataString != null) {
      try {
        final Map<String, dynamic> userData = json.decode(userDataString);
        userDataId = userData['USER_ID']?.toString() ?? userData['id']?.toString();
      } catch (_) {
        userDataId = null;
      }
    }

    if (_isMounted) {
      setState(() {
        _currentAdminId = widget.uid.isNotEmpty
            ? widget.uid
            : providerId ?? prefsId ?? userDataId;
        _selectedDoctorId = _currentAdminId;
      });
    }
  }

  Future<void> _loadInitialData() async {
    try {
      await _resolveCurrentAdminId();
      await Future.wait([
        _fetchCurrentAdminName(),
        _loadDoctors(),
        _loadPatients(),
      ]);
    } finally {
      if (_isMounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchCurrentAdminName() async {
    final targetId = _currentAdminId ?? widget.uid;
    if (targetId.isEmpty) {
      if (_isMounted) {
        _setUnknownAdmin();
      }
      return;
    }

    try {
      final doctorResponse = await http.get(Uri.parse('$apiBaseUrl/API/doctors/$targetId'));
      
      if (doctorResponse.statusCode == 200) {
        final doctorData = json.decode(doctorResponse.body) as Map<String, dynamic>;
        final fullName = _getFullName(doctorData);
        
        if (_isMounted) {
          setState(() {
            _adminName = fullName;
            _adminImageUrl = doctorData['IMAGE']?.toString() ?? doctorData['image']?.toString();
            _selectedDoctorName = _adminName;
            _selectedDoctorId ??= _currentAdminId;
          });
        }
        return;
      }

      final userResponse = await http.get(Uri.parse('$apiBaseUrl/API/users/$targetId'));
      
      if (userResponse.statusCode == 200) {
        final userData = json.decode(userResponse.body) as Map<String, dynamic>;
        final fullName = _getFullName(userData);
        
        if (_isMounted) {
          setState(() {
            _adminName = fullName;
            _adminImageUrl = userData['IMAGE']?.toString() ?? userData['image']?.toString();
            _selectedDoctorName = _adminName;
            _selectedDoctorId ??= _currentAdminId;
          });
        }
        return;
      }
      
      if (_isMounted) {
        _setUnknownAdmin();
      }
      
    } catch (e) {
      if (_isMounted) {
        _setUnknownAdmin();
      }
    }
  }

  void _setUnknownAdmin() {
    if (_isMounted) {
      setState(() {
        _adminName = 'Unknown Admin';
        _selectedDoctorName = _adminName;
      });
    }
  }

  Future<void> _loadDoctors() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/API/doctors'));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        final normalized = _mapDoctors(data);
        if (_isMounted) {
          setState(() {
            _doctors = normalized;
          });
        }
      }
    } catch (_) {
      // ignore
    }
  }

  List<Map<String, dynamic>> _mapDoctors(List<dynamic> data) {
    final Map<String, Map<String, dynamic>> unique = {};
    for (final raw in data) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      final id = map['DOCTOR_UID']?.toString().trim() ??
          map['USER_UID']?.toString().trim() ??
          map['USER_ID']?.toString().trim() ??
          map['id']?.toString().trim() ??
          '';
      final name = map['FULL_NAME']?.toString().trim() ??
          map['fullName']?.toString().trim() ??
          'Doctor';
      if (id.isEmpty) continue;
      unique.putIfAbsent(id, () => {'id': id, 'name': name});
    }
    return unique.values.toList();
  }

  String? _resolveDoctorIdForSubmit() {
    // 1) لو الإدمن موجود في doctors استخدمه
    final adminAsDoctor = _doctors.firstWhere(
      (d) => d['id']?.toString() == _currentAdminId,
      orElse: () => {},
    );
    if (adminAsDoctor.isNotEmpty) {
      _selectedDoctorId = adminAsDoctor['id'];
      _selectedDoctorName = adminAsDoctor['name'];
      return _selectedDoctorId;
    }
    // 2) وإلا استخدم أول طبيب متاح لضمان سلامة FK
    if (_doctors.isNotEmpty) {
      _selectedDoctorId = _doctors.first['id'];
      _selectedDoctorName = _doctors.first['name'];
      return _selectedDoctorId;
    }
    // 3) كمل باستخدام هوية الإدمن حتى لو لم يرجع من /API/doctors
    if ((_currentAdminId ?? '').isNotEmpty) {
      _selectedDoctorId = _currentAdminId;
      _selectedDoctorName = _adminName ?? 'Admin';
      return _selectedDoctorId;
    }
    // 4) وإلا أعد null لنعلم أن الإدمن غير موجود كطبيب
    return null;
  }

  String _getFullName(Map<String, dynamic> user) {
    final fullName = extractFullName(user);
    return fullName.isEmpty ? 'Unknown User' : fullName;
  }

  Future<void> _loadPatients() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/API/patients?limit=500'));
      if (response.statusCode == 200) {
        final dynamic data = json.decode(response.body);

        List<Map<String, dynamic>> patientsList = [];

        if (data is Map && data['data'] != null) {
          final dataList = data['data'] as List<dynamic>;
          patientsList = dataList.whereType<Map>().map((item) {
            return item.map((k, v) => MapEntry(k.toString(), v));
          }).toList();
        } else if (data is List) {
          patientsList = data.whereType<Map>().map((item) {
            return item.map((k, v) => MapEntry(k.toString(), v));
          }).toList();
        }

        if (_isMounted) {
          setState(() {
            patients = patientsList;
          });
        }
      }
    } catch (e) {
    }
  }

  // لا يوجد اختيار طبيب؛ سيتم استخدام بيانات الأدمن نفسه

  void searchPatient() {
    final query = patientSearchController.text.trim();

    if (patients.isEmpty) {
      _loadPatients().then((_) {
        _performPatientSearch(query);
      });
      return;
    }

    _performPatientSearch(query);
  }

  void _performPatientSearch(String query) {
    if (query.isEmpty) {
      if (_isMounted) {
        setState(() {
          foundPatients = [];
          patientError = null;
          selectedPatientIndex = null;
        });
      }
      return;
    }

    if (_isMounted) {
      setState(() { 
        isSearchingPatient = true;
        foundPatients = [];
        patientError = null;
        selectedPatientIndex = null;
      });
    }

    final searchQuery = query.toLowerCase();

    final filtered = patients.where((patient) {
      try {
        final firstName = (patient['firstName'] ?? patient['FIRSTNAME'] ?? '').toString().toLowerCase();
        final fatherName = (patient['fatherName'] ?? patient['FATHERNAME'] ?? '').toString().toLowerCase();
        final grandfatherName = (patient['grandfatherName'] ?? patient['GRANDFATHERNAME'] ?? '').toString().toLowerCase();
        final familyName = (patient['familyName'] ?? patient['FAMILYNAME'] ?? '').toString().toLowerCase();

        final name = [
          firstName, fatherName, grandfatherName, familyName
        ].where((e) => e.isNotEmpty).join(' ');

        final fullNameField = (patient['fullName'] ?? patient['FULL_NAME'] ?? '').toString().toLowerCase();
        final idNumber = (patient['idNumber'] ?? patient['IDNUMBER'] ?? '').toString().toLowerCase();
        final patientId = (patient['patientId'] ?? patient['PATIENT_ID'] ?? patient['PATIENT_UID'] ?? patient['id'] ?? '').toString().toLowerCase();
        final medicalRecord = (patient['medicalRecordNo'] ?? patient['MEDICAL_RECORD_NO'] ?? '').toString().toLowerCase();

        return name.contains(searchQuery) ||
            fullNameField.contains(searchQuery) ||
            idNumber.contains(searchQuery) ||
            patientId.contains(searchQuery) ||
            medicalRecord.contains(searchQuery);
      } catch (_) {
        return false;
      }
    }).toList();

    if (_isMounted) {
      setState(() {
        foundPatients = filtered;
        patientError = filtered.isEmpty ? 'لا يوجد مريض بهذا الاسم' : null;
        isSearchingPatient = false;
        if (selectedPatientIndex != null &&
            (selectedPatientIndex! < 0 || selectedPatientIndex! >= foundPatients.length)) {
          selectedPatientIndex = null;
        }
      });
    }
  }

  String _getPatientAge(Map<String, dynamic> patient) {
    final birthDateValue = patient['BIRTHDATE'];
    if (birthDateValue == null) return 'غير معروف';
    
    try {
      DateTime birthDate;
      if (birthDateValue is String) {
        birthDate = DateTime.parse(birthDateValue);
      } else if (birthDateValue is int) {
        birthDate = DateTime.fromMillisecondsSinceEpoch(birthDateValue);
      } else {
        return 'غير معروف';
      }
      
      final now = DateTime.now();
      if (birthDate.isAfter(now)) return 'غير معروف';
      
      final age = now.difference(birthDate);
      final years = age.inDays ~/ 365;
      return years > 0 ? years.toString() : 'أقل من سنة';
    } catch (e) {
      return 'غير معروف';
    }
  }

  String _getPatientName(Map<String, dynamic> patient) {
    final firstName = patient['firstName'] ?? patient['FIRSTNAME'] ?? '';
    final fatherName = patient['fatherName'] ?? patient['FATHERNAME'] ?? '';
    final grandfatherName = patient['grandfatherName'] ?? patient['GRANDFATHERNAME'] ?? '';
    final familyName = patient['familyName'] ?? patient['FAMILYNAME'] ?? '';

    final patientName = [
      firstName, fatherName, grandfatherName, familyName
    ].where((e) => e.toString().isNotEmpty).join(' ');

    return patientName.isNotEmpty 
        ? patientName 
        : patient['fullName'] ?? patient['FULL_NAME'] ?? 'مريض بدون اسم';
  }

  String _getPatientIdNumber(Map<String, dynamic> patient) {
    return patient['IDNUMBER']?.toString() ??
        patient['idNumber']?.toString() ??
        patient['PATIENT_UID']?.toString() ??
        '';
  }

  Future<void> addPrescriptionToOracle() async {
    if (selectedPatientIndex == null || tempMedicines.isEmpty) return;
    if (selectedPatientIndex! < 0 || selectedPatientIndex! >= foundPatients.length) return;
    final doctorId = _resolveDoctorIdForSubmit();
    if (doctorId == null || doctorId.isEmpty) {
      _showSnackBar('لا يمكن الحفظ: الحساب الحالي غير مسجل كطبيب ولا يوجد أطباء متاحون', isError: true);
      return;
    }
    
    final foundPatient = foundPatients[selectedPatientIndex!];
    
    for (final med in tempMedicines) {
      final prescriptionData = {
        'PATIENT_ID': _getPatientIdNumber(foundPatient),
        'PATIENT_NAME': _getPatientName(foundPatient),
        'MEDICINE_NAME': med['medicine'] ?? '',
        'QUANTITY': med['quantity'] ?? '1',
        'USAGE_TIME': med['time'] ?? '',
        'DOCTOR_NAME': _selectedDoctorName ?? _adminName ?? '',
        'DOCTOR_UID': doctorId,
        'PRESCRIPTION_DATE': DateTime.now().toIso8601String().split('T')[0],
      };

      
      try {
        final response = await http.post(
          Uri.parse('$apiBaseUrl/API/prescriptions'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: json.encode(prescriptionData),
        );


        if (response.statusCode == 200 || response.statusCode == 201) {
        } else {
          try {
            json.decode(response.body);
          } catch (e) {
          }
        }
        
      } catch (e) {
        _showSnackBar('Network error: ${e.toString()}', isError: true);
      }
    }

    await fetchPatientPrescriptions(_getPatientIdNumber(foundPatient));
    
    if (_isMounted) {
      setState(() {
        tempMedicines.clear();
      });
    }
    
    _showSnackBar('Prescription(s) added successfully');
  }

  Future<void> fetchPatientPrescriptions(String patientId) async {
    
    try {
      final response = await http.get(
        Uri.parse('$apiBaseUrl/API/prescriptions/patient/$patientId'),
        headers: {'Accept': 'application/json'},
      );

      
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        
        List<Map<String, dynamic>> prescriptionsList = [];
        
        for (var item in data) {
          prescriptionsList.add(_parsePrescriptionData(item));
        }
        
        if (_isMounted) {
          setState(() {
            prescriptions.clear();
            prescriptions.addAll(prescriptionsList);
          });
        }
      } else if (response.statusCode == 404) {
        if (_isMounted) {
          setState(() {
            prescriptions.clear();
          });
        }
        _showSnackBar('No previous prescriptions found for this patient');
      } else {
        _showSnackBar('Error loading patient prescriptions', isError: true);
      }
    } catch (e) {
      _showSnackBar('Error loading patient prescriptions', isError: true);
    }
  }

  Map<String, dynamic> _parsePrescriptionData(dynamic item) {
    try {
      return {
        'prescriptionId': item['PRESCRIPTION_ID']?.toString() ?? '',
        'medicine': item['MEDICINE_NAME']?.toString() ?? '',
        'patientName': item['PATIENT_NAME']?.toString() ?? '',
        'patientId': item['PATIENT_ID']?.toString() ?? '',
        'time': item['USAGE_TIME']?.toString() ?? '',
        'quantity': item['QUANTITY']?.toString() ?? '1',
        'createdAt': item['CREATED_DATE']?.toString() ?? DateTime.now().toString(),
        'doctorName': item['DOCTOR_NAME']?.toString() ?? '',
        'doctorUid': item['DOCTOR_UID']?.toString() ?? '',
      };
    } catch (e) {
      return {
        'prescriptionId': '',
        'medicine': '',
        'patientName': '',
        'patientId': '',
        'time': '',
        'quantity': '1',
        'createdAt': DateTime.now().toString(),
        'doctorName': '',
        'doctorUid': '',
      };
    }
  }

  bool _isPrescriptionOwner(Map<String, dynamic> prescription) {
    final prescriptionDoctorUid = prescription['doctorUid']?.toString() ?? '';
    final currentDoctorUid = _selectedDoctorId ?? _currentAdminId ?? widget.uid;
    return prescriptionDoctorUid.isEmpty || prescriptionDoctorUid == currentDoctorUid;
  }

  Future<void> deletePrescriptionFromOracle(String prescriptionId) async {
    try {
      final uri = Uri.parse(
        '$apiBaseUrl/API/prescriptions/$prescriptionId?doctorUid=${_selectedDoctorId ?? _currentAdminId ?? widget.uid}',
      );
      
      final response = await http.delete(
        uri,
        headers: {
          'Accept': 'application/json',
        },
      );


      if (response.statusCode == 200) {
        if (selectedPatientIndex != null &&
            selectedPatientIndex! >= 0 &&
            selectedPatientIndex! < foundPatients.length) {
          final foundPatient = foundPatients[selectedPatientIndex!];
          await fetchPatientPrescriptions(_getPatientIdNumber(foundPatient));
        }
        _showSnackBar('Prescription deleted successfully');
      } else if (response.statusCode == 403) {
        _showSnackBar('Access denied: You can only delete your own prescriptions', isError: true);
      } else {
        final errorData = json.decode(response.body);
        _showSnackBar('Error deleting prescription: ${errorData['message']}', isError: true);
      }
    } catch (e) {
      _showSnackBar('Error deleting prescription', isError: true);
    }
  }

  // دالة لتعديل الوصفة الطبية
  Future<void> updatePrescriptionInOracle(Map<String, dynamic> prescription) async {
    
    try {
      // استخدم نفس الطبيب المالك للوصفة لضمان عدم تعارض مع صلاحيات الـ API/ FK
      final effectiveDoctorUid = prescription['doctorUid']?.toString().isNotEmpty == true
          ? prescription['doctorUid'].toString()
          : _selectedDoctorId ?? _currentAdminId ?? widget.uid;
      final updateData = {
        'PATIENT_ID': prescription['patientId'],
        'PATIENT_NAME': prescription['patientName'],
        'MEDICINE_NAME': prescription['medicine'],
        'QUANTITY': prescription['quantity'],
        'USAGE_TIME': prescription['time'],
        'DOCTOR_NAME': _adminName ?? '',
        'DOCTOR_UID': effectiveDoctorUid,
        'PRESCRIPTION_DATE': prescription['createdAt'].split(' ')[0],
      };

      
      final response = await http.put(
        Uri.parse('$apiBaseUrl/API/prescriptions/${prescription['prescriptionId']}'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode(updateData),
      );


      if (response.statusCode == 200) {
        _showSnackBar('Prescription updated successfully');
        
        if (selectedPatientIndex != null &&
            selectedPatientIndex! >= 0 &&
            selectedPatientIndex! < foundPatients.length) {
          final foundPatient = foundPatients[selectedPatientIndex!];
          await fetchPatientPrescriptions(_getPatientIdNumber(foundPatient));
        }
      } else if (response.statusCode == 403) {
        _showSnackBar('Access denied: You can only update your own prescriptions', isError: true);
      } else {
        try {
          final errorData = json.decode(response.body);
          _showSnackBar('Error updating prescription: ${errorData['message']}', isError: true);
        } catch (e) {
          _showSnackBar('Error updating prescription', isError: true);
        }
      }
      
    } catch (e) {
      _showSnackBar('Network error: ${e.toString()}', isError: true);
    }
  }

  // دالة لعرض نافذة التعديل
  void _showEditPrescriptionDialog(Map<String, dynamic> prescription) {
    final medicineController = TextEditingController(text: prescription['medicine'] ?? '');
    final quantityController = TextEditingController(text: prescription['quantity'] ?? '1');
    final timeController = TextEditingController(text: prescription['time'] ?? '');
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Prescription'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: medicineController,
                decoration: const InputDecoration(
                  labelText: 'Medicine Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: quantityController,
                decoration: const InputDecoration(
                  labelText: 'Quantity',
                  border: OutlineInputBorder(),
                  hintText: 'e.g. 30 capsules',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: timeController,
                decoration: const InputDecoration(
                  labelText: 'Usage Time',
                  border: OutlineInputBorder(),
                  hintText: 'e.g. Twice daily after meals',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (medicineController.text.isEmpty || timeController.text.isEmpty) {
                _showSnackBar('Please fill all required fields', isError: true);
                return;
              }
              
              final updatedPrescription = Map<String, dynamic>.from(prescription);
              updatedPrescription['medicine'] = medicineController.text;
              updatedPrescription['quantity'] = quantityController.text.isEmpty ? '1' : quantityController.text;
              updatedPrescription['time'] = timeController.text;
              
              Navigator.pop(context);
              updatePrescriptionInOracle(updatedPrescription);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
            ),
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  void addMedicineToTempList() {
    String? med = selectedMedicine == 'Other'
        ? customController.text.trim()
        : selectedMedicine;
    if (med == null || med.isEmpty || timeController.text.isEmpty) return;
    
    if (_isMounted) {
      setState(() {
        tempMedicines.add({
          'medicine': med,
          'time': timeController.text,
          'quantity': quantityController.text.isNotEmpty ? quantityController.text : '1',
        });
        if (selectedMedicine == 'Other' && med.isNotEmpty && !medicines.contains(med)) {
          medicines.insert(medicines.length - 1, med);
        }
        selectedMedicine = null;
        customController.clear();
        timeController.clear();
        quantityController.clear();
      });
    }
  }

  void removeMedicineFromTempList(int index) {
    if (_isMounted) {
      setState(() {
        tempMedicines.removeAt(index);
      });
    }
  }

  Future<void> addPrescription() async {
    await addPrescriptionToOracle();
  }

 // دالة PDF محدثة مع دعم للغة العربية باستخدام خط Cairo
Future<void> _generatePDF() async {
  // تأكد في مريض مختار وفي أدوية مضافة
  if (selectedPatientIndex == null || tempMedicines.isEmpty) return;

  final foundPatient = foundPatients[selectedPatientIndex!];

  try {
    // 1) تحميل خط Cairo من مجلد الأصول
    final cairoFont = pw.Font.ttf(
      await rootBundle.load('assets/Cairo-Regular.ttf'),
    );

    // 2) إنشاء الوثيقة مع تفعيل الخط كـ base و bold
    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        margin: const pw.EdgeInsets.all(24),
        theme: pw.ThemeData.withFont(
          base: cairoFont,
          bold: cairoFont,
        ),
        build: (pw.Context context) {
          return pw.Directionality(
            textDirection: pw.TextDirection.rtl, // عشان العربي يظهر صح
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'الوصفة الطبية',
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                    font: cairoFont,
                  ),
                ),
                pw.Divider(),
                pw.SizedBox(height: 10),

                // بيانات المريض
                pw.Text(
                  'المريض: ${_getPatientName(foundPatient)}'
                  '\nالعمر: ${_getPatientAge(foundPatient)}'
                  '\nالرقم: ${_getPatientIdNumber(foundPatient)}',
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    font: cairoFont,
                  ),
                ),
                pw.SizedBox(height: 12),

                // عنوان الأدوية
                pw.Text(
                  'الأدوية:',
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    font: cairoFont,
                  ),
                ),
                pw.SizedBox(height: 8),

                // قائمة الأدوية
                ...tempMedicines.map(
                  (med) => pw.Container(
                    margin: const pw.EdgeInsets.only(bottom: 6),
                    child: pw.Text(
                      '- ${med['medicine']}  |  الكمية: ${med['quantity']}  |  الوقت: ${med['time']}',
                      style: pw.TextStyle(
                        fontSize: 14,
                        font: cairoFont,
                      ),
                    ),
                  ),
                ),

                pw.SizedBox(height: 16),

                // اسم الدكتور
                pw.Text(
                  'الطبيب: ${_adminName ?? ''}',
                  style: pw.TextStyle(
                    fontSize: 14,
                    font: cairoFont,
                  ),
                ),
                pw.SizedBox(height: 8),

                // التاريخ
                pw.Text(
                  'التاريخ: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}',
                  style: pw.TextStyle(
                    fontSize: 12,
                    font: cairoFont,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    // 3) طباعة / عرض الـ PDF
    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  } catch (e) {
    _showSnackBar('Error generating PDF: $e', isError: true);
  }
}

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2A7A94);
    const accentColor = Color(0xFF4AB8D8);
    
    // الحصول على language provider
    final languageProvider = Provider.of<LanguageProvider>(context, listen: false);
    final isArabic = languageProvider.currentLocale.languageCode == 'ar';
    
    if (_isLoading) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 20),
              Text('Loading data...', style: TextStyle(color: primaryColor)),
            ],
          ),
        ),
      );
    }
    
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        key: _scaffoldKey,
        drawer: AdminSidebar(
          primaryColor: primaryColor,
          accentColor: accentColor,
          userName: _adminName ?? '',
          userImageUrl: _adminImageUrl,
          parentContext: context,
          collapsed: false,
          translate: (ctx, key) => key,
          userRole: 'admin',
        ),
        appBar: AppBar(
          backgroundColor: primaryColor,
          title: Text(isArabic ? 'الوصفات الطبية' : 'Prescription'),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () {
              _scaffoldKey.currentState?.openDrawer();
            },
          ),
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isArabic ? 'البحث عن المريض بالاسم أو الرقم:' : 'Search patient by name or ID:',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: patientSearchController,
                              decoration: InputDecoration(
                                labelText: isArabic ? 'اسم المريض أو الرقم' : 'Patient name or ID',
                                prefixIcon: const Icon(Icons.person_search),
                                filled: true,
                                fillColor: Colors.grey[100],
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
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
                                      onPressed: searchPatient,
                                      icon: const Icon(Icons.search, color: Colors.blue),
                                    ),
                            ),
                          ),
                        ],
                      ),
                      
                      if (patientError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            patientError!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      
                      if (foundPatients.isNotEmpty && selectedPatientIndex == null)
                        Column(
                          children: [
                            const SizedBox(height: 12),
                            Text(
                              isArabic ? 'المرضى الموجودون:' : 'Found patients:',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...foundPatients.asMap().entries.map((entry) {
                              final i = entry.key;
                              final patient = entry.value;
                              return Card(
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                color: Colors.grey[50],
                                elevation: 1,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: ListTile(
                                  leading: const Icon(Icons.person, color: Colors.blue),
                                  title: Text(
                                    _getPatientName(patient),
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  subtitle: Text(
                                    '${isArabic ? 'الرقم:' : 'ID:'} ${_getPatientIdNumber(patient)}',
                                  ),
                                  selected: selectedPatientIndex == i,
                                  onTap: () {
                                    _safeSetState(() {
                                      selectedPatientIndex = i;
                                    });
                                    final patientId = _getPatientIdNumber(patient);
                                    fetchPatientPrescriptions(patientId);
                                    FocusScope.of(context).unfocus();
                                  },
                                  trailing: selectedPatientIndex == i
                                      ? const Icon(Icons.check_circle, color: Colors.green)
                                      : null,
                                ),
                              );
                            }),
                          ],
                        ),
                      
                      if (selectedPatientIndex != null &&
                          selectedPatientIndex! >= 0 &&
                          selectedPatientIndex! < foundPatients.length)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.green[50],
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.green),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle, color: Colors.green),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isArabic ? 'المريض المختار:' : 'Selected Patient:',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green,
                                        ),
                                      ),
                                      Text(
                                        _getPatientName(foundPatients[selectedPatientIndex!]),
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      Text(
                                        '${isArabic ? 'الرقم:' : 'ID:'} ${_getPatientIdNumber(foundPatients[selectedPatientIndex!])}',
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    _safeSetState(() {
                                      selectedPatientIndex = null;
                                      prescriptions.clear();
                                    });
                                  },
                                  icon: const Icon(Icons.clear, color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                        ),
                      
                      const Divider(height: 30),

                      Text(
                        isArabic ? 'اختر الدواء:' : 'Select medicine:',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      TextField(
                        controller: searchController,
                        decoration: InputDecoration(
                          labelText: isArabic ? 'ابحث عن الدواء' : 'Search medicine',
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: Colors.grey[100],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (_) => _safeSetState(() {}),
                      ),
                      
                      const SizedBox(height: 12),
                      
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: selectedMedicine,
                        items: filteredMedicines.map((med) {
                          return DropdownMenuItem(
                            value: med,
                            child: Text(med),
                          );
                        }).toList(),
                        onChanged: (val) {
                          _safeSetState(() {
                            selectedMedicine = val;
                          });
                        },
                        decoration: InputDecoration(
                          labelText: isArabic ? 'اختر الدواء' : 'Select medicine',
                          filled: true,
                          fillColor: Colors.grey[100],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      
                      if (selectedMedicine == 'Other')
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: TextField(
                            controller: customController,
                            decoration: InputDecoration(
                              labelText: isArabic ? 'اسم الدواء' : 'Medicine name',
                              filled: true,
                              fillColor: Colors.grey[100],
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      
                      const SizedBox(height: 12),
                      
                      TextField(
                        controller: quantityController,
                        decoration: InputDecoration(
                          labelText: isArabic ? 'الكمية (اختياري)' : 'Quantity (optional)',
                          prefixIcon: const Icon(Icons.format_list_numbered),
                          filled: true,
                          fillColor: Colors.grey[100],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          hintText: isArabic ? 'مثال: 30 كبسولة' : 'e.g. 30 capsules',
                        ),
                      ),
                      
                      const SizedBox(height: 12),
                      
                      Text(
                        isArabic ? 'وقت تناول الدواء:' : 'When to take the medicine:',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      
                      TextField(
                        controller: timeController,
                        decoration: InputDecoration(
                          labelText: isArabic ? 'مثال: مرتين يومياً بعد الطعام' : 'e.g. Twice daily after meals',
                          prefixIcon: const Icon(Icons.schedule),
                          filled: true,
                          fillColor: Colors.grey[100],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      
                      const SizedBox(height: 16),
                      
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.add),
                              onPressed: ((selectedMedicine != null && selectedMedicine != 'Other') ||
                                      (selectedMedicine == 'Other' && customController.text.isNotEmpty)) &&
                                  timeController.text.isNotEmpty
                                  ? addMedicineToTempList
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blueAccent,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              label: Text(isArabic ? 'إضافة دواء' : 'Add Medicine'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.save),
                              onPressed: selectedPatientIndex != null && tempMedicines.isNotEmpty
                                  ? addPrescription
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              label: Text(isArabic ? 'حفظ الوصفة' : 'Save Prescription'),
                            ),
                          ),
                        ],
                      ),
                      
                      if (tempMedicines.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isArabic ? 'الأدوية المضافة:' : 'Added medicines:',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blueAccent,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...tempMedicines.asMap().entries.map((entry) {
                                final index = entry.key;
                                final med = entry.value;
                                return Card(
                                  color: Colors.blue[50],
                                  margin: const EdgeInsets.symmetric(vertical: 4),
                                  child: ListTile(
                                    leading: const Icon(Icons.medication, color: Colors.blue),
                                    title: Text(
                                      med['medicine'] ?? '',
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (med['quantity'] != null && med['quantity'] != '1')
                                          Text('${isArabic ? 'الكمية:' : 'Quantity:'} ${med['quantity']}'),
                                        Text('${isArabic ? 'الوقت:' : 'Time:'} ${med['time'] ?? ''}'),
                                      ],
                                    ),
                                    trailing: IconButton(
                                      onPressed: () => removeMedicineFromTempList(index),
                                      icon: const Icon(Icons.delete, color: Colors.red),
                                    ),
                                  ),
                                );
                              }),
                              const SizedBox(height: 16),
                              Center(
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.picture_as_pdf),
                                  onPressed: _generatePDF,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.redAccent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  label: Text(isArabic ? 'طباعة PDF' : 'Print PDF'),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),
                
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            selectedPatientIndex != null && selectedPatientIndex! >= 0 && selectedPatientIndex! < foundPatients.length
                              ? '${isArabic ? 'الوصفات لـ' : 'Prescriptions for'} ${_getPatientName(foundPatients[selectedPatientIndex!])}:'
                              : isArabic ? 'سجل الوصفات' : 'Prescriptions History:',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue,
                              fontSize: 16,
                            ),
                          ),
                          if (selectedPatientIndex != null &&
                              selectedPatientIndex! >= 0 &&
                              selectedPatientIndex! < foundPatients.length)
                            IconButton(
                              onPressed: () {
                                final patientId = _getPatientIdNumber(foundPatients[selectedPatientIndex!]);
                                fetchPatientPrescriptions(patientId);
                              },
                              icon: const Icon(Icons.refresh),
                              tooltip: isArabic ? 'تحديث' : 'Refresh',
                            ),
                        ],
                      ),
                      
                      const SizedBox(height: 10),
                      
                      if (prescriptions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Center(
                            child: Text(
                              isArabic ? 'لا توجد وصفات' : 'No prescriptions found',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      
                      if (prescriptions.isNotEmpty)
                        Text(
                          '${isArabic ? 'إجمالي الوصفات:' : 'Total prescriptions:'} ${prescriptions.length}',
                          style: const TextStyle(
                            color: Colors.blueAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      
                      const SizedBox(height: 10),
                      
                      ...prescriptions.map((prescription) => Card(
                            color: _isPrescriptionOwner(prescription) 
                                ? Colors.blue[50] 
                                : Colors.grey[50],
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            child: ListTile(
                              leading: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.medication, color: Colors.green),
                                  if (_isPrescriptionOwner(prescription))
                                    Padding(
                                      padding: const EdgeInsets.only(left: 4.0),
                                      child: Icon(Icons.verified, color: Colors.blue, size: 16),
                                    ),
                                ],
                              ),
                              title: Text(
                                prescription['medicine'] ?? '',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (selectedPatientIndex == null)
                                    Text('${isArabic ? 'لـ:' : 'For:'} ${prescription['patientName']}'),
                                  if (prescription['quantity'] != null && prescription['quantity'] != '1')
                                    Text('${isArabic ? 'الكمية:' : 'Quantity:'} ${prescription['quantity']}'),
                                  Text('${isArabic ? 'الوقت:' : 'Time:'} ${prescription['time']}'),
                                  Text('${isArabic ? 'الطبيب:' : 'Doctor:'} ${prescription['doctorName']}'),
                                  if (_isPrescriptionOwner(prescription))
                                    Text(isArabic ? '(وصفتك)' : '(Your prescription)', style: TextStyle(color: Colors.green, fontSize: 12)),
                                  Text(
                                    '${isArabic ? 'التاريخ:' : 'Date:'} ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.parse(prescription['createdAt']))}',
                                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                                ],
                              ),
                              trailing: _isPrescriptionOwner(prescription)
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          onPressed: () {
                                            _showEditPrescriptionDialog(prescription);
                                          },
                                          icon: const Icon(Icons.edit, color: Colors.blue),
                                          tooltip: isArabic ? 'تعديل الوصفة' : 'Edit Prescription',
                                        ),
                                        IconButton(
                                          onPressed: () {
                                            showDialog(
                                              context: context,
                                              builder: (context) => AlertDialog(
                                                title: Text(isArabic ? 'حذف الوصفة' : 'Delete Prescription'),
                                                content: Text(isArabic ? 'هل أنت متأكد من حذف هذه الوصفة؟' : 'Are you sure you want to delete this prescription?'),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(context),
                                                    child: Text(isArabic ? 'إلغاء' : 'Cancel'),
                                                  ),
                                                  TextButton(
                                                    onPressed: () {
                                                      Navigator.pop(context);
                                                      deletePrescriptionFromOracle(prescription['prescriptionId']);
                                                    },
                                                    child: Text(
                                                      isArabic ? 'حذف' : 'Delete',
                                                      style: const TextStyle(color: Colors.red),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          },
                                          icon: const Icon(Icons.delete, color: Colors.red),
                                          tooltip: isArabic ? 'حذف الوصفة' : 'Delete Prescription',
                                        ),
                                      ],
                                    )
                                  : null,
                            ),
                          )),
                    ],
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
