// ignore_for_file: deprecated_member_use, empty_catches, use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'dart:convert';
import 'package:path_drawing/path_drawing.dart';
import 'package:xml/xml.dart';
import 'svg.dart';
import 'assign_patients_to_student_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dental_form_table.dart';
import 'ScreeningForm.dart';
import 'package:dcs/config/api_config.dart';
import 'package:dcs/utils/dental_helpers.dart';

class InitialExamination extends StatefulWidget {
  final Map<String, dynamic>? patientData;
  final int? age;
  final String doctorId;
  final String patientId;
  final Map<String, dynamic>? examinationData;
  final bool isEditMode;
  final String? existingExamId;

  const InitialExamination({
    super.key,
    this.patientData,
    this.age,
    required this.doctorId,
    required this.patientId,
    this.examinationData,
    this.isEditMode = false,
    this.existingExamId,
  });

  @override
  State<InitialExamination> createState() => _InitialExaminationState();
}

class _InitialExaminationState extends State<InitialExamination>
    with SingleTickerProviderStateMixin {
  Map<String, bool> _dentalFormTableData = {};
  String _dentalChartNotes = '';
  late TabController _tabController;
  
  // 🔥 NEW: Bulk selection mode variables
  bool _bulkSelectionMode = false;
  final Set<String> _bulkSelectedTeeth = {};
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
    }
  };

  Map<String, Color> _teethColors = {};
  final Map<String, List<String>> _selectedToothConditions = {};
  Map<String, dynamic>? _screeningData;
  String? _loadedExamId;

  String get _localExamDataKey {
    final id = widget.patientId.isNotEmpty ? widget.patientId : 'default';
    return 'initial_exam_data_$id';
  }

  String get _localScreeningDataKey {
    final id = widget.patientId.isNotEmpty ? widget.patientId : 'default';
    return 'initial_screening_data_$id';
  }

  // 🔥 NEW: دالة لتحميل بيانات الفحص في نمط التعديل
  Future<void> _loadExaminationDataForEdit() async {
    try {
      if (widget.examinationData == null || widget.examinationData!.isEmpty) {
        return;
      }

      final oldExam = widget.examinationData!;

      // تحميل dentalFormTableData
      if (_dentalFormTableData.isEmpty) {
        final sourceTable =
            _extractDentalFormTable(oldExam['dentalFormTable']) ??
                _extractDentalFormTable(oldExam['dentalFormData']) ??
                _extractDentalFormTable(oldExam['dental_form_data']) ??
                _extractDentalFormTableFromMap(oldExam) ??
                _extractDentalFormTable((oldExam['examData'] is Map)
                    ? (oldExam['examData'] as Map)['dentalFormTable']
                    : null) ??
                _extractDentalFormTable((oldExam['examData'] is Map)
                    ? (oldExam['examData'] as Map)['dentalFormData']
                    : null) ??
                _extractDentalFormTable((oldExam['examData'] is Map)
                    ? (oldExam['examData'] as Map)['dental_form_data']
                    : null) ??
                (oldExam['examData'] is Map
                    ? _extractDentalFormTableFromMap(oldExam['examData'] as Map)
                    : null);
        if (sourceTable != null) {
          _dentalFormTableData = sourceTable;
        }
      }

      // تحميل معلومات الفحص الأخرى
      if (oldExam.isNotEmpty) {
        setState(() {
          oldExam.forEach((key, value) {
            if (_examData.containsKey(key)) {
              _examData[key] = value;
            }
          });

          // معالجة dentalChart
          if (oldExam['dentalChart'] != null && oldExam['dentalChart'] is Map) {
            final chart = Map<String, dynamic>.from(oldExam['dentalChart']);
            List<String> selectedTeeth = [];
            if (chart['selectedTeeth'] != null &&
                chart['selectedTeeth'] is List) {
              selectedTeeth = List<String>.from(
                  chart['selectedTeeth'].map((e) => e.toString()));
            }
            final teethConditions =
                toothConditionMapFrom(chart['teethConditions']);
            _teethColors = {};
            teethConditions.forEach((tooth, diseases) {
              final color = colorForDiseaseList(diseases);
              if (color != null) {
                _teethColors[tooth] = color;
              }
            });
            _selectedToothConditions.clear();
            for (final entry in teethConditions.entries) {
              _selectedToothConditions[entry.key] = entry.value;
            }
            _examData['dentalChart'] = {
              'selectedTeeth': selectedTeeth,
              'teethConditions': teethConditions,
            };
          }

          // معالجة periodontalChart
          if (oldExam['periodontalChart'] != null &&
              oldExam['periodontalChart'] is Map) {
            _examData['periodontalChart'] =
                Map<String, dynamic>.from(oldExam['periodontalChart']);
          }
        });
      }

      if (oldExam['screening'] != null) {
        setState(() {
          _screeningData = oldExam['screening'] as Map<String, dynamic>;
        });
      }

      _onExamChanged();
    } catch (e) {
      // ignore: avoid_print
      print('Error loading examination data for edit: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadTabIndex();
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        _saveTabIndex(_tabController.index);
      }
    });

    // 🔥 FIXED: في نمط التعديل، استخدم البيانات المُرسلة مباشرة
    if (widget.isEditMode) {
      _loadExaminationDataForEdit();
    } else {
      // في نمط الإضافة الجديدة، حمّل من localStorage ثم من الـ API
      _loadLocalExamData();
      _loadPreviousExaminationIfExists();
    }

    if (_dentalFormTableData.isEmpty && widget.examinationData != null) {
      final sourceMap = widget.examinationData!;
      final sourceTable =
          _extractDentalFormTable(sourceMap['dentalFormTable']) ??
              _extractDentalFormTable(sourceMap['dentalFormData']) ??
              _extractDentalFormTable(sourceMap['dental_form_data']) ??
              _extractDentalFormTableFromMap(sourceMap) ??
              _extractDentalFormTable((sourceMap['examData'] is Map)
                  ? (sourceMap['examData'] as Map)['dentalFormTable']
                  : null) ??
              _extractDentalFormTable((sourceMap['examData'] is Map)
                  ? (sourceMap['examData'] as Map)['dentalFormData']
                  : null) ??
              _extractDentalFormTable((sourceMap['examData'] is Map)
                  ? (sourceMap['examData'] as Map)['dental_form_data']
                  : null) ??
              (sourceMap['examData'] is Map
                  ? _extractDentalFormTableFromMap(sourceMap['examData'] as Map)
                  : null);
      if (sourceTable != null) {
        _dentalFormTableData = sourceTable;
      }
    }

    if (widget.examinationData != null) {
      final Map<String, dynamic> oldExam = widget.examinationData!;
      if (oldExam.isNotEmpty) {
        oldExam.forEach((key, value) {
          if (_examData.containsKey(key)) {
            _examData[key] = value;
          }
        });
        if (oldExam['dentalChart'] != null && oldExam['dentalChart'] is Map) {
          final Map<String, dynamic> chart =
              Map<String, dynamic>.from(oldExam['dentalChart']);
          List<String> selectedTeeth = [];
          if (chart['selectedTeeth'] != null &&
              chart['selectedTeeth'] is List) {
            selectedTeeth = List<String>.from(
                chart['selectedTeeth'].map((e) => e.toString()));
          }
          final teethConditions =
              toothConditionMapFrom(chart['teethConditions']);
          _teethColors = {};
          teethConditions.forEach((tooth, diseases) {
            final color = colorForDiseaseList(diseases);
            if (color != null) {
              _teethColors[tooth] = color;
            }
          });
          _selectedToothConditions.clear();
          for (final entry in teethConditions.entries) {
            _selectedToothConditions[entry.key] = entry.value;
          }
          _examData['dentalChart'] = {
            'selectedTeeth': selectedTeeth,
            'teethConditions': teethConditions,
          };
        }
        if (oldExam['periodontalChart'] != null &&
            oldExam['periodontalChart'] is Map) {
          _examData['periodontalChart'] =
              Map<String, dynamic>.from(oldExam['periodontalChart']);
        }
      }
    } else if (widget.patientData != null &&
        widget.patientData!['dentalChart'] != null) {
      final dentalChart =
          widget.patientData!['dentalChart'] as Map<String, dynamic>?;
      if (dentalChart != null) {
        final selectedTeeth = dentalChart['selectedTeeth'] as List<dynamic>?;
        if (selectedTeeth != null) {
          _examData['dentalChart']['selectedTeeth'] =
              selectedTeeth.map((e) => e.toString()).toList();
        }
        final conditionsMap =
            toothConditionMapFrom(dentalChart['teethConditions']);
        if (conditionsMap.isNotEmpty) {
          _selectedToothConditions.clear();
          conditionsMap.forEach((key, diseases) {
            _selectedToothConditions[key] = diseases;
            final color = colorForDiseaseList(diseases);
            if (color != null) {
              _teethColors[key] = color;
            }
          });
        }
      }
    }
  }

  Future<void> _loadPreviousExaminationIfExists() async {
    try {
      final response = await http.get(Uri.parse(
          '${ApiConfig.baseUrl}/API/examinations/${widget.patientId}'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final String? loadedExamId = _extractExamIdFromResponse(data);
        if (data['examData'] != null) {
          final loadedExamData = data['examData'] as Map<String, dynamic>;
          List<String> loadedSelectedTeeth = [];
          Map<String, Color> loadedTeethColors = {};
          Map<String, List<String>> loadedTeethConditions = {};
          if (loadedExamData['dentalChart'] != null &&
              loadedExamData['dentalChart'] is Map) {
            final dentalChart = loadedExamData['dentalChart'] as Map;
            if (dentalChart['selectedTeeth'] is List) {
              loadedSelectedTeeth = (dentalChart['selectedTeeth'] as List)
                  .map((e) => e.toString())
                  .toList();
            }
            if (dentalChart['teethConditions'] != null) {
              loadedTeethConditions =
                  toothConditionMapFrom(dentalChart['teethConditions']);
              final tempColors = <String, Color>{};
              loadedTeethConditions.forEach((key, diseases) {
                final color = colorForDiseaseList(diseases);
                if (color != null) {
                  tempColors[key] = color;
                }
              });
              loadedTeethColors = tempColors;
            }
          }
          if (!mounted) return;
          setState(() {
            _examData.clear();
            loadedExamData['periodontalChart'] =
                loadedExamData['periodontalChart'] is Map<String, dynamic>
                    ? loadedExamData['periodontalChart']
                    : Map<String, dynamic>.from(
                        loadedExamData['periodontalChart'] as Map);
            if (loadedExamData['dentalChart'] != null) {
              loadedExamData['dentalChart'] =
                  loadedExamData['dentalChart'] is Map<String, dynamic>
                      ? loadedExamData['dentalChart']
                      : Map<String, dynamic>.from(
                          loadedExamData['dentalChart'] as Map);
              if (loadedExamData['dentalChart']['teethConditions'] != null) {
                loadedExamData['dentalChart']
                    ['teethConditions'] = loadedExamData['dentalChart']
                        ['teethConditions'] is Map<String, dynamic>
                    ? loadedExamData['dentalChart']['teethConditions']
                    : Map<String, dynamic>.from(loadedExamData['dentalChart']
                        ['teethConditions'] as Map);
              }
              loadedExamData['dentalChart']['selectedTeeth'] =
                  loadedSelectedTeeth;
            }
            _examData.addAll(loadedExamData);
            if (loadedTeethColors.isNotEmpty) {
              _teethColors = loadedTeethColors;
            }
            _selectedToothConditions
              ..clear()
              ..addAll(loadedTeethConditions);
            if (loadedExamId != null) {
              _loadedExamId = loadedExamId;
            }
          });
          _onExamChanged();
        } else if (loadedExamId != null) {
          if (!mounted) return;
          setState(() {
            _loadedExamId = loadedExamId;
          });
        }
        if (data['screening'] != null) {
          final screening = data['screening'] as Map<String, dynamic>;
          if (!mounted) return;
          setState(() {
            _screeningData = screening;
          });
          _onExamChanged();
        }
      }
    } catch (e) {}
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadLocalExamData() async {
    final prefs = await SharedPreferences.getInstance();
    final examDataStr = prefs.getString(_localExamDataKey);
    final screeningDataStr = prefs.getString(_localScreeningDataKey);
    if (examDataStr != null) {
      setState(() {
        _examData.clear();
        _examData.addAll(jsonDecode(examDataStr));
      });
    }
    if (screeningDataStr != null) {
      setState(() {
        _screeningData = jsonDecode(screeningDataStr);
      });
    }
  }

  Future<void> _saveLocalExamData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localExamDataKey, jsonEncode(_examData));
    if (_screeningData != null) {
      await prefs.setString(_localScreeningDataKey, jsonEncode(_screeningData));
    } else {
      await prefs.remove(_localScreeningDataKey);
    }
  }

  void _onExamChanged() {
    _saveLocalExamData();
  }

  Future<void> _saveTabIndex(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('initial_exam_tab_index', index);
  }

  Future<void> _loadTabIndex() async {
    final prefs = await SharedPreferences.getInstance();
    final savedIndex = prefs.getInt('initial_exam_tab_index');
    if (savedIndex != null &&
        savedIndex >= 0 &&
        savedIndex < _tabController.length) {
      _tabController.index = savedIndex;
    }
  }

  void _updateExamData(String key, dynamic value) {
    setState(() => _examData[key] = value);
    _onExamChanged();
  }

  void _updateChart(String area, int value) {
    setState(() => _examData['periodontalChart'][area] = value);
    _onExamChanged();
  }

  void _updateDentalChart(List<String> selectedTeeth) {
    setState(() {
      if (_examData['dentalChart'] == null ||
          _examData['dentalChart'] is! Map) {
        _examData['dentalChart'] = <String, dynamic>{
          'selectedTeeth': <String>[],
          'teethConditions': <String, List<String>>{},
        };
      } else if (_examData['dentalChart'] is! Map<String, dynamic>) {
        _examData['dentalChart'] =
            Map<String, dynamic>.from(_examData['dentalChart'] as Map);
      }
      final Map<String, dynamic> dentalChart =
          _examData['dentalChart'] as Map<String, dynamic>;
      final Set<String> selectedSet = {...selectedTeeth};
      dentalChart['selectedTeeth'] = selectedSet.toList();

      final Map<String, List<String>> oldConditions =
          toothConditionMapFrom(dentalChart['teethConditions']);
      final Map<String, List<String>> teethConditions = {};

      for (final tooth in selectedSet) {
        if (_selectedToothConditions.containsKey(tooth)) {
          teethConditions[tooth] =
              List<String>.from(_selectedToothConditions[tooth]!);
        } else if (oldConditions.containsKey(tooth)) {
          teethConditions[tooth] = List<String>.from(oldConditions[tooth]!);
        }
      }
      _teethColors.removeWhere((key, value) => !selectedSet.contains(key));
      dentalChart['teethConditions'] = teethConditions;
    });
    _onExamChanged();
  }

  Map<String, bool>? _extractDentalFormTable(dynamic source) {
    if (source == null) return null;
    dynamic data = source;
    if (source is String) {
      try {
        data = jsonDecode(source);
      } catch (_) {
        return null;
      }
    }
    if (data is Map) {
      try {
        final raw = Map<String, bool>.from(
            data.map((k, v) => MapEntry(k.toString(), _toBool(v))));
        final normalized = <String, bool>{};
        raw.forEach((k, v) {
          final lower = k.toLowerCase();
          if (lower == 'endodontics4') {
            normalized['endo4'] = v;
          } else if (lower == 'endodontics5') {
            normalized['endo5'] = v;
          } else {
            normalized[k] = v;
          }
        });
        return normalized;
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  Map<String, bool>? _extractDentalFormTableFromMap(
      Map<dynamic, dynamic> container) {
    final keysToTry = {
      'dentalformtable',
      'dental_form_table',
      'dentalformdata',
      'dental_form_data',
      'dentalform',
    };
    for (final entry in container.entries) {
      final keyStr = entry.key.toString().toLowerCase();
      if (keysToTry.contains(keyStr)) {
        final table = _extractDentalFormTable(entry.value);
        if (table != null) return table;
      }
    }
    return null;
  }

  bool _toBool(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v == 1;
    if (v is String) {
      final s = v.toLowerCase();
      return s == 'true' || s == '1' || s == 'yes';
    }
    return false;
  }

  double getResponsiveFontSize(BuildContext context,
      {double base = 18, double min = 12}) {
    final width = MediaQuery.of(context).size.width;
    if (width < 400) {
      return min;
    } else if (width < 600) {
      return (base + min) / 2;
    } else {
      return base;
    }
  }

  Widget _buildScreeningFormTab() {
    return ScreeningForm(
      patientData: widget.patientData,
      age: widget.age,
      initialData: _screeningData,
      onSave: (screeningData) {
        setState(() {
          _screeningData = screeningData;
        });
        _onExamChanged();
      },
    );
  }

  Widget _buildClinicalExaminationTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.patientData != null) Center(child: _buildPatientInfo()),
            _buildSection('Extraoral Examination', [
              _buildRadioGroup(
                title: 'TMJ',
                options: [
                  'Normal',
                  'Deviation of mandible',
                  'Tenderness on palpation',
                  'Clicking sounds'
                ],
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
                options: [
                  'Class I',
                  'Class II Div 1',
                  'Class II Div 2',
                  'Class III'
                ],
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
                options: [
                  'Normal',
                  'Tori',
                  'Stomatitis',
                  'Ulcers',
                  'Red lesions'
                ],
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
                options: [
                  'Flappy',
                  'Severely resorbed',
                  'Well-developed ridge'
                ],
                key: 'edentulousRidge',
              ),
            ]),
            _buildSection('Periodontal Chart (BPE)', [
              _buildPeriodontalChart(),
            ]),
            _buildSection('Dental Chart', [
              _buildDentalChart(),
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
                              fontSize: getResponsiveFontSize(context,
                                  base: 16, min: 12)),
                          textAlign: TextAlign.left,
                          softWrap: true,
                          overflow: TextOverflow.visible,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DentalFormTable(
                        initialData: _dentalFormTableData.isNotEmpty
                            ? _dentalFormTableData
                            : (widget.examinationData != null
                                ? (_extractDentalFormTable(widget.examinationData!['dentalFormTable']) ??
                                    _extractDentalFormTable(widget
                                        .examinationData!['dentalFormData']) ??
                                    _extractDentalFormTable(widget.examinationData![
                                        'dental_form_data']) ??
                                    _extractDentalFormTableFromMap(
                                        widget.examinationData!) ??
                                    _extractDentalFormTable(
                                        (widget.examinationData!['examData'] is Map)
                                            ? (widget.examinationData!['examData']
                                                as Map)['dentalFormTable']
                                            : null) ??
                                    _extractDentalFormTable(
                                        (widget.examinationData!['examData'] is Map)
                                            ? (widget.examinationData!['examData']
                                                as Map)['dentalFormData']
                                            : null) ??
                                    _extractDentalFormTable((widget.examinationData!['examData'] is Map)
                                        ? (widget.examinationData!['examData'] as Map)['dental_form_data']
                                        : null) ??
                                    (widget.examinationData!['examData'] is Map ? _extractDentalFormTableFromMap(widget.examinationData!['examData'] as Map) : null))
                                : null),
                        onChanged: (data) {
                          setState(() {
                            _dentalFormTableData = data;
                          });
                          _onExamChanged();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPatientInfo() {
    final p = widget.patientData;
    if (p == null) return const SizedBox.shrink();

    final firstName =
        (p['FIRSTNAME'] ?? p['firstName'] ?? '').toString().trim();
    final fatherName =
        (p['FATHERNAME'] ?? p['fatherName'] ?? '').toString().trim();
    final grandFatherName = (p['GRANDFATHERNAME'] ??
            p['grandFatherName'] ??
            p['grandfatherName'] ??
            '')
        .toString()
        .trim();
    final familyName =
        (p['FAMILYNAME'] ?? p['familyName'] ?? '').toString().trim();
    final fullName = [firstName, fatherName, grandFatherName, familyName]
        .join(' ')
        .replaceAll(RegExp(' +'), ' ')
        .trim();
    final fontSize = getResponsiveFontSize(context, base: 16, min: 11);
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
                softWrap: true,
                overflow: TextOverflow.visible,
              ),
            if (widget.age != null)
              Text(
                'العمر: ${widget.age}',
                style: TextStyle(fontSize: fontSize),
                softWrap: true,
                overflow: TextOverflow.visible,
              ),
            if (p['gender'] != null)
              Text(
                'الجنس: ${p['gender']}',
                style: TextStyle(fontSize: fontSize),
                softWrap: true,
                overflow: TextOverflow.visible,
              ),
            if (p['phone'] != null)
              Text(
                'رقم الهاتف: ${p['phone']}',
                style: TextStyle(fontSize: fontSize),
                softWrap: true,
                overflow: TextOverflow.visible,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children) => Card(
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
                      fontSize:
                          getResponsiveFontSize(context, base: 18, min: 12),
                      fontWeight: FontWeight.bold),
                  textAlign: TextAlign.left,
                ),
                const SizedBox(height: 8),
                ...children,
              ],
            ),
          ),
        ),
      );

  Widget _buildRadioGroup({
    required String title,
    required List<String> options,
    required String key,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: getResponsiveFontSize(context, base: 16, min: 11)),
          ),
          const SizedBox(height: 8),
          ...options.map((option) => Container(
                constraints: BoxConstraints(
                  minHeight: 48, // Fixed height for consistent touch targets
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _updateExamData(key, option),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8.0, vertical: 4.0),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 24, // Fixed width for radio button
                            height: 24,
                            child: Radio<String>(
                              value: option,
                              groupValue: _examData[key] as String? ?? '',
                              activeColor: const Color(0xFF2A7A94),
                              onChanged: (v) => _updateExamData(key, v!),
                            ),
                          ),
                          const SizedBox(width: 12), // Consistent spacing
                          Expanded(
                            // ← This ensures the text doesn't overflow
                            child: Text(
                              option,
                              style: TextStyle(
                                  fontSize: getResponsiveFontSize(context,
                                      base: 16, min: 11)),
                              overflow: TextOverflow.visible,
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

  Widget _buildPeriodontalChart() => Column(
        children: [
          ...(_examData['periodontalChart'] as Map<String, dynamic>)
              .entries
              .map((entry) => Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(entry.key,
                              style: TextStyle(
                                  fontSize: getResponsiveFontSize(context,
                                      base: 16, min: 11))),
                          Row(
                              children: List.generate(
                                  5,
                                  (index) => Expanded(
                                        child: RadioListTile<int>(
                                          title: Text('$index',
                                              style: TextStyle(
                                                  fontSize:
                                                      getResponsiveFontSize(
                                                          context,
                                                          base: 16,
                                                          min: 11))),
                                          value: index,
                                          groupValue: entry.value as int? ?? 0,
                                          activeColor: const Color(0xFF2A7A94),
                                          onChanged: (v) => v != null
                                              ? _updateChart(entry.key, v)
                                              : null,
                                        ),
                                      ))),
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

  Widget _buildDentalChart() {
    final chart = _examData['dentalChart'];
    final selectedTeeth = _extractSelectedTeeth(chart);
    final toothConditions = _collectToothConditions();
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
              age: widget.age,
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
              onChange: (selectedTeeth) {
                _updateDentalChart(selectedTeeth.cast<String>());
              },
              onDiseaseChange: (tooth, diseases) {
                final sanitized = sanitizeDiseaseList(diseases);
                setState(() {
                  if (sanitized.isEmpty) {
                    _selectedToothConditions.remove(tooth);
                  } else {
                    _selectedToothConditions[tooth] = sanitized;
                  }
                });
                _onExamChanged();
              },
              initiallySelected: selectedTeeth,
              colorized: Map<String, Color>.from(_teethColors),
              onColorUpdate: (colors) {
                setState(() {
                  _teethColors = Map<String, Color>.from(colors);
                });
                _onExamChanged();
              },
              textStyle: TextStyle(
                  fontSize: getResponsiveFontSize(context, base: 16, min: 11)),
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

  List<String> _extractSelectedTeeth(dynamic chart) {
    if (chart is Map && chart['selectedTeeth'] is List) {
      return (chart['selectedTeeth'] as List).map((e) => e.toString()).toList();
    }
    return <String>[];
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

      // Exit bulk selection mode
      _bulkSelectionMode = false;
      _bulkSelectedTeeth.clear();
    });

    _onExamChanged();
  }

  Map<String, List<String>> _collectToothConditions() {
    final normalized = <String, List<String>>{};
    final chart = _examData['dentalChart'];
    if (chart is Map) {
      normalized.addAll(toothConditionMapFrom(chart['teethConditions']));
    }
    for (final entry in _selectedToothConditions.entries) {
      final sanitized = sanitizeDiseaseList(entry.value);
      if (sanitized.isNotEmpty) {
        normalized[entry.key] = sanitized;
      } else {
        normalized.remove(entry.key);
      }
    }
    return normalized;
  }

  Widget _buildToothConditionSummary(Map<String, List<String>> conditions) {
    final entries = conditions.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (entries.isEmpty) {
      return const SizedBox.shrink();
    }
    final fontSize = getResponsiveFontSize(context, base: 13, min: 10);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Teeth Conditions',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: getResponsiveFontSize(context, base: 15, min: 11))),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: entries.map((entry) {
            final summary = entry.value.join(', ');
            return Chip(
              backgroundColor: Colors.grey.shade100,
              label: Text('${entry.key}: $summary',
                  style: TextStyle(fontSize: fontSize)),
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
                    fontSize:
                        getResponsiveFontSize(context, base: 15, min: 11)),
                textAlign: TextAlign.left,
              ),
              const SizedBox(height: 4),
              TextFormField(
                initialValue: _dentalChartNotes,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'Enter any notes related to the dental chart...'),
                textAlign: TextAlign.left,
                onChanged: (val) {
                  setState(() {
                    _dentalChartNotes = val;
                    if (_examData['dentalChart'] != null &&
                        _examData['dentalChart'] is Map) {
                      (_examData['dentalChart']
                          as Map<String, dynamic>)['notes'] = val;
                    }
                  });
                  _onExamChanged();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeethConditionsLegend() {
    final conditions = diseaseColorPalette;
    final fontSize = getResponsiveFontSize(context, base: 14, min: 10);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: conditions.entries
            .map((entry) => Container(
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
                ))
            .toList(),
      ),
    );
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
          title: const Text('Initial Examination',
              style: TextStyle(color: Colors.white)),
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'Screening Form'),
              Tab(text: 'Clinical Examination'),
            ],
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.save, color: Colors.white),
              onPressed: _submitExamination,
            ),
          ],
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildScreeningFormTab(),
            _buildClinicalExaminationTab(),
          ],
        ),
      ),
    );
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

  String? _extractExamIdFromResponse(dynamic payload) {
    if (payload is! Map) return null;
    final Map<String, dynamic> data = Map<String, dynamic>.from(payload);
    const candidates = ['EXAM_ID', 'exam_id', 'examId'];
    for (final candidate in candidates) {
      final value = data[candidate];
      if (value != null) {
        return value.toString();
      }
    }
    final lowerCaseMap = <String, dynamic>{};
    for (final entry in data.entries) {
      lowerCaseMap[entry.key.toString().toLowerCase()] = entry.value;
    }
    for (final candidate in ['exam_id', 'examid']) {
      final value = lowerCaseMap[candidate];
      if (value != null) {
        return value.toString();
      }
    }
    return null;
  }

  Future<void> _submitExamination() async {
    try {
      setState(() {
        _examData['dentalFormTable'] = _dentalFormTableData;
        if (_examData['dentalChart'] != null &&
            _examData['dentalChart'] is Map) {
          (_examData['dentalChart'] as Map<String, dynamic>)['notes'] =
              _dentalChartNotes;
        }
        _updateTeethConditions();
      });

      await Future.delayed(const Duration(milliseconds: 100));

      final patientId = widget.patientId;
      if (patientId.isEmpty) {
        throw Exception('Patient ID is required to save examination.');
      }
      final bool hasWidgetExamId = widget.isEditMode &&
          (widget.existingExamId != null && widget.existingExamId!.isNotEmpty);
      final bool hasLoadedExamId =
          _loadedExamId != null && _loadedExamId!.isNotEmpty;
      final String examId = hasWidgetExamId
          ? widget.existingExamId!
          : hasLoadedExamId
              ? _loadedExamId!
              : 'EXAM_${DateTime.now().millisecondsSinceEpoch}';

      final examRecord = {
        'exam_id': examId,
        'patient_uid': patientId,
        'doctor_id': widget.doctorId,
        // 🔥 FIXED: احفظ التاريخ الأصلي عند التعديل
        'exam_date': widget.isEditMode
            ? (widget.examinationData?['EXAM_DATE'] ??
                widget.examinationData?['exam_date'] ??
                DateTime.now().toIso8601String())
            : DateTime.now().toIso8601String(),
        'exam_data': jsonEncode(_examData),
        'screening_data': jsonEncode(_screeningData ?? {}),
        'dental_form_data': jsonEncode(_dentalFormTableData),
        'notes': _dentalChartNotes,
      };

      // Determine if this is an edit or new submission
      late http.Response response;
      final bool isEditMode = widget.isEditMode && examId.isNotEmpty;

      if (isEditMode) {
        // Edit mode: Use PUT request
        final uri = Uri.parse('${ApiConfig.baseUrl}/API/examinations/$examId');

        response = await http.put(uri,
            headers: {'Content-Type': 'application/json'},
            body: json.encode(examRecord));

      } else {
        // New submission: Use POST request
        final uri = Uri.parse('${ApiConfig.baseUrl}/API/examinations');

        response = await http.post(uri,
            headers: {'Content-Type': 'application/json'},
            body: json.encode(examRecord));

      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        // تحديث حالة المريض
        await http.put(
          Uri.parse('${ApiConfig.baseUrl}/API/patients/$patientId/status'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'status': 'EXAMINED'}),
        );

        // 🔥 إزالة المريض من قائمة الانتظار باستخدام WAITING_ID
        try {
          final waitingListRes =
              await http.get(Uri.parse('${ApiConfig.baseUrl}/API/waitingList'));
          if (waitingListRes.statusCode == 200) {
            final waitingListData = json.decode(waitingListRes.body);

            // Normalize response into a List to avoid trying to iterate a Map
            List<dynamic> waitingItems = [];
            if (waitingListData is List) {
              waitingItems = waitingListData;
            } else if (waitingListData is Map) {
              final inner = waitingListData['data'] ?? waitingListData['rows'];
              if (inner is List) {
                waitingItems = List<dynamic>.from(inner);
              } else if (inner is Map) {
                waitingItems = [inner];
              } else if (waitingListData.containsKey('PATIENT_UID')) {
                // Single object returned at top-level
                waitingItems = [waitingListData];
              }
            }

            String? waitingId;
            for (var item in waitingItems) {
              try {
                final mapItem = Map<String, dynamic>.from(item);
                if (mapItem['PATIENT_UID']?.toString() == patientId) {
                  waitingId = mapItem['WAITING_ID']?.toString();
                  break;
                }
              } catch (_) {
                // skip malformed item
              }
            }

            if (waitingId != null && waitingId.isNotEmpty) {
              final deleteRes = await http.delete(
                  Uri.parse('${ApiConfig.baseUrl}/API/waitingList/$waitingId'));
              if (deleteRes.statusCode == 200 || deleteRes.statusCode == 204) {}
            }
          }
        } catch (e) {}

        _loadedExamId = examId;

        if (!mounted) return;

        if (widget.isEditMode) {
          Navigator.of(context).pop(true);
          return;
        }

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => AssignPatientsToStudentPage(
              patientId: patientId,
              patientData: widget.patientData,
            ),
          ),
        );
      } else {
        throw Exception('Failed to save examination: ${response.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    }
  }
}

class TeethSelector extends StatefulWidget {
  final void Function(String tooth, List<String> diseases)? onDiseaseChange;
  final int? age;
  final bool multiSelect;
  final Color selectedColor;
  final Color unselectedColor;
  final Color tooltipColor;
  final List<String> initiallySelected;
  final Map<String, Color> colorized;
  final Map<String, Color> strokedColorized;
  final Color defaultStrokeColor;
  final Map<String, double> strokeWidth;
  final double defaultStrokeWidth;
  final String leftString;
  final String rightString;
  final bool showPermanent;
  final void Function(List<String> selected) onChange;
  final void Function(Map<String, Color> colors) onColorUpdate;
  final String Function(String isoString)? notation;
  final TextStyle? textStyle;
  final TextStyle? tooltipTextStyle;
  final Map<String, List<String>> toothConditions;
  
  // 🔥 NEW: Bulk selection mode
  final bool bulkSelectionMode;
  final Set<String> bulkSelectedTeeth;
  final Function(String)? onBulkToothSelect;

  const TeethSelector({
    super.key,
    this.onDiseaseChange,
    this.age,
    this.multiSelect = true,
    this.selectedColor = Colors.blue,
    this.unselectedColor = Colors.grey,
    this.tooltipColor = Colors.black,
    this.initiallySelected = const [],
    this.colorized = const {},
    this.strokedColorized = const {},
    this.defaultStrokeColor = Colors.transparent,
    this.strokeWidth = const {},
    this.defaultStrokeWidth = 1,
    this.notation,
    this.showPermanent = true,
    this.leftString = "Left",
    this.rightString = "Right",
    this.textStyle,
    this.tooltipTextStyle,
    this.toothConditions = const {},
    this.bulkSelectionMode = false,
    this.bulkSelectedTeeth = const {},
    this.onBulkToothSelect,
    required this.onChange,
    required this.onColorUpdate,
  });

  @override
  State<TeethSelector> createState() => _TeethSelectorState();
}

class _TeethSelectorState extends State<TeethSelector> {
  late Data data;
  Map<String, Color> localColorized = {};
  Map<String, bool> toothSelection = {};

  @override
  void initState() {
    super.initState();
    data = _loadTeethWithRetry();
    _initializeSelections();
  }

  Data _loadTeethWithRetry() {
    try {
      final loadedData = loadTeeth();
      return loadedData;
    } catch (e) {
      return (size: Size.zero, teeth: {});
    }
  }

  void _initializeSelections() {
    toothSelection = {for (var key in data.teeth.keys) key: false};

    for (var element in widget.initiallySelected) {
      if (data.teeth.containsKey(element)) {
        toothSelection[element] = true;
      }
    }

    localColorized = Map<String, Color>.from(widget.colorized);
  }

  int _parseToothNumber(String key) => int.tryParse(key) ?? 0;

  bool _isPrimaryTooth(String key) {
    final num = _parseToothNumber(key);
    return (num >= 51 && num <= 55) ||
        (num >= 61 && num <= 65) ||
        (num >= 71 && num <= 75) ||
        (num >= 81 && num <= 85);
  }

  bool _isPermanentTooth(String key) {
    final num = _parseToothNumber(key);
    return (num >= 11 && num <= 18) ||
        (num >= 21 && num <= 28) ||
        (num >= 31 && num <= 38) ||
        (num >= 41 && num <= 48);
  }

  @override
  Widget build(BuildContext context) {
    if (data.size == Size.zero) {
      return const Center(child: CircularProgressIndicator());
    }

    final bool showPrimary = widget.age != null && widget.age! < 12;
    final visibleTeeth = data.teeth.entries
        .where((e) =>
            (showPrimary && _isPrimaryTooth(e.key)) ||
            (widget.showPermanent && _isPermanentTooth(e.key)))
        .toList();

    return FittedBox(
      child: SizedBox.fromSize(
        size: Size(data.size.width * 1.5, data.size.height * 1.5),
        child: Stack(
          children: [
            Positioned(
              left: 20,
              top: data.size.height * 0.75 - 16,
              child: Text(
                widget.rightString,
                style: widget.textStyle ?? const TextStyle(fontSize: 16),
              ),
            ),
            Positioned(
              right: 20,
              top: data.size.height * 0.75 - 16,
              child: Text(
                widget.leftString,
                style: widget.textStyle ?? const TextStyle(fontSize: 16),
              ),
            ),
            for (final entry in visibleTeeth)
              _ToothWidget(
                key: ValueKey(
                    'tooth-${entry.key}-${toothSelection[entry.key]}-${widget.bulkSelectedTeeth.contains(entry.key)}'),
                toothKey: entry.key,
                tooth: entry.value,
                isSelected: toothSelection[entry.key] ?? false,
                isBulkSelected: widget.bulkSelectedTeeth.contains(entry.key),
                selectedColor: widget.selectedColor,
                unselectedColor: widget.unselectedColor,
                tooltipColor: widget.tooltipColor,
                tooltipTextStyle: widget.tooltipTextStyle,
                notation: widget.notation,
                customColor: localColorized[entry.key],
                strokeColor: widget.strokedColorized[entry.key] ??
                    widget.defaultStrokeColor,
                strokeWidth:
                    widget.strokeWidth[entry.key] ?? widget.defaultStrokeWidth,
                onTap: _handleToothTap,
                onDoubleTap: _handleToothDoubleTap,
                conditions: widget.toothConditions[entry.key],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleToothTap(String key) async {
    // 🔥 NEW: Handle bulk selection mode
    if (widget.bulkSelectionMode && widget.onBulkToothSelect != null) {
      widget.onBulkToothSelect!(key);
      return;
    }

    final initialSelection =
        sanitizeDiseaseList(widget.toothConditions[key] ?? const <String>[]);
    final selectedDiseases =
        await _showDiseaseSelectionDialog(key, initialSelection);
    if (selectedDiseases == null) return;

    final sanitized = sanitizeDiseaseList(selectedDiseases);
    setState(() {
      if (!widget.multiSelect) {
        for (var k in toothSelection.keys) {
          toothSelection[k] = false;
        }
      }

      final hasDiseases = sanitized.isNotEmpty;
      toothSelection[key] = hasDiseases;
      if (hasDiseases) {
        final color = colorForDiseaseList(sanitized);
        if (color != null) {
          localColorized[key] = color;
        } else {
          localColorized.remove(key);
        }
      } else {
        localColorized.remove(key);
      }

      if (widget.onDiseaseChange != null) {
        widget.onDiseaseChange!(key, sanitized);
      }

      widget.onChange(toothSelection.entries
          .where((e) => e.value)
          .map((e) => e.key)
          .toList());

      widget.onColorUpdate(localColorized);
    });
  }

  void _handleToothDoubleTap(String key) {
    setState(() {
      toothSelection[key] = false;
      localColorized.remove(key);
    });
    if (widget.onDiseaseChange != null) {
      widget.onDiseaseChange!(key, const []);
    }
    widget.onChange(
      toothSelection.entries.where((e) => e.value).map((e) => e.key).toList(),
    );
    widget.onColorUpdate(localColorized);
  }

  Future<List<String>?> _showDiseaseSelectionDialog(
      String tooth, List<String> initialSelection) {
    final availableOptions = availableDiseaseOptions(initialSelection);
    final selected = <String>{}..addAll(initialSelection);
    return showDialog<List<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('اختر الحالات للسن $tooth'),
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
              onPressed: () => Navigator.of(context).pop(selected.toList()),
              child: const Text('تم'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToothWidget extends StatelessWidget {
  final String toothKey;
  final Tooth tooth;
  final bool isSelected;
  final bool isBulkSelected;
  final Color selectedColor;
  final Color unselectedColor;
  final Color tooltipColor;
  final TextStyle? tooltipTextStyle;
  final String Function(String)? notation;
  final Color? customColor;
  final Color strokeColor;
  final double strokeWidth;
  final List<String>? conditions;
  final Function(String) onTap;
  final Function(String) onDoubleTap;

  const _ToothWidget({
    required super.key,
    required this.toothKey,
    required this.tooth,
    required this.isSelected,
    this.isBulkSelected = false,
    required this.selectedColor,
    required this.unselectedColor,
    required this.tooltipColor,
    this.tooltipTextStyle,
    this.notation,
    this.customColor,
    required this.strokeColor,
    required this.strokeWidth,
    required this.onTap,
    required this.onDoubleTap,
    this.conditions,
  });

  @override
  Widget build(BuildContext context) {
    final baseLabel = notation == null ? toothKey : notation!(toothKey);
    final conditionText = (conditions == null || conditions!.isEmpty)
        ? null
        : conditions!.join(', ');
    final tooltipMessage = (conditionText != null && conditionText.isNotEmpty)
        ? '$baseLabel — $conditionText'
        : baseLabel;
    
    // 🔥 NEW: Use orange color for bulk selected teeth
    final displayColor = isBulkSelected 
        ? Colors.orange 
        : (customColor ?? (isSelected ? selectedColor : unselectedColor));
    
    return Positioned.fromRect(
      rect: Rect.fromLTWH(
        tooth.rect.left * 1.5,
        tooth.rect.top * 1.5,
        tooth.rect.width * 1.5,
        tooth.rect.height * 1.5,
      ),
      child: GestureDetector(
        onTap: () => onTap(toothKey),
        onDoubleTap: () => onDoubleTap(toothKey),
        child: Tooltip(
          message: tooltipMessage,
          textStyle: tooltipTextStyle,
          decoration: BoxDecoration(
            color: tooltipColor,
            borderRadius: BorderRadius.circular(4),
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            decoration: ShapeDecoration(
              color: displayColor,
              shape: ToothBorder(
                tooth.path,
                strokeColor: strokeColor,
                strokeWidth: strokeWidth,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Tooth {
  late final Path path;
  late final Rect rect;

  Tooth(Path originalPath) {
    rect = originalPath.getBounds();
    path = originalPath.shift(-rect.topLeft);
  }
}

class ToothBorder extends ShapeBorder {
  final Path path;
  final double strokeWidth;
  final Color strokeColor;

  const ToothBorder(
    this.path, {
    required this.strokeWidth,
    required this.strokeColor,
  });

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return rect.topLeft == Offset.zero ? path : path.shift(rect.topLeft);
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = strokeColor;
    canvas.drawPath(getOuterPath(rect), paint);
  }

  @override
  ShapeBorder scale(double t) => this;
}

typedef Data = ({Size size, Map<String, Tooth> teeth});

Data loadTeeth() {
  try {
    final doc = XmlDocument.parse(svgString);
    final viewBox = doc.rootElement.getAttribute('viewBox')?.split(' ') ??
        ['0', '0', '0', '0'];
    final size = Size(
      double.parse(viewBox[2]),
      double.parse(viewBox[3]),
    );

    final teeth = <String, Tooth>{};
    for (final element in doc.rootElement.findAllElements('path')) {
      final id = element.getAttribute('id');
      final pathData = element.getAttribute('d');
      if (id != null && pathData != null) {
        try {
          teeth[id] = Tooth(parseSvgPathData(pathData));
        } catch (e) {}
      }
    }
    return (size: size, teeth: teeth);
  } catch (e) {
    return (size: Size.zero, teeth: {});
  }
}
