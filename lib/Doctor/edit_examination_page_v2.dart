// ignore_for_file: deprecated_member_use, use_build_context_synchronously, avoid_types_as_parameter_names

import 'package:flutter/material.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:convert';
import 'package:dcs/config/api_config.dart';
import 'package:dcs/utils/dental_helpers.dart';
import 'dental_form_table.dart';
import 'ScreeningForm.dart';
import 'initial_examination.dart';

class EditExaminationPageV2 extends StatefulWidget {
  final String examId;
  final Map<String, dynamic>? examinationData; // اختياري الآن
  final Map<String, dynamic> patientData;
  final String patientUid;
  final String doctorId;

  const EditExaminationPageV2({
    super.key,
    required this.examId,
    this.examinationData,
    required this.patientData,
    required this.patientUid,
    required this.doctorId,
  });

  @override
  State<EditExaminationPageV2> createState() => _EditExaminationPageV2State();
}

class _EditExaminationPageV2State extends State<EditExaminationPageV2>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  final ScrollController _scrollController = ScrollController();

  // ========== SCREENING FORM DATA ==========
  Map<String, dynamic>? _screeningData;
  
  // ========== CLINICAL EXAMINATION DATA ==========
  final Map<String, dynamic> _examData = {
    'tmj': 'Normal',
    'lymphNode': 'Normal',
    'patientProfile': 'Straight',
    'lipCompetency': 'Competent',
    'incisalClassification': 'Class I',
    'overjet': 'Normal',
    'overbite': 'Normal',
    'hardPalate': 'Normal',
    'buccalMucosa': 'Normal',
    'floorOfMouth': 'Normal',
    'edentulousRidge': 'Well-developed ridge',
    'periodontalRisk': 'Low',
    'periodontalChart': {
      'Upper right posterior': 0,
      'Upper anterior': 0,
      'Upper left posterior': 0,
      'Lower right posterior': 0,
      'Lower anterior': 0,
      'Lower left posterior': 0,
    },
    'dentalChart': {
      'selectedTeeth': <String>[],
      'teethConditions': <String, List<String>>{},
      'notes': '',
    }
  };

  // ========== DENTAL DATA ==========
  Map<String, Color> _teethColors = {};
  final Map<String, List<String>> _selectedToothConditions = {};
  Map<String, bool> _dentalFormTableData = {};
  String _dentalChartNotes = '';
  final TextEditingController _dentalNotesController = TextEditingController();

  // 🔥 NEW: Bulk selection mode variables
  bool _bulkSelectionMode = false;
  final Set<String> _bulkSelectedTeeth = {};

  double _getResponsiveFontSize({double base = 18, double min = 12}) {
    final width = MediaQuery.of(context).size.width;
    if (width < 400) return min;
    if (width < 600) return (base + min) / 2;
    return base;
  }

  int _calculateAgeInYears(Map<String, dynamic> patient) {
    final birthDate = patient['birthDate'] ?? patient['BIRTHDATE'];
    if (birthDate == null) return 0;
    try {
      final parsed = DateTime.parse(birthDate.toString());
      return DateTime.now().difference(parsed).inDays ~/ 365;
    } catch (_) {
      return 0;
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchExaminationData();
    });
  }

  // ✅ جلب البيانات من الـ API مباشرة
  Future<void> _fetchExaminationData() async {
    try {
      debugPrint('[EDIT V2] ===== FETCHING EXAMINATION DATA =====');
      debugPrint('[EDIT V2] Exam ID: ${widget.examId}');
      
      setState(() {
        _isLoading = true;
      });
      
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/API/examination-full/${widget.examId}'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 15));
      
      debugPrint('[EDIT V2] Response status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        debugPrint('[EDIT V2] Response keys: ${data.keys.toList()}');
        
        // ✅ استخراج البيانات من الرد
        Map<String, dynamic> examDataMap = {};
        Map<String, dynamic> screeningDataMap = {};
        Map<String, dynamic> dentalFormMap = {};
        
        // محاولة استخراج EXAM_DATA
        if (data.containsKey('EXAM_DATA')) {
          final examRaw = data['EXAM_DATA'];
          if (examRaw is String) {
            examDataMap = jsonDecode(examRaw);
          } else if (examRaw is Map) {
            examDataMap = Map<String, dynamic>.from(examRaw);
          }
          debugPrint('[EDIT V2] Found EXAM_DATA with keys: ${examDataMap.keys.toList()}');
        }
        
        // محاولة استخراج SCREENING_DATA
        if (data.containsKey('SCREENING_DATA')) {
          final screeningRaw = data['SCREENING_DATA'];
          if (screeningRaw is String) {
            screeningDataMap = jsonDecode(screeningRaw);
          } else if (screeningRaw is Map) {
            screeningDataMap = Map<String, dynamic>.from(screeningRaw);
          }
          debugPrint('[EDIT V2] Found SCREENING_DATA with keys: ${screeningDataMap.keys.toList()}');
        }
        
        // محاولة استخراج DENTAL_FORM_DATA
        if (data.containsKey('DENTAL_FORM_DATA')) {
          final dentalRaw = data['DENTAL_FORM_DATA'];
          if (dentalRaw is String) {
            dentalFormMap = jsonDecode(dentalRaw);
          } else if (dentalRaw is Map) {
            dentalFormMap = Map<String, dynamic>.from(dentalRaw);
          }
          debugPrint('[EDIT V2] Found DENTAL_FORM_DATA with keys: ${dentalFormMap.keys.toList()}');
        }
        
        // ✅ بديل: إذا كانت البيانات تحت مفتاح examData/screening/dentalFormData
        if (examDataMap.isEmpty && data.containsKey('examData')) {
          final examRaw = data['examData'];
          if (examRaw is String) {
            examDataMap = jsonDecode(examRaw);
          } else if (examRaw is Map) {
            examDataMap = Map<String, dynamic>.from(examRaw);
          }
        }
        
        if (screeningDataMap.isEmpty && data.containsKey('screening')) {
          final screeningRaw = data['screening'];
          if (screeningRaw is String) {
            screeningDataMap = jsonDecode(screeningRaw);
          } else if (screeningRaw is Map) {
            screeningDataMap = Map<String, dynamic>.from(screeningRaw);
          }
        }
        
        if (dentalFormMap.isEmpty && data.containsKey('dentalFormData')) {
          final dentalRaw = data['dentalFormData'];
          if (dentalRaw is String) {
            dentalFormMap = jsonDecode(dentalRaw);
          } else if (dentalRaw is Map) {
            dentalFormMap = Map<String, dynamic>.from(dentalRaw);
          }
        }
        
        debugPrint('[EDIT V2] Final examDataMap keys: ${examDataMap.keys.toList()}');
        debugPrint('[EDIT V2] Final screeningDataMap keys: ${screeningDataMap.keys.toList()}');
        debugPrint('[EDIT V2] Final dentalFormMap keys: ${dentalFormMap.keys.toList()}');
        
        // ✅ تحميل البيانات
        _screeningData = screeningDataMap;
        _loadExamData(examDataMap);
        _loadDentalFormData(dentalFormMap, examDataMap);
        _loadDentalChartData(examDataMap);
        
        // ✅ تحميل الملاحظات
        _dentalChartNotes = _safeToString(data['NOTES']) != '' 
                            ? _safeToString(data['NOTES'])
                            : (_safeToString(data['notes']) != '' 
                              ? _safeToString(data['notes'])
                              : _safeToString(examDataMap['notes']));
        if (_examData['dentalChart'] is Map) {
          (_examData['dentalChart'] as Map)['notes'] = _dentalChartNotes;
        }
        _dentalNotesController.text = _dentalChartNotes;
        
        debugPrint('[EDIT V2] ===== INITIALIZATION COMPLETE =====');
        
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      } else {
        throw Exception('Failed to load examination data: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('[EDIT V2] Error fetching data: $e');
      
      // ✅ محاولة استخدام البيانات المرسلة إذا فشل الـ API
      if (widget.examinationData != null && mounted) {
        debugPrint('[EDIT V2] Falling back to passed examinationData');
        _loadFromPassedData(widget.examinationData!);
      } else if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading examination data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
  
  void _loadFromPassedData(Map<String, dynamic> data) {
    try {
      Map<String, dynamic> examDataMap = {};
      Map<String, dynamic> screeningDataMap = {};
      Map<String, dynamic> dentalFormMap = {};
      
      if (data.containsKey('examData') && data['examData'] is Map) {
        examDataMap = Map<String, dynamic>.from(data['examData']);
      }
      if (data.containsKey('screening') && data['screening'] is Map) {
        screeningDataMap = Map<String, dynamic>.from(data['screening']);
      }
      if (data.containsKey('dentalFormData') && data['dentalFormData'] is Map) {
        dentalFormMap = Map<String, dynamic>.from(data['dentalFormData']);
      }
      
      _screeningData = screeningDataMap;
      _loadExamData(examDataMap);
      _loadDentalFormData(dentalFormMap, examDataMap);
      _loadDentalChartData(examDataMap);
      _dentalChartNotes = _safeToString(data['notes']);
      _dentalNotesController.text = _dentalChartNotes;
      
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[EDIT V2] Error loading passed data: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _loadExamData(Map<String, dynamic> examDataMap) {
    try {
      // Load basic fields
      final fields = ['tmj', 'lymphNode', 'patientProfile', 'lipCompetency', 
        'incisalClassification', 'overjet', 'overbite', 'hardPalate', 
        'buccalMucosa', 'floorOfMouth', 'edentulousRidge', 'periodontalRisk'];
      
      for (final field in fields) {
        if (examDataMap.containsKey(field)) {
          _examData[field] = examDataMap[field];
          debugPrint('[EDIT V2] Loaded $field: ${examDataMap[field]}');
        }
      }
      
      // Load periodontal chart
      if (examDataMap.containsKey('periodontalChart')) {
        final chart = examDataMap['periodontalChart'];
        if (chart is Map) {
          _examData['periodontalChart'] = Map<String, dynamic>.from(chart);
          debugPrint('[EDIT V2] Loaded periodontalChart');
        }
      }
      
      // Load dental chart structure
      if (examDataMap.containsKey('dentalChart')) {
        final chart = examDataMap['dentalChart'];
        if (chart is Map) {
          _examData['dentalChart'] = Map<String, dynamic>.from(chart);
          debugPrint('[EDIT V2] Loaded dentalChart structure');
        }
      }
    } catch (e) {
      debugPrint('[EDIT V2] Error loading exam data: $e');
    }
  }
  
  void _loadDentalFormData(Map<String, dynamic> dentalFormMap, Map<String, dynamic> examDataMap) {
    try {
      if (dentalFormMap.isNotEmpty) {
        _dentalFormTableData.clear();
        dentalFormMap.forEach((key, value) {
          _dentalFormTableData[key] = _isBool(value);
        });
        debugPrint('[EDIT V2] Loaded dental form table: ${_dentalFormTableData.length} items');
      } else if (examDataMap.containsKey('dentalFormTable')) {
        final tableData = examDataMap['dentalFormTable'];
        if (tableData is Map) {
          _dentalFormTableData.clear();
          tableData.forEach((key, value) {
            _dentalFormTableData[key.toString()] = _isBool(value);
          });
          debugPrint('[EDIT V2] Loaded dental form table from examData: ${_dentalFormTableData.length} items');
        }
      }
    } catch (e) {
      debugPrint('[EDIT V2] Error loading dental form data: $e');
    }
  }

  void _loadDentalChartData(Map<String, dynamic> examDataMap) {
    try {
      debugPrint('[EDIT V2] === LOADING DENTAL CHART DATA ===');
      
      var dentalChartData = examDataMap['dentalChart'] ?? {};
      
      if (dentalChartData is String) {
        try {
          dentalChartData = jsonDecode(dentalChartData);
        } catch (_) {}
      }
      
      if (dentalChartData is Map) {
        // Load selected teeth
        var selectedTeeth = dentalChartData['selectedTeeth'] ?? [];
        if (selectedTeeth is List) {
          final selectedSet = <String>{...selectedTeeth.map((e) => e.toString())};
          _examData['dentalChart']['selectedTeeth'] = selectedSet.toList();
          debugPrint('[EDIT V2] Loaded selectedTeeth: ${_examData['dentalChart']['selectedTeeth']}');
        }
        
        // Load teeth conditions
        var teethConditions = dentalChartData['teethConditions'] ?? {};
        
        if (teethConditions is String) {
          try {
            teethConditions = jsonDecode(teethConditions);
          } catch (_) {}
        }
        
        if (teethConditions is Map) {
          _selectedToothConditions.clear();
          teethConditions.forEach((tooth, diseases) {
            final toothStr = tooth.toString();
            final diseasesList = diseases is List
                ? List<String>.from(diseases.map((e) => e.toString()))
                : (diseases is String ? [diseases] : [diseases.toString()]);
            _selectedToothConditions[toothStr] = diseasesList;
            
            final color = colorForDiseaseList(diseasesList);
            if (color != null) {
              _teethColors[toothStr] = color;
            }
          });
          _examData['dentalChart']['teethConditions'] = _selectedToothConditions;
          debugPrint('[EDIT V2] Loaded ${_selectedToothConditions.length} teeth with conditions');
        }
        
        // Load notes
        if (dentalChartData.containsKey('notes')) {
          _dentalChartNotes = _safeToString(dentalChartData['notes']);
          if (_examData['dentalChart'] is Map) {
            (_examData['dentalChart'] as Map)['notes'] = _dentalChartNotes;
          }
          _dentalNotesController.text = _dentalChartNotes;
        }
      }
    } catch (e) {
      debugPrint('[EDIT V2] Error loading dental chart: $e');
    }
  }

  bool _isBool(dynamic value) {
    if (value is bool) return value;
    if (value == true || value == 1) return true;
    return false;
  }

  /// ✅ استخراج النص من أي قيمة بشكل آمن (معالجة [object Object])
  String _safeToString(dynamic value) {
    if (value == null) return '';
    
    // إذا كانت String بالفعل
    if (value is String) {
      final trimmed = value.trim();
      // تحقق مما إذا كانت تحتوي على [object Object]
      if (trimmed == '[object Object]' || trimmed.toLowerCase() == 'null') {
        return '';
      }
      return trimmed;
    }
    
    // معالجة الـ Map/Objects
    if (value is Map) {
      // محاولة استخراج نص من داخل الـ object
      if (value.containsKey('text') && value['text'] != null) {
        return value['text'].toString().trim();
      }
      if (value.containsKey('value') && value['value'] != null) {
        return value['value'].toString().trim();
      }
      if (value.containsKey('notes') && value['notes'] != null) {
        return value['notes'].toString().trim();
      }
      // إذا كان الـ map خالهً أو يحتوي على object notes
      return '';
    }
    
    // معالجة List
    if (value is List) {
      if (value.isEmpty) return '';
      return value.join(', ').trim();
    }
    
    // للقيم الأخرى (numbers, objects، إلخ)
    try {
      final str = value.toString().trim();
      // تحقق من الحالات الشائعة للـ objects
      if (str == '[object Object]' || str == '{}' || str.toLowerCase() == 'null') {
        debugPrint('[SAFE_TO_STRING] Detected [object Object], returning empty string');
        return '';
      }
      // تحقق من أن النص صحيح
      if (str.isEmpty) return '';
      return str;
    } catch (e) {
      debugPrint('[SAFE_TO_STRING] Error: $e');
      return '';
    }
  }

  void _updateTeethConditions() {
    if (_examData['dentalChart'] != null && _examData['dentalChart'] is Map) {
      final Map<String, dynamic> dentalChart = _examData['dentalChart'];
      final Map<String, List<String>> teethConditions = {};
      
      _selectedToothConditions.forEach((tooth, diseases) {
        final sanitized = sanitizeDiseaseList(diseases);
        if (sanitized.isNotEmpty) {
          teethConditions[tooth] = sanitized;
        }
      });
      
      dentalChart['teethConditions'] = teethConditions;
      dentalChart['notes'] = _dentalChartNotes;
    }
  }

  Future<void> _submitChanges() async {
    setState(() => _isLoading = true);
    try {
      _updateTeethConditions();
      
      // Update dental form table in exam data
      _examData['dentalFormTable'] = _dentalFormTableData;
      
      // ✅ FIXED: Ensure dentalChart.notes is ALWAYS a clean plain String
      if (_examData['dentalChart'] is Map) {
        final Map dental = (_examData['dentalChart'] as Map);
        
        // Get the notes value from either dental['notes'] or _dentalChartNotes
        final dynamic existingNotes = dental['notes'] ?? _dentalChartNotes;
        
        // Convert to string safely - this ensures [object Object] becomes empty string
        final String sanitized = _safeToString(existingNotes);
        
        // Ensure it's always a plain string (never an object)
        dental['notes'] = sanitized;
        _dentalChartNotes = sanitized;
        
        debugPrint('[SUBMIT] Dental notes saved as: "$sanitized"');
      }
      
      final payload = {
        'exam_id': widget.examId,
        'patient_uid': widget.patientUid,
        'doctor_id': widget.doctorId,
        'exam_date': DateTime.now().toIso8601String(),
        'exam_data': jsonEncode(_examData),
        'screening_data': jsonEncode(_screeningData ?? {}),
        'dental_form_data': jsonEncode(_dentalFormTableData),
        'notes': _dentalChartNotes,
        // server expects dentalChartNotes in some endpoints - include it to be safe
        'dentalChartNotes': _dentalChartNotes,
      };
      
      debugPrint('[EDIT V2] Sending PUT to ${ApiConfig.baseUrl}/API/examinations/${widget.examId}');
      debugPrint('[EDIT V2] Screening data keys: ${_screeningData?.keys.toList()}');
      
      final response = await http.put(
        Uri.parse('${ApiConfig.baseUrl}/API/examinations/${widget.examId}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );
      
      debugPrint('[EDIT V2] Response: ${response.statusCode}');
      debugPrint('[EDIT V2] Response body: ${response.body}');
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(children: [
              Icon(Icons.check_circle, color: Colors.white), 
              SizedBox(width: 12), 
              Text('Saved successfully')
            ]),
            backgroundColor: Color(0xFF4CAF50),
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.of(context).pop({'success': true});
      } else {
        throw Exception('Server error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      debugPrint('[EDIT V2] Error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'), 
          backgroundColor: Colors.red, 
          duration: const Duration(seconds: 3)
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.dispose();
    _dentalNotesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const mainColor = Color(0xFF2A7A94);
    return Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: const InputDecorationTheme(
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: Color(0xFF2A7A94), width: 2),
          ),
          border: OutlineInputBorder(),
          focusColor: Color(0xFF2A7A94),
        ),
        colorScheme: Theme.of(context).colorScheme.copyWith(primary: mainColor),
      ),
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: mainColor,
          foregroundColor: Colors.white,
          title: const Text('Edit Examination', style: TextStyle(color: Colors.white)),
          centerTitle: true,
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'Screening Form'), 
              Tab(text: 'Clinical Examination')
            ],
            indicatorColor: Colors.white,
          ),
        ),
        body: Stack(
          children: [
            TabBarView(
              controller: _tabController,
              children: [
                ScreeningForm(
                  patientData: widget.patientData,
                  age: _calculateAgeInYears(widget.patientData),
                  initialData: _screeningData,
                  onSave: (data) {
                    setState(() {
                      _screeningData = data;
                    });
                  },
                ),
                _buildClinicalExaminationTab(),
              ],
            ),
            if (_isLoading) 
              const Positioned.fill(
                child: Center(
                  child: CircularProgressIndicator(
                    color: Colors.white, 
                    backgroundColor: Colors.black26
                  ),
                ),
              ),
          ],
        ),
        bottomNavigationBar: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey, 
                    foregroundColor: Colors.white
                  ),
                  child: const Text(
                    'Cancel', 
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submitChanges,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2A7A94), 
                    foregroundColor: Colors.white
                  ),
                  child: const Text(
                    'Save Changes', 
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== CLINICAL EXAMINATION TAB ====================
  
  Widget _buildClinicalExaminationTab() {
    final chart = _examData['dentalChart'];
    final selectedTeeth = (chart is Map && chart['selectedTeeth'] is List) 
        ? (chart['selectedTeeth'] as List).map((e) => e.toString()).toList() 
        : <String>[];
    
    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPatientInfo(),
          _buildSection('Extraoral Examination', [
            _buildRadioGroup(
              title: 'TMJ',
              options: ['Normal', 'Deviation of mandible', 'Tenderness on palpation', 'Clicking sounds'],
              key: 'tmj',
            ),
            _buildRadioGroup(
              title: 'Lymph node of head and neck',
              options: ['Normal', 'Tender', 'Enlarged'],
              key: 'lymphNode',
            ),
            _buildRadioGroup(
              title: 'Patient profile',
              options: ['Straight', 'Convex', 'Concave'],
              key: 'patientProfile',
            ),
            _buildRadioGroup(
              title: 'Lip Competency',
              options: ['Competent', 'Incompetent', 'Potentially competent'],
              key: 'lipCompetency',
            ),
          ]),
          _buildSection('Intraoral Examination', [
            _buildRadioGroup(
              title: 'Incisal classification',
              options: ['Class I', 'Class II Div 1', 'Class II Div 2', 'Class III'],
              key: 'incisalClassification',
            ),
            _buildRadioGroup(
              title: 'Overjet',
              options: ['Normal', 'Increased', 'Decreased'],
              key: 'overjet',
            ),
            _buildRadioGroup(
              title: 'Overbite',
              options: ['Normal', 'Increased', 'Decreased'],
              key: 'overbite',
            ),
          ]),
          _buildSection('Soft Tissue Examination', [
            _buildRadioGroup(
              title: 'Hard Palate',
              options: ['Normal', 'Tori', 'Stomatitis', 'Ulcers', 'Red lesions'],
              key: 'hardPalate',
            ),
            _buildRadioGroup(
              title: 'Buccal mucosa',
              options: ['Normal', 'Pigmentation', 'Ulceration', 'Linea alba'],
              key: 'buccalMucosa',
            ),
            _buildRadioGroup(
              title: 'Floor of mouth',
              options: ['Normal', 'High frenum', 'Wharton\'s duct stenosis'],
              key: 'floorOfMouth',
            ),
            _buildRadioGroup(
              title: 'In full edentulous Arch the ridge is',
              options: ['Flappy', 'Severely resorbed', 'Well-developed ridge'],
              key: 'edentulousRidge',
            ),
          ]),
          _buildSection('Periodontal Chart (BPE)', [
            _buildPeriodontalChart(),
          ]),
          _buildSection('Dental Chart', [
            _buildDentalChart(selectedTeeth),
          ]),
          _buildDentalNotesSection(),
          const SizedBox(height: 16),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Dental Form Table',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: _getResponsiveFontSize(base: 16, min: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    DentalFormTable(
                      initialData: _dentalFormTableData.isNotEmpty ? _dentalFormTableData : null,
                      onChanged: (data) {
                        setState(() {
                          _dentalFormTableData = data;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPatientInfo() {
    final p = widget.patientData;

    final firstName = (p['FIRSTNAME'] ?? p['firstName'] ?? '').toString().trim();
    final fatherName = (p['FATHERNAME'] ?? p['fatherName'] ?? '').toString().trim();
    final grandFatherName = (p['GRANDFATHERNAME'] ?? p['grandFatherName'] ?? p['grandfatherName'] ?? '').toString().trim();
    final familyName = (p['FAMILYNAME'] ?? p['familyName'] ?? '').toString().trim();
    final fullName = [firstName, fatherName, grandFatherName, familyName]
        .join(' ')
        .replaceAll(RegExp(' +'), ' ')
        .trim();
    final fontSize = _getResponsiveFontSize(base: 16, min: 11);
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (fullName.isNotEmpty)
              Text(
                'اسم المريض: $fullName',
                style: TextStyle(fontSize: fontSize),
              ),
            if (_calculateAgeInYears(p) > 0)
              Text(
                'العمر: ${_calculateAgeInYears(p)}',
                style: TextStyle(fontSize: fontSize),
              ),
            if (p['GENDER'] != null || p['gender'] != null)
              Text(
                'الجنس: ${p['GENDER'] ?? p['gender']}',
                style: TextStyle(fontSize: fontSize),
              ),
            if (p['PHONE'] != null || p['phone'] != null)
              Text(
                'رقم الهاتف: ${p['PHONE'] ?? p['phone']}',
                style: TextStyle(fontSize: fontSize),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: _getResponsiveFontSize(base: 18, min: 12),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRadioGroup({
    required String title,
    required List<String> options,
    required String key,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: _getResponsiveFontSize(base: 16, min: 11),
          ),
        ),
        const SizedBox(height: 8),
        ...options.map((option) => Container(
          constraints: const BoxConstraints(minHeight: 48),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => setState(() => _examData[key] = option),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Radio<String>(
                        value: option,
                        groupValue: _examData[key] as String? ?? '',
                        activeColor: const Color(0xFF2A7A94),
                        onChanged: (v) => setState(() => _examData[key] = v!),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        option,
                        style: TextStyle(
                          fontSize: _getResponsiveFontSize(base: 16, min: 11),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        )),
      ],
    );
  }

  Widget _buildPeriodontalChart() {
    return Column(
      children: [
        ...(_examData['periodontalChart'] as Map<String, dynamic>).entries.map((entry) => Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.key,
                  style: TextStyle(
                    fontSize: _getResponsiveFontSize(base: 16, min: 11),
                  ),
                ),
                Row(
                  children: List.generate(5, (index) => Expanded(
                    child: RadioListTile<int>(
                      title: Text(
                        '$index',
                        style: TextStyle(
                          fontSize: _getResponsiveFontSize(base: 16, min: 11),
                        ),
                      ),
                      value: index,
                      groupValue: entry.value as int? ?? 0,
                      activeColor: const Color(0xFF2A7A94),
                      onChanged: (v) => v != null 
                          ? setState(() => _examData['periodontalChart'][entry.key] = v) 
                          : null,
                    ),
                  )),
                ),
              ],
            ),
          ),
        )),
        _buildRadioGroup(
          title: 'The periodontal risk assessment',
          options: ['Low', 'Moderate', 'High'],
          key: 'periodontalRisk',
        ),
      ],
    );
  }

  Widget _buildDentalChart(List<String> selectedTeeth) {
    final toothConditions = toothConditionMapFrom(_examData['dentalChart']['teethConditions']);
    return Column(
      children: [
        // 🔥 NEW: Bulk selection controls
        if (_bulkSelectionMode)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              border: Border.all(color: Colors.blue),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                Text(
                  'تم تحديد ${_bulkSelectedTeeth.length} سن',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _bulkSelectedTeeth.isEmpty
                          ? null
                          : () => _applyBulkDiseases(),
                      icon: const Icon(Icons.check),
                      label: const Text('تعيين مرض'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          _bulkSelectionMode = false;
                          _bulkSelectedTeeth.clear();
                        });
                      },
                      icon: const Icon(Icons.close),
                      label: const Text('إلغاء'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        else
          ElevatedButton.icon(
            onPressed: () {
              setState(() {
                _bulkSelectionMode = true;
                _bulkSelectedTeeth.clear();
              });
            },
            icon: const Icon(Icons.select_all),
            label: const Text('اختر عدة أسنان'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
          ),
        const SizedBox(height: 16),
        SizedBox(
          height: 600,
          child: FittedBox(
            fit: BoxFit.contain,
            child: TeethSelector(
              age: _calculateAgeInYears(widget.patientData),
              bulkSelectionMode: _bulkSelectionMode,
              bulkSelectedTeeth: _bulkSelectedTeeth,
              onBulkToothSelect: _bulkSelectionMode
                  ? (tooth) {
                      setState(() {
                        if (_bulkSelectedTeeth.contains(tooth)) {
                          _bulkSelectedTeeth.remove(tooth);
                        } else {
                          _bulkSelectedTeeth.add(tooth);
                        }
                      });
                    }
                  : null,
              onChange: (teeth) => _updateDentalChart(teeth.cast<String>()),
              onDiseaseChange: (tooth, diseases) => setState(() {
                if (diseases.isEmpty) {
                  _selectedToothConditions.remove(tooth);
                } else {
                  _selectedToothConditions[tooth] = diseases;
                }
                if (_examData['dentalChart'] is Map) {
                  (_examData['dentalChart'] as Map)['teethConditions'] = _selectedToothConditions;
                }
              }),
              initiallySelected: selectedTeeth,
              colorized: Map<String, Color>.from(_teethColors),
              onColorUpdate: (colors) => setState(() => _teethColors = Map<String, Color>.from(colors)),
              textStyle: TextStyle(fontSize: _getResponsiveFontSize(base: 16, min: 11)),
              toothConditions: toothConditions,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _buildTeethConditionsLegend(),
        const SizedBox(height: 16),
        if (toothConditions.isNotEmpty) ...[
          _buildToothConditionSummary(toothConditions),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  // 🔥 NEW: Apply disease to multiple selected teeth
  Future<void> _applyBulkDiseases() async {
    if (_bulkSelectedTeeth.isEmpty) return;

    final availableOptions = availableDiseaseOptions([]);
    final selected = <String>{};

    final List<String>? result = await showDialog<List<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('اختر المرض لتعيينه'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: availableOptions.map((option) {
                final isChecked = selected.contains(option);
                return CheckboxListTile(
                  value: isChecked,
                  title: Text(option),
                  onChanged: (value) {
                    setState(() {
                      if (value == true) {
                        selected.clear();
                        selected.add(option);
                      } else {
                        selected.remove(option);
                      }
                    });
                  },
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(selected.toList()),
              child: const Text('تم'),
            ),
          ],
        ),
      ),
    );

    if (result == null || result.isEmpty) return;

    // Apply the disease to all selected teeth
    setState(() {
      final disease = result.first;
      for (final tooth in _bulkSelectedTeeth) {
        _selectedToothConditions[tooth] = [disease];
      }

      // Update colors
      final color = colorForDiseaseList([disease]);
      if (color != null) {
        for (final tooth in _bulkSelectedTeeth) {
          _teethColors[tooth] = color;
        }
      }

      // Update dentalChart
      if (_examData['dentalChart'] is Map) {
        (_examData['dentalChart'] as Map)['teethConditions'] = _selectedToothConditions;
      }

      // Exit bulk selection mode
      _bulkSelectionMode = false;
      _bulkSelectedTeeth.clear();
    });
  }

  Widget _buildTeethConditionsLegend() {
    final conditions = diseaseColorPalette;
    final fontSize = _getResponsiveFontSize(base: 14, min: 10);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: conditions.entries.map((entry) => Container(
          margin: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: entry.value,
                  border: Border.all(color: Colors.grey),
                ),
              ),
              const SizedBox(width: 8),
              Text(entry.key, style: TextStyle(fontSize: fontSize)),
            ],
          ),
        )).toList(),
      ),
    );
  }

  Widget _buildToothConditionSummary(Map<String, List<String>> conditions) {
    final entries = conditions.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    if (entries.isEmpty) return const SizedBox.shrink();
    
    final fontSize = _getResponsiveFontSize(base: 13, min: 10);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Teeth Conditions',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: _getResponsiveFontSize(base: 15, min: 11),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: entries.map((entry) {
            final summary = entry.value.join(', ');
            return Chip(
              backgroundColor: Colors.grey.shade100,
              label: Text('${entry.key}: $summary', style: TextStyle(fontSize: fontSize)),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildDentalNotesSection() {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dental Chart Notes (Optional):',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: _getResponsiveFontSize(base: 15, min: 11),
                ),
              ),
              const SizedBox(height: 4),
              TextFormField(
                controller: _dentalNotesController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'Enter any notes related to the dental chart...',
                ),
                onChanged: (val) {
                  setState(() {
                    _dentalChartNotes = val;
                    if (_examData['dentalChart'] != null && _examData['dentalChart'] is Map) {
                      (_examData['dentalChart'] as Map)['notes'] = val;
                    }
                  });
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _updateDentalChart(List<String> selectedTeeth) {
    setState(() {
      if (_examData['dentalChart'] == null || _examData['dentalChart'] is! Map) {
        _examData['dentalChart'] = <String, dynamic>{
          'selectedTeeth': <String>[],
          'teethConditions': <String, List<String>>{},
          'notes': _dentalChartNotes,
        };
      }
      final Map<String, dynamic> dentalChart = _examData['dentalChart'] as Map<String, dynamic>;
      final Set<String> selectedSet = <String>{...selectedTeeth.map((t) => t.toString())};
      dentalChart['selectedTeeth'] = selectedSet.toList();

      final Map<String, List<String>> teethConditions = {};
      for (final tooth in selectedSet) {
        if (_selectedToothConditions.containsKey(tooth) && _selectedToothConditions[tooth]!.isNotEmpty) {
          teethConditions[tooth] = List<String>.from(_selectedToothConditions[tooth]!);
        } else {
          teethConditions[tooth] = <String>[];
        }
      }
      _teethColors.removeWhere((key, _) => !selectedSet.contains(key));
      dentalChart['teethConditions'] = teethConditions;
    });
  }
}