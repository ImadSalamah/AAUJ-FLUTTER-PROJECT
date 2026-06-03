// ignore_for_file: use_build_context_synchronously, empty_catches

import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'doctor_sidebar.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../utils/name_utils.dart';
import 'package:dcs/config/api_config.dart';

class PrescriptionPage extends StatefulWidget {
  final String uid;
  const PrescriptionPage({super.key, required this.uid});

  @override
  State<PrescriptionPage> createState() => _PrescriptionPageState();
}

class _PrescriptionPageState extends State<PrescriptionPage> {
  final String apiBaseUrl = ApiConfig.baseUrl;
  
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

  List<Map<String, String>> tempMedicines = [];

  String? _doctorName;
  String? _doctorImageUrl;
  List<String>? allowedFeatures;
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

  // دالة مساعدة لصياغة التاريخ بشكل صحيح للـ API
  String _formatDateForApi(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return DateFormat('yyyy-MM-dd').format(date);
    } catch (e) {
      return DateFormat('yyyy-MM-dd').format(DateTime.now());
    }
  }

  Future<void> _loadInitialData() async {
    try {
      await Future.wait([
        _fetchCurrentDoctorName(),
        _loadPatients(),
        _loadAllowedFeatures(),
      ]);
    } catch (e) {
    } finally {
      if (_isMounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchCurrentDoctorName() async {
    if (widget.uid.isEmpty) {
      if (_isMounted) {
        _setUnknownDoctor();
      }
      return;
    }

    try {
      final doctorResponse = await http.get(Uri.parse('$apiBaseUrl/API/doctors/${widget.uid}'));
      
      if (doctorResponse.statusCode == 200) {
        final doctorData = json.decode(doctorResponse.body) as Map<String, dynamic>;
        final fullName = _getFullName(doctorData);
        
        if (_isMounted) {
          setState(() {
            _doctorName = fullName;
          });
        }
        return;
      }

      final userResponse = await http.get(Uri.parse('$apiBaseUrl/API/users/${widget.uid}'));
      
      if (userResponse.statusCode == 200) {
        final userData = json.decode(userResponse.body) as Map<String, dynamic>;
        final fullName = _getFullName(userData);
        
        if (_isMounted) {
          setState(() {
            _doctorName = fullName;
          });
        }
        return;
      }
      
      if (_isMounted) {
        _setUnknownDoctor();
      }
      
    } catch (e) {
      if (_isMounted) {
        _setUnknownDoctor();
      }
    }
  }

  void _setUnknownDoctor() {
    if (_isMounted) {
      setState(() {
        _doctorName = 'Unknown Doctor';
      });
    }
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
        
        // استخراج البيانات من الهيكل الجديد
        if (data is Map && data['data'] != null) {
          final dataList = data['data'] as List<dynamic>;
          
          patientsList = dataList.whereType<Map>().map((item) {
            return item.map((k, v) => MapEntry(k.toString(), v));
          }).toList();
        } 
        // دعم للهيكل القديم (قائمة مباشرة)
        else if (data is List) {
          patientsList = data.whereType<Map>().map((item) {
            return item.map((k, v) => MapEntry(k.toString(), v));
          }).toList();
        }
        
        if (_isMounted) {
          setState(() {
            patients = patientsList;
          });
        }
        
      } else {
      }
    } catch (e) {
    }
  }

  Future<void> _loadAllowedFeatures() async {
    try {
      final response = await http.get(Uri.parse('$apiBaseUrl/API/doctors/${widget.uid}'));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (_isMounted) {
          setState(() {
            if (data['allowedFeatures'] is List) {
              allowedFeatures = List<String>.from(data['allowedFeatures']);
            } else if (data['allowedFeatures'] is Map) {
              allowedFeatures = (data['allowedFeatures'] as Map)
                  .values
                  .map((e) => e.toString())
                  .toList();
            } else {
              allowedFeatures = [
                'waiting_list',
                'clinical_procedures_form',
                'students_evaluation',
                'supervision_groups',
                'examined_patients',
                'prescription',
                'xray_request',
              ];
            }
          });
        }
      } else {
        // 👈 مهم جداً: لو مش 200 برضو عبي allowedFeatures
        if (_isMounted) {
          setState(() {
            allowedFeatures = [
              'waiting_list',
              'clinical_procedures_form',
              'students_evaluation',
              'supervision_groups',
              'examined_patients',
              'prescription',
              'xray_request',
            ];
          });
        }
      }
    } catch (e) {
      if (_isMounted) {
        setState(() {
          allowedFeatures = [
            'waiting_list',
            'clinical_procedures_form',
            'students_evaluation',
            'supervision_groups',
            'examined_patients',
            'prescription',
            'xray_request',
          ];
        });
      }
    }
  }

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
        });
      }
      return;
    }

    if (_isMounted) {
      setState(() { 
        isSearchingPatient = true;
        foundPatients = [];
        patientError = null;
      });
    }

    final searchQuery = query.toLowerCase();
    
    final filtered = patients.where((patient) {
      try {
        // بناء الاسم الكامل
        final firstName = (patient['firstName'] ?? patient['FIRSTNAME'] ?? '').toString().toLowerCase();
        final fatherName = (patient['fatherName'] ?? patient['FATHERNAME'] ?? '').toString().toLowerCase();
        final grandfatherName = (patient['grandfatherName'] ?? patient['GRANDFATHERNAME'] ?? '').toString().toLowerCase();
        final familyName = (patient['familyName'] ?? patient['FAMILYNAME'] ?? '').toString().toLowerCase();
        
        final name = [
          firstName, fatherName, grandfatherName, familyName
        ].where((e) => e.isNotEmpty).join(' ');

        // الحقول الأخرى للبحث
        final fullNameField = (patient['fullName'] ?? patient['FULL_NAME'] ?? '').toString().toLowerCase();
        final idNumber = (patient['idNumber'] ?? patient['IDNUMBER'] ?? '').toString().toLowerCase();
        final patientId = (patient['patientId'] ?? patient['PATIENT_ID'] ?? patient['PATIENT_UID'] ?? patient['id'] ?? '').toString().toLowerCase();
        final medicalRecord = (patient['medicalRecordNo'] ?? patient['MEDICAL_RECORD_NO'] ?? '').toString().toLowerCase();

        // البحث في جميع الحقول
        final matches = name.contains(searchQuery) || 
                       fullNameField.contains(searchQuery) ||
                       idNumber.contains(searchQuery) ||
                       patientId.contains(searchQuery) ||
                       medicalRecord.contains(searchQuery);
        
        return matches;
      } catch (e) {
        return false;
      }
    }).toList();
    
    if (_isMounted) {
      setState(() {
        foundPatients = filtered;
        patientError = filtered.isEmpty ? 'لا يوجد مريض بهذا الاسم' : null;
        isSearchingPatient = false;
      });
    }
  }

  String _getPatientAge(Map<String, dynamic> patient) {
    // محاولة الحصول على تاريخ الميلاد من عدة حقول محتملة
    final birthDateValue = patient['BIRTHDATE'] ?? 
                           patient['birthDate'] ?? 
                           patient['DOB'] ?? 
                           patient['date_of_birth'] ??
                           patient['birth_date'];
    
    if (birthDateValue == null) return 'غير معروف';
    
    try {
      DateTime birthDate;
      
      if (birthDateValue is String) {
        // محاولة تحليل التاريخ من صيغ مختلفة
        try {
          birthDate = DateTime.parse(birthDateValue);
        } catch (e) {
          // محاولة صيغ أخرى
          final parts = birthDateValue.split(RegExp(r'[-/]'));
          if (parts.length == 3) {
            int year = int.parse(parts[0]);
            int month = int.parse(parts[1]);
            int day = int.parse(parts[2]);
            
            // إذا كان السنة أقل من 100، فغالباً هي سنة قصيرة
            if (year < 100) {
              year = year < 50 ? 2000 + year : 1900 + year;
            }
            
            birthDate = DateTime(year, month, day);
          } else {
            return 'غير معروف';
          }
        }
      } else if (birthDateValue is int) {
        // معالجة الأرقام الكبيرة (ميلي ثانية) والأرقام الصغيرة (ثواني)
        if (birthDateValue > 10000000000) {
          birthDate = DateTime.fromMillisecondsSinceEpoch(birthDateValue);
        } else {
          birthDate = DateTime.fromMillisecondsSinceEpoch(birthDateValue * 1000);
        }
      } else {
        return 'غير معروف';
      }
      
      final now = DateTime.now();
      
      // التحقق من أن التاريخ معقول
      if (birthDate.isAfter(now)) return 'غير معروف';
      if (birthDate.year < 1900) return 'غير معروف';
      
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
    return patient['IDNUMBER']?.toString() ?? patient['idNumber']?.toString() ?? patient['PATIENT_UID']?.toString() ?? '';
  }

  Future<void> addPrescriptionToOracle() async {
    if (selectedPatientIndex == null || tempMedicines.isEmpty) return;
    
    final foundPatient = foundPatients[selectedPatientIndex!];
    
    for (final med in tempMedicines) {
      final prescriptionData = {
        'PATIENT_ID': _getPatientIdNumber(foundPatient),
        'PATIENT_NAME': _getPatientName(foundPatient),
        'MEDICINE_NAME': med['medicine'] ?? '',
        'QUANTITY': med['quantity'] ?? '1',
        'USAGE_TIME': med['time'] ?? '',
        'DOCTOR_NAME': _doctorName ?? '',
        'DOCTOR_UID': widget.uid,
        'PRESCRIPTION_DATE': DateFormat('yyyy-MM-dd').format(DateTime.now()),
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
        _showSnackBar('خطأ في الشبكة: ${e.toString()}', isError: true);
      }
    }

    await fetchPatientPrescriptions(_getPatientIdNumber(foundPatient));
    
    if (_isMounted) {
      setState(() {
        tempMedicines.clear();
      });
    }
    
    _showSnackBar('تم إضافة الوصفة/الوصفات بنجاح');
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
        _showSnackBar('لا توجد وصفات سابقة لهذا المريض');
      } else {
        _showSnackBar('خطأ في تحميل الوصفات', isError: true);
      }
    } catch (e) {
      _showSnackBar('خطأ في تحميل الوصفات', isError: true);
    }
  }

  Map<String, dynamic> _parsePrescriptionData(dynamic item) {
    try {
      // محاولة الحصول على createdDate من عدة مصادر
      String createdAt = DateTime.now().toIso8601String();
      if (item['CREATED_DATE'] != null) {
        createdAt = item['CREATED_DATE'].toString();
      } else if (item['CREATED_AT'] != null) {
        createdAt = item['CREATED_AT'].toString();
      }
      
      return {
        'prescriptionId': item['PRESCRIPTION_ID']?.toString() ?? '',
        'medicine': item['MEDICINE_NAME']?.toString() ?? '',
        'patientName': item['PATIENT_NAME']?.toString() ?? '',
        'patientId': item['PATIENT_ID']?.toString() ?? '',
        'time': item['USAGE_TIME']?.toString() ?? '',
        'prescriptionDate': item['PRESCRIPTION_DATE']?.toString() ?? '',
        'quantity': item['QUANTITY']?.toString() ?? '1',
        'createdAt': createdAt,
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
    final currentDoctorUid = widget.uid;
    return prescriptionDoctorUid == currentDoctorUid;
  }

  Future<void> deletePrescriptionFromOracle(String prescriptionId) async {
    try {
      final uri = Uri.parse('$apiBaseUrl/API/prescriptions/$prescriptionId?doctorUid=${widget.uid}');
      
      final response = await http.delete(
        uri,
        headers: {
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        if (selectedPatientIndex != null) {
          final foundPatient = foundPatients[selectedPatientIndex!];
          await fetchPatientPrescriptions(_getPatientIdNumber(foundPatient));
        }
        _showSnackBar('تم حذف الوصفة بنجاح');
      } else if (response.statusCode == 403) {
        _showSnackBar('رفض الوصول: يمكنك فقط حذف وصفاتك الخاصة', isError: true);
      } else {
        final errorData = json.decode(response.body);
        _showSnackBar('خطأ في حذف الوصفة: ${errorData['message']}', isError: true);
      }
    } catch (e) {
      _showSnackBar('خطأ في حذف الوصفة', isError: true);
    }
  }

  // دالة لتعديل الوصفة الطبية - معدلة بالكامل
  Future<void> updatePrescriptionInOracle(Map<String, dynamic> prescription) async {
    if (!_isMounted) return;
    
    try {
      // استخدام المفاتيح الصحيحة كما يتوقعها الـ API
      final updateData = {
        'PATIENT_ID': prescription['patientId'] ?? '',
        'PATIENT_NAME': prescription['patientName'] ?? '',
        'MEDICINE_NAME': prescription['medicine'] ?? '',
        'QUANTITY': prescription['quantity'] ?? '1',
        'USAGE_TIME': prescription['time'] ?? '',
        'DOCTOR_NAME': _doctorName ?? '',
        'DOCTOR_UID': widget.uid,
        'PRESCRIPTION_DATE': _formatDateForApi(prescription['createdAt']),
      };

      // طباعة البيانات المرسلة للتصحيح
      
      final response = await http.put(
        Uri.parse('$apiBaseUrl/API/prescriptions/${prescription['prescriptionId']}'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: json.encode(updateData),
      );

      // طباعة الاستجابة للتصحيح

      if (response.statusCode == 200) {
        _showSnackBar('تم تحديث الوصفة بنجاح');
        
        // 1. تحديث مباشر في القائمة المحلية
        final int index = prescriptions.indexWhere(
          (p) => p['prescriptionId'] == prescription['prescriptionId']
        );
        
        if (index != -1) {
          _safeSetState(() {
            prescriptions[index] = {
              ...prescriptions[index],
              'medicine': prescription['medicine'],
              'quantity': prescription['quantity'],
              'time': prescription['time'],
              'createdAt': DateTime.now().toIso8601String(),
            };
          });
        }
        
        // 2. تحديث القائمة من الخادم للتأكد من المزامنة
        if (selectedPatientIndex != null) {
          final foundPatient = foundPatients[selectedPatientIndex!];
          await fetchPatientPrescriptions(_getPatientIdNumber(foundPatient));
        }
      } else if (response.statusCode == 403) {
        _showSnackBar('رفض الوصول: يمكنك فقط تحديث وصفاتك الخاصة', isError: true);
      } else {
        try {
          final errorData = json.decode(response.body);
          _showSnackBar('خطأ في تحديث الوصفة: ${errorData['message']}', isError: true);
        } catch (e) {
          _showSnackBar('خطأ في تحديث الوصفة', isError: true);
        }
      }
      
    } catch (e) {
      _showSnackBar('خطأ في الشبكة: ${e.toString()}', isError: true);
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
        title: Text('Edit Prescription'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: medicineController,
                decoration: InputDecoration(
                  labelText: 'Medicine Name',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: quantityController,
                decoration: InputDecoration(
                  labelText: 'Quantity',
                  border: const OutlineInputBorder(),
                  hintText: 'e.g. 30 capsules',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: timeController,
                decoration: InputDecoration(
                  labelText: 'Usage Time',
                  border: const OutlineInputBorder(),
                  hintText: 'e.g. Twice daily after meals',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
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
            child: Text('Save Changes'),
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
    if (selectedPatientIndex == null || tempMedicines.isEmpty) return;
    final foundPatient = foundPatients[selectedPatientIndex!];

    try {
      final cairoFont = pw.Font.ttf(
        await rootBundle.load('assets/Cairo-Regular.ttf'),
      );
      
      final cairoBoldFont = pw.Font.ttf(
        await rootBundle.load('assets/Cairo-Regular.ttf'),
      );

      // تحميل الشعار
      final logoImage = pw.MemoryImage(
        (await rootBundle.load('assets/aauplogo.png')).buffer.asUint8List(),
      );

      final pdf = pw.Document();
      final now = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
      final patientName = _getPatientName(foundPatient);
      _getPatientAge(foundPatient);
      final patientId = _getPatientIdNumber(foundPatient);

      pdf.addPage(
        pw.Page(
          margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          theme: pw.ThemeData.withFont(
            base: cairoFont,
            bold: cairoBoldFont,
          ),
          build: (pw.Context context) {
            return pw.Directionality(
              textDirection: pw.TextDirection.rtl,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  // شعار الجامعة مع المعلومات
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      // اليسار: العربية
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text(
                            'الجامعة العربية الامريكية',
                            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                          ),
                          pw.Text(
                            'كلية طب الاسنان',
                            style: pw.TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                      // المنتصف: الشعار
                      pw.Image(logoImage, width: 80, height: 80),
                      // اليمين: الإنجليزية
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Arab American University',
                            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                          ),
                          pw.Text(
                            'Faculty of Dentistry',
                            style: pw.TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 12),
                  
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        now,
                        style: pw.TextStyle(
                          fontSize: 12,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        'Prescription',
                        style: pw.TextStyle(
                          fontSize: 22,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Container(
                    height: 2,
                    color: PdfColors.grey400,
                    margin: const pw.EdgeInsets.only(bottom: 14),
                  ),

                  pw.Text(
                    'Patient Details',
                    style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Divider(color: PdfColors.grey300),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Text('• Patient: $patientName'),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Text('• ID: $patientId'),
                  ),
                  pw.SizedBox(height: 12),

                  pw.Text(
                    'Medications',
                    style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Divider(color: PdfColors.grey300),
                  if (tempMedicines.isNotEmpty)
                    pw.TableHelper.fromTextArray(
                      border: pw.TableBorder.symmetric(
                        inside: const pw.BorderSide(color: PdfColors.grey300),
                        outside: const pw.BorderSide(color: PdfColors.grey300),
                      ),
                      cellAlignment: pw.Alignment.centerRight,
                      cellStyle: pw.TextStyle(fontSize: 12),
                      cellAlignments: {
                        0: pw.Alignment.centerRight,
                        1: pw.Alignment.center,
                        2: pw.Alignment.centerRight,
                      },
                      headerAlignments: {
                        0: pw.Alignment.centerRight,
                        1: pw.Alignment.center,
                        2: pw.Alignment.centerRight,
                      },
                      headers: const ['Frequency', 'Qty', 'Medicine'],
                      data: tempMedicines.map((med) {
                        return [
                          med['time'] ?? '',
                          med['quantity'] ?? '',
                          med['medicine'] ?? '',
                        ];
                      }).toList(),
                      headerStyle: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 12,
                      ),
                    )
                  else
                    pw.Text(
                      'No medications',
                      style: pw.TextStyle(color: PdfColors.grey600),
                    ),

                  pw.SizedBox(height: 18),
                  pw.Divider(color: PdfColors.grey300),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'Prescribing Doctor',
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    _doctorName ?? 'Doctor',
                    style: pw.TextStyle(fontSize: 12),
                  ),
                ],
              ),
            );
          },
        ),
      );

      await Printing.layoutPdf(onLayout: (format) async => pdf.save());
    } catch (e) {
      _showSnackBar('Error generating PDF: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2A7A94);
    const accentColor = Color(0xFF4AB8D8);
    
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
      textDirection: TextDirection.ltr,
      child: Scaffold(
        key: _scaffoldKey,
        drawer: allowedFeatures == null
            ? const Drawer(child: Center(child: CircularProgressIndicator()))
            : DoctorSidebar(
                primaryColor: primaryColor,
                accentColor: accentColor,
                userName: _doctorName ?? '',
                userImageUrl: _doctorImageUrl,
                parentContext: context,
                collapsed: false,
                translate: (ctx, key) => key,
                doctorUid: widget.uid,
                allowedFeatures: allowedFeatures!,
              ),
        appBar: AppBar(
          backgroundColor: primaryColor,
          title: Text('Prescription'),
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
                        'Search patient by name or ID:',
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
                                labelText: 'Patient name or ID',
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
                                      icon: const Icon(Icons.search),
                                      onPressed: searchPatient,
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
                              'Found patients:',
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
                                    'ID: ${_getPatientIdNumber(patient)}',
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
                      
                      if (selectedPatientIndex != null)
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
                                        'Selected Patient:',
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
                                        'ID: ${_getPatientIdNumber(foundPatients[selectedPatientIndex!])}',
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
                        'Select medicine:',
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
                          labelText: 'Search medicine',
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
                          labelText: 'Select medicine',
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
                              labelText: 'Medicine name',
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
                          labelText: 'Quantity (optional)',
                          prefixIcon: const Icon(Icons.format_list_numbered),
                          filled: true,
                          fillColor: Colors.grey[100],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          hintText: 'e.g. 30 capsules',
                        ),
                      ),
                      
                      const SizedBox(height: 12),
                      
                      Text(
                        'When to take the medicine:',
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
                          labelText: 'e.g. Twice daily after meals',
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
                              label: Text('Add Medicine'),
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
                              label: Text('Save Prescription'),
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
                                'Added medicines:',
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
                                          Text('Quantity: ${med['quantity']}'),
                                        Text('Time: ${med['time'] ?? ''}'),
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
                                  label: Text('Print PDF'),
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
                            selectedPatientIndex != null 
                              ? 'Prescriptions for ${_getPatientName(foundPatients[selectedPatientIndex!])}:'
                              : 'Prescriptions History:',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue,
                              fontSize: 16,
                            ),
                          ),
                          if (selectedPatientIndex != null)
                            IconButton(
                              onPressed: () {
                                final patientId = _getPatientIdNumber(foundPatients[selectedPatientIndex!]);
                                fetchPatientPrescriptions(patientId);
                              },
                              icon: const Icon(Icons.refresh),
                              tooltip: 'Refresh',
                            ),
                        ],
                      ),
                      
                      const SizedBox(height: 10),
                      
                      if (prescriptions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Center(
                            child: Text(
                              'No prescriptions found',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      
                      if (prescriptions.isNotEmpty)
                        Text(
                          'Total prescriptions: ${prescriptions.length}',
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
                                    Text('For: ${prescription['patientName']}'),
                                  if (prescription['quantity'] != null && prescription['quantity'] != '1')
                                    Text('Quantity: ${prescription['quantity']}'),
                                  Text('Time: ${prescription['time']}'),
                                  Text('Doctor: ${prescription['doctorName']}'),
                                  if (_isPrescriptionOwner(prescription))
                                    Text('(Your prescription)', style: TextStyle(color: Colors.green, fontSize: 12)),
                                  Text(
                                    'Date: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.parse(prescription['createdAt']))}' ,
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
                                          tooltip: 'Edit Prescription',
                                        ),
                                        IconButton(
                                          onPressed: () {
                                            showDialog(
                                              context: context,
                                              builder: (context) => AlertDialog(
                                                title: Text('Delete Prescription'),
                                                content: Text('Are you sure you want to delete this prescription?'),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(context),
                                                    child: Text('Cancel'),
                                                  ),
                                                  TextButton(
                                                    onPressed: () {
                                                      Navigator.pop(context);
                                                      deletePrescriptionFromOracle(prescription['prescriptionId']);
                                                    },
                                                    child: Text(
                                                      'Delete',
                                                      style: const TextStyle(color: Colors.red),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          },
                                          icon: const Icon(Icons.delete, color: Colors.red),
                                          tooltip: 'Delete Prescription',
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
