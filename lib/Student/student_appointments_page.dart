// ignore_for_file: library_private_types_in_public_api, use_build_context_synchronously
// ignore: duplicate_ignore
// ignore_for_file: library_private_types_in_public_api, use_build_context_synchronously

import 'dart:convert';

import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../Student/student_sidebar.dart';
import '../Student/student_xray_upload_page.dart';
import 'package:dcs/config/api_config.dart';
import '../utils/api_response_utils.dart';
import '../utils/friendly_error.dart';

class StudentAppointmentsPage extends StatefulWidget {
  const StudentAppointmentsPage({super.key});

  @override
  _StudentAppointmentsPageState createState() =>
      _StudentAppointmentsPageState();
}

class _StudentAppointmentsPageState extends State<StudentAppointmentsPage> {
  // قائمة العيادات الخارجية المتاحة (A-K بدون F)
  final List<String> outpatientClinics = [
    'A',
    'B',
    'C',
    'D',
    'E',
    'G',
    'H',
    'I',
    'J',
    'K',
  ];
  String? selectedOutpatientClinic;

  Future<void> _addOutpatientAppointment() async {
    if (_currentStudentId == null || _currentStudentId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(_localeText(
                'المعرف غير متوفر حالياً', 'Student identifier is missing.'))),
      );
      return;
    }

    if (selectedPatientUid.isEmpty || _patientNotFound || _isPendingPatient) {
      final message = Localizations.localeOf(context).languageCode == 'ar'
          ? 'يرجى البحث عن مريض مسجل لصالح الحجز'
          : 'Please search for a registered patient before booking';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      return;
    }

    if (selectedOutpatientClinic == null || selectedOutpatientClinic!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(_localeText('يرجى اختيار عيادة خارجية',
                'Please select an outpatient clinic.'))),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });
    try {
      final appointmentData = {
        'date': selectedDate?.toIso8601String(),
        'start': startTime?.format(context),
        'end': endTime?.format(context),
        'patientUid': selectedPatientUid,
        'patientName': selectedPatientName,
        'patientIdNumber': selectedPatientIdNumber,
        'clinic': selectedOutpatientClinic,
        'studentId': _currentStudentId,
        'studentEmail': _studentEmail ?? '',
        'studentUniversityId': _studentUniversityId ?? '',
        'status': 'scheduled',
        'notes': '',
      };
      final url = Uri.parse('${ApiConfig.baseUrl}/API/outpatientAppointments');
      final response = await http.post(url,
          body: json.encode(appointmentData),
          headers: {'Content-Type': 'application/json'});
      if (response.statusCode == 200 || response.statusCode == 201) {
        setState(() {
          selectedDate = null;
          startTime = null;
          endTime = null;
          selectedPatientName = '';
          selectedPatientUid = '';
          selectedPatientIdNumber = '';
          selectedOutpatientClinic = null;
          _patientController.clear();
          _patientNotFound = false;
          _isPendingPatient = false;
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(Localizations.localeOf(context).languageCode == 'ar'
                ? 'تم حجز موعد للعيادات الخارجية بنجاح'
                : 'Outpatient appointment booked successfully'),
            duration: const Duration(seconds: 2),
          ),
        );
        await _fetchOutpatientAppointments();
      } else {
        throw Exception('API error: ${response.body}');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      final message = friendlyErrorMessage(
        defaultMessage: _bookingErrorMessage(),
        connectionMessage: _connectionMessage(),
        error: e,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  DateTime? selectedDate;
  TimeOfDay? startTime;
  TimeOfDay? endTime;
  List<Map<String, dynamic>> outpatientAppointments = <Map<String, dynamic>>[];
  bool _isLoading = false;
  String selectedPatientName = '';
  String selectedPatientUid = '';
  bool _isPendingPatient = false;
  final TextEditingController _patientController = TextEditingController();
  bool _patientNotFound = false;
  String? _studentName;
  String? _studentImageUrl;
  String? _currentStudentId;
  String? _studentEmail;
  String? _studentUniversityId;
  String selectedPatientIdNumber = '';
  String _lastPatientSearchTerm = '';
  bool _isIdLengthValid = true;
  int _patientIdDigitCount = 0;
  bool _isSearchingPatient = false;
  bool _isUpdatingAppointment = false;

  String _localeText(String arabic, String english) =>
      Localizations.localeOf(context).languageCode == 'ar' ? arabic : english;

  String _connectionMessage() => _localeText(
      'تعذر الاتصال، يرجى التحقق من الشبكة',
      'Unable to connect, please check your connection');

  String _bookingErrorMessage() => _localeText(
      'تعذر إتمام الحجز، حاول مرة أخرى',
      'Unable to book the appointment, please try again');

  @override
  void initState() {
    super.initState();
    _initializeStudentContext();
  }

  Future<void> _initializeStudentContext() async {
    await _loadStoredStudentCredentials();
    await _fetchStudentInfo();
    await _fetchOutpatientAppointments();
  }

  Future<void> _loadStoredStudentCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString('USER_ID');
    final email = prefs.getString('EMAIL');
    final universityId = prefs.getString('STUDENT_UNIVERSITY_ID');

    if (!mounted) return;
    setState(() {
      _currentStudentId = userId;
      _studentEmail = email;
      _studentUniversityId = universityId;
    });
  }

  Future<void> _fetchOutpatientAppointments() async {
    final userId = _currentStudentId;
    if (userId == null || userId.isEmpty) return;

    final url = Uri.parse(
      '${ApiConfig.baseUrl}/API/outpatientAppointments?studentId=${Uri.encodeComponent(userId)}',
    );
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      final rawList = extractDataList(decoded);
      final normalized = rawList
          .whereType<Map<String, dynamic>>()
          .map(_normalizeOutpatientAppointmentRow)
          .where((appt) {
        final apptDate = _parseAppointmentDateTime(
            appt['date']?.toString(), appt['start']?.toString());
        if (apptDate == null) return true;
        final cutoff = DateTime.now().subtract(const Duration(minutes: 7));
        return !apptDate.isBefore(cutoff);
      }).toList();
      final sorted = _sortAppointmentsList(normalized);
      if (!mounted) return;
      setState(() {
        outpatientAppointments = sorted;
      });
    }
  }

  Future<void> _fetchStudentInfo() async {
    final userId = _currentStudentId;
    if (userId == null || userId.isEmpty) return;
    final url = Uri.parse('${ApiConfig.baseUrl}/API/students/$userId');
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final fullName = data['FULL_NAME'] ??
          data['fullName'] ??
          [
            data['firstName'],
            data['FIRSTNAME'],
            data['fatherName'],
            data['FATHERNAME'],
            data['grandfatherName'],
            data['GRANDFATHERNAME'],
            data['familyName'],
            data['FAMILYNAME'],
          ]
              .where((part) => part != null && part.toString().isNotEmpty)
              .join(' ');
      final universityId = data['STUDENT_UNIVERSITY_ID'] ??
          data['student_university_id'] ??
          data['universityId'];
      if (!mounted) return;
      setState(() {
        _studentName = fullName.isNotEmpty ? fullName : 'الطالب';
        _studentImageUrl = data['imageUrl'];
        _studentUniversityId = universityId?.toString();
      });
    }
  }

  void _openStudentXrayUpload(BuildContext context) {
    final studentId = _currentStudentId;
    if (studentId == null || studentId.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StudentXrayUploadPage(
          studentId: studentId,
          studentName: _studentName,
          studentImageUrl: _studentImageUrl,
        ),
      ),
    );
  }

  void _handlePatientIdChanged(String value) {
    final trimmedId = value.trim();
    final isValidLength = trimmedId.length == 9;
    setState(() {
      selectedPatientName = '';
      selectedPatientUid = '';
      selectedPatientIdNumber = '';
      _patientNotFound = false;
      _isPendingPatient = false;
      _isIdLengthValid = isValidLength || trimmedId.isEmpty;
      _patientIdDigitCount = trimmedId.length;
    });
    _lastPatientSearchTerm = trimmedId;
    if (!isValidLength) return;
    _lookupPatientByIdNumber(trimmedId);
  }

  Future<void> _lookupPatientByIdNumber(String idNumber) async {
    if (idNumber.isEmpty) return;
    setState(() {
      _isSearchingPatient = true;
    });
    try {
      final url = Uri.parse(
          '${ApiConfig.baseUrl}/API/patients/by-appointment-id/$idNumber');
      final response = await http.get(url);
      if (_lastPatientSearchTerm != idNumber) return;
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final firstName = data['FIRSTNAME'] ?? data['firstName'] ?? '';
        final fatherName = data['FATHERNAME'] ?? data['fatherName'] ?? '';
        final grandfatherName =
            data['GRANDFATHERNAME'] ?? data['grandfatherName'] ?? '';
        final familyName = data['FAMILYNAME'] ?? data['familyName'] ?? '';
        final fullName = [
          firstName,
          fatherName,
          grandfatherName,
          familyName,
        ].where((part) => part != null && part.toString().isNotEmpty).join(' ');
        if (!mounted) return;
        setState(() {
          selectedPatientName = fullName.isNotEmpty ? fullName : '';
          selectedPatientUid = data['PATIENT_UID']?.toString() ??
              data['patientUid']?.toString() ??
              data['id']?.toString() ??
              '';
          selectedPatientIdNumber = data['IDNUMBER']?.toString() ??
              data['idNumber']?.toString() ??
              idNumber;
          _patientNotFound = false;
          _isPendingPatient = false;
        });
      } else if (response.statusCode == 404) {
        await _checkPendingPatientId(idNumber);
      } else {
        if (!mounted) return;
        setState(() {
          _patientNotFound = true;
        });
      }
    } catch (_) {
      if (_lastPatientSearchTerm != idNumber) return;
      if (!mounted) return;
      setState(() {
        _patientNotFound = true;
        _isPendingPatient = false;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSearchingPatient = false;
        });
      }
    }
  }

  Future<void> _checkPendingPatientId(String idNumber) async {
    try {
      final pendingUrl =
          Uri.parse('${ApiConfig.baseUrl}/API/pendingUsers/check-id');
      final response = await http.post(
        pendingUrl,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'idNumber': idNumber}),
      );
      if (_lastPatientSearchTerm != idNumber) return;
      if (!mounted) return;
      if (response.statusCode == 409) {
        setState(() {
          _isPendingPatient = true;
          _patientNotFound = false;
        });
      } else {
        setState(() {
          _patientNotFound = true;
          _isPendingPatient = false;
        });
      }
    } catch (_) {
      if (_lastPatientSearchTerm != idNumber) return;
      if (!mounted) return;
      setState(() {
        _patientNotFound = true;
        _isPendingPatient = false;
      });
    }
  }

  Future<void> _showEditOutpatientAppointment(
      Map<String, dynamic> appointment) async {
    final appointmentId =
        (appointment['id'] ?? appointment['ID'] ?? appointment['key'])
            ?.toString();
    if (appointmentId == null || appointmentId.isEmpty) return;
    final existingDate = _parseDate(
      appointment['APPOINTMENT_DATE']?.toString() ??
          appointment['date']?.toString(),
    );
    final existingStart = _parseTimeOfDay(
      appointment['START_TIME']?.toString() ?? appointment['start']?.toString(),
    );
    final existingEnd = _parseTimeOfDay(
      appointment['END_TIME']?.toString() ?? appointment['end']?.toString(),
    );
    final existingClinic =
        (appointment['CLINIC'] ?? appointment['clinic'])?.toString() ??
            outpatientClinics.first;

    DateTime editDate = existingDate ?? DateTime.now();
    TimeOfDay editStart = existingStart ?? TimeOfDay.now();
    TimeOfDay editEnd = existingEnd ?? TimeOfDay.now();
    String editClinic = existingClinic;

    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 16,
            right: 16,
            top: 16,
          ),
          child: StatefulBuilder(
            builder: (context, modalSetState) {
              return Wrap(
                children: [
                  ListTile(
                    title: Text(
                      Localizations.localeOf(context).languageCode == 'ar'
                          ? 'تعديل موعد العيادات الخارجية'
                          : 'Edit Outpatient Appointment',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    leading: const Icon(Icons.calendar_today),
                    title: Text(
                        '${editDate.year}/${editDate.month}/${editDate.day}'),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: editDate,
                        firstDate:
                            DateTime.now().subtract(const Duration(days: 365)),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        modalSetState(() {
                          editDate = picked;
                        });
                      }
                    },
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: ListTile(
                          leading: const Icon(Icons.access_time),
                          title: Text(_formatTimeOfDay(editStart)),
                          onTap: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: editStart,
                            );
                            if (picked != null) {
                              modalSetState(() {
                                editStart = picked;
                              });
                            }
                          },
                        ),
                      ),
                      Expanded(
                        child: ListTile(
                          leading: const Icon(Icons.access_time_filled),
                          title: Text(_formatTimeOfDay(editEnd)),
                          onTap: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: editEnd,
                            );
                            if (picked != null) {
                              modalSetState(() {
                                editEnd = picked;
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: editClinic,
                    decoration: const InputDecoration(labelText: 'Clinic'),
                    items: outpatientClinics
                        .map((clinic) => DropdownMenuItem(
                              value: clinic,
                              child: Text(clinic),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        modalSetState(() {
                          editClinic = value;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isUpdatingAppointment
                          ? null
                          : () async {
                              Navigator.of(context).pop();
                              await _updateOutpatientAppointment(
                                appointmentId: appointmentId,
                                date: editDate,
                                start: editStart,
                                end: editEnd,
                                clinic: editClinic,
                              );
                            },
                      child: Text(
                        Localizations.localeOf(context).languageCode == 'ar'
                            ? 'حفظ التعديلات'
                            : 'Save Changes',
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _updateOutpatientAppointment({
    required String appointmentId,
    required DateTime date,
    required TimeOfDay start,
    required TimeOfDay end,
    required String clinic,
  }) async {
    setState(() {
      _isUpdatingAppointment = true;
    });
    try {
      final url = Uri.parse(
          '${ApiConfig.baseUrl}/API/outpatientAppointments/$appointmentId');
      final body = {
        'clinic': clinic,
        'date': date.toIso8601String(),
        'start': _formatTimeOfDay(start),
        'end': _formatTimeOfDay(end),
      };
      final response = await http.put(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(body),
      );
      if (response.statusCode == 200) {
        await _fetchOutpatientAppointments();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              Localizations.localeOf(context).languageCode == 'ar'
                  ? 'تم تحديث الموعد بنجاح'
                  : 'Appointment updated',
            ),
          ),
        );
        return;
      }
      throw Exception(response.body);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            Localizations.localeOf(context).languageCode == 'ar'
                ? 'فشل تحديث الموعد'
                : 'Failed to update appointment',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingAppointment = false;
        });
      }
    }
  }

  Future<bool> _deleteOutpatientAppointment(String appointmentId) async {
    if (appointmentId.isEmpty) return false;
    try {
      final url = Uri.parse(
          '${ApiConfig.baseUrl}/API/outpatientAppointments/$appointmentId');
      final response = await http.delete(url);
      if (response.statusCode == 200 || response.statusCode == 204) {
        await _fetchOutpatientAppointments();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Map<String, dynamic> _normalizeOutpatientAppointmentRow(
      Map<String, dynamic> raw) {
    final dateValue = raw['APPOINTMENT_DATE'] ?? raw['date'];
    final startValue = raw['START_TIME'] ?? raw['start'];
    final endValue = raw['END_TIME'] ?? raw['end'];
    final clinicValue = raw['CLINIC'] ?? raw['clinic'];
    final statusValue = raw['STATUS'] ?? raw['status'];
    final idValue = raw['ID'] ?? raw['id'] ?? raw['key'] ?? '';
    final serialValue = raw['SERIAL'] ?? raw['serial'];

    return {
      'key': idValue,
      'id': idValue,
      'date': dateValue?.toString(),
      'start': startValue?.toString(),
      'end': endValue?.toString(),
      'patientName': raw['PATIENT_NAME'] ?? raw['patientName'],
      'clinic': clinicValue,
      'status': statusValue,
      'serial': serialValue,
    };
  }

  List<Map<String, dynamic>> _sortAppointmentsList(
      List<Map<String, dynamic>> list) {
    final sorted = List<Map<String, dynamic>>.from(list);
    sorted.sort(_appointmentComparator);
    return sorted;
  }

  int _appointmentComparator(Map<String, dynamic> a, Map<String, dynamic> b) {
    final first = _parseAppointmentDateTime(
        a['date']?.toString(), a['start']?.toString());
    final second = _parseAppointmentDateTime(
        b['date']?.toString(), b['start']?.toString());
    if (first != null && second != null) return second.compareTo(first);
    if (first != null) return -1;
    if (second != null) return 1;
    return 0;
  }

  DateTime? _parseAppointmentDateTime(String? date, String? time) {
    if (date == null || date.isEmpty) return null;
    final cleanedDate = date.split('T')[0];
    final cleanedTime = (time ?? '00:00').trim();
    return DateTime.tryParse('$cleanedDate $cleanedTime');
  }

  String _formatAppointmentDate(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return '';
    return rawDate.split('T')[0];
  }

  DateTime? _parseDate(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return null;
    return DateTime.tryParse(rawDate.split('T')[0]);
  }

  TimeOfDay? _parseTimeOfDay(String? value) {
    if (value == null || value.isEmpty) return null;
    final cleaned = value.replaceAll(RegExp(r'[^0-9:]'), '').trim();
    final parts = cleaned.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  String _formatTimeOfDay(TimeOfDay value) {
    return MaterialLocalizations.of(context).formatTimeOfDay(value);
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2101),
    );
    if (picked != null) {
      setState(() {
        selectedDate = picked;
      });
    }
  }

  Future<void> _pickTime(bool isStart) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          startTime = picked;
        } else {
          endTime = picked;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isTablet = width >= 600;
    return Scaffold(
      appBar: AppBar(
        title: Text(Localizations.localeOf(context).languageCode == 'ar'
            ? 'مواعيدي'
            : 'My Appointments'),
        backgroundColor: const Color(0xFF2A7A94),
        centerTitle: true,
        elevation: 2,
      ),
      drawer: StudentSidebar(
        allowedFeatures: const <String>[
          'view_examinations',
          'add_patient',
          'appointments',
          'xray_upload',
        ],
        studentName: _studentName,
        studentImageUrl: _studentImageUrl,
        studentId: _currentStudentId,
        onFeatureTap: (context, feature) {
          if (feature == 'xray_upload') {
            _openStudentXrayUpload(context);
          }
        },
      ),
      backgroundColor: Colors.grey[100],
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isTablet ? 40 : 12,
          vertical: isTablet ? 30 : 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      Localizations.localeOf(context).languageCode == 'ar'
                          ? 'إضافة موعد جديد'
                          : 'Add New Appointment',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: isTablet ? 22 : 18,
                        color: const Color(0xFF2A7A94),
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _patientController,
                      keyboardType: TextInputType.number,
                      maxLength: 9,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText:
                            Localizations.localeOf(context).languageCode == 'ar'
                                ? 'أدخل رقم هوية المريض'
                                : 'Enter patient ID number',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                        counterText: '',
                      ),
                      onChanged: _handlePatientIdChanged,
                    ),
                    if (_patientController.text.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Row(
                          children: [
                            Text(
                              '$_patientIdDigitCount/9',
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.black54),
                            ),
                            if (_isSearchingPatient) ...[
                              const SizedBox(width: 12),
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                Localizations.localeOf(context).languageCode ==
                                        'ar'
                                    ? 'جاري البحث عن المريض...'
                                    : 'Searching patient...',
                                style: const TextStyle(
                                    fontSize: 13, color: Colors.black54),
                              ),
                            ],
                          ],
                        ),
                      ),
                    if (!_isIdLengthValid && _patientController.text.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text(
                          Localizations.localeOf(context).languageCode == 'ar'
                              ? 'رقم الهوية يجب أن يكون مكوناً من 9 أرقام'
                              : 'ID number must be exactly 9 digits',
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    if (selectedPatientName.isNotEmpty &&
                        !_patientNotFound &&
                        !_isPendingPatient)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text(
                          Localizations.localeOf(context).languageCode == 'ar'
                              ? 'اسم المريض: $selectedPatientName'
                              : 'Patient Name: $selectedPatientName',
                          style: const TextStyle(
                              color: Colors.green, fontWeight: FontWeight.bold),
                        ),
                      ),
                    if (_isPendingPatient)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text(
                          Localizations.localeOf(context).languageCode == 'ar'
                              ? 'رقم الهوية قيد الموافقة'
                              : 'ID number pending approval',
                          style: const TextStyle(
                              color: Colors.orange,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    if (_patientNotFound)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text(
                          Localizations.localeOf(context).languageCode == 'ar'
                              ? 'المريض غير موجود في سجلات المرضى'
                              : 'Patient not found in the patients table.',
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    const SizedBox(height: 18),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth < 400) {
                          // شاشة صغيرة: رتبهم عمودي
                          return Column(
                            children: [
                              OutlinedButton.icon(
                                icon: const Icon(Icons.calendar_today,
                                    color: Color(0xFF2A7A94)),
                                label: Text(
                                  selectedDate == null
                                      ? (Localizations.localeOf(context)
                                                  .languageCode ==
                                              'ar'
                                          ? 'اختر اليوم'
                                          : 'Select day')
                                      : '${selectedDate!.year}/${selectedDate!.month}/${selectedDate!.day}',
                                  style:
                                      const TextStyle(color: Color(0xFF2A7A94)),
                                ),
                                onPressed: _pickDate,
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.access_time,
                                    color: Color(0xFF2A7A94)),
                                label: Text(
                                  startTime == null
                                      ? (Localizations.localeOf(context)
                                                  .languageCode ==
                                              'ar'
                                          ? 'من'
                                          : 'From')
                                      : startTime!.format(context),
                                  style:
                                      const TextStyle(color: Color(0xFF2A7A94)),
                                ),
                                onPressed: () => _pickTime(true),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.access_time_filled,
                                    color: Color(0xFF2A7A94)),
                                label: Text(
                                  endTime == null
                                      ? (Localizations.localeOf(context)
                                                  .languageCode ==
                                              'ar'
                                          ? 'إلى'
                                          : 'To')
                                      : endTime!.format(context),
                                  style:
                                      const TextStyle(color: Color(0xFF2A7A94)),
                                ),
                                onPressed: () => _pickTime(false),
                              ),
                            ],
                          );
                        } else {
                          // شاشة كبيرة: رتبهم أفقي
                          return Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(Icons.calendar_today,
                                      color: Color(0xFF2A7A94)),
                                  label: Text(
                                    selectedDate == null
                                        ? (Localizations.localeOf(context)
                                                    .languageCode ==
                                                'ar'
                                            ? 'اختر اليوم'
                                            : 'Select day')
                                        : '${selectedDate!.year}/${selectedDate!.month}/${selectedDate!.day}',
                                    style: const TextStyle(
                                        color: Color(0xFF2A7A94)),
                                  ),
                                  onPressed: _pickDate,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(Icons.access_time,
                                      color: Color(0xFF2A7A94)),
                                  label: Text(
                                    startTime == null
                                        ? (Localizations.localeOf(context)
                                                    .languageCode ==
                                                'ar'
                                            ? 'من'
                                            : 'From')
                                        : startTime!.format(context),
                                    style: const TextStyle(
                                        color: Color(0xFF2A7A94)),
                                  ),
                                  onPressed: () => _pickTime(true),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(Icons.access_time_filled,
                                      color: Color(0xFF2A7A94)),
                                  label: Text(
                                    endTime == null
                                        ? (Localizations.localeOf(context)
                                                    .languageCode ==
                                                'ar'
                                            ? 'إلى'
                                            : 'To')
                                        : endTime!.format(context),
                                    style: const TextStyle(
                                        color: Color(0xFF2A7A94)),
                                  ),
                                  onPressed: () => _pickTime(false),
                                ),
                              ),
                            ],
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 18),
                    _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // اختيار العيادة للعيادات الخارجية
                              DropdownButtonFormField<String>(
                                initialValue: selectedOutpatientClinic,
                                decoration: InputDecoration(
                                  labelText: Localizations.localeOf(context)
                                              .languageCode ==
                                          'ar'
                                      ? 'اختر العيادة الخارجية'
                                      : 'Select Outpatient Clinic',
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                                items: outpatientClinics
                                    .map((clinic) => DropdownMenuItem<String>(
                                          value: clinic,
                                          child: Text(clinic),
                                        ))
                                    .toList(),
                                onChanged: (val) {
                                  setState(() {
                                    selectedOutpatientClinic = val;
                                  });
                                },
                                validator: (val) {
                                  if (val == null || val.isEmpty) {
                                    return Localizations.localeOf(context)
                                                .languageCode ==
                                            'ar'
                                        ? 'يرجى اختيار العيادة'
                                        : 'Please select a clinic';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 10),
                              ElevatedButton.icon(
                                icon: const Icon(Icons.local_hospital,
                                    color: Colors.white),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green[700],
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  textStyle: TextStyle(
                                      fontSize: isTablet ? 18 : 16,
                                      color: Colors.white),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: _addOutpatientAppointment,
                                label: Text(
                                  Localizations.localeOf(context)
                                              .languageCode ==
                                          'ar'
                                      ? 'حجز للعيادات الخارجية'
                                      : 'Book Outpatient Appointment',
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              Localizations.localeOf(context).languageCode == 'ar'
                  ? 'مواعيد العيادات الخارجية'
                  : 'Outpatient Appointments',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: isTablet ? 18 : 15,
                color: Colors.green[900],
              ),
            ),
            const SizedBox(height: 8),
            Builder(
              builder: (context) {
                if (outpatientAppointments.isEmpty) {
                  return const Center(child: Text('لا يوجد مواعيد'));
                }
                final sortedAppointments = _sortAppointmentsList(
                  List<Map<String, dynamic>>.from(outpatientAppointments),
                );
                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: sortedAppointments.length,
                  itemBuilder: (context, index) {
                    final appt = sortedAppointments[index];
                    final serialValue = appt['serial'] ?? (index + 1);
                    final appointmentId =
                        (appt['id'] ?? appt['key'])?.toString() ?? '';
                    final dateLabel =
                        _formatAppointmentDate(appt['date']?.toString());
                    final startLabel = appt['start']?.toString() ?? '';
                    final endLabel = appt['end']?.toString() ?? '';
                    final patientName = appt['patientName']?.toString() ?? '';
                    final clinicLabel = appt['clinic']?.toString() ?? '';
                    final statusLabel = appt['status']?.toString() ?? '';
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      elevation: 2,
                      color: Colors.green[50],
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.green[700],
                          child: Text(
                            serialValue.toString(),
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                        title: Text(
                          (Localizations.localeOf(context).languageCode == 'ar'
                                  ? 'اليوم: '
                                  : 'Day: ') +
                              dateLabel,
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                "${Localizations.localeOf(context).languageCode == 'ar' ? 'من: ' : 'From: '}$startLabel"),
                            Text(
                                "${Localizations.localeOf(context).languageCode == 'ar' ? 'إلى: ' : 'To: '}$endLabel"),
                            Text(
                                (Localizations.localeOf(context).languageCode ==
                                            'ar'
                                        ? 'المريض: '
                                        : 'Patient: ') +
                                    patientName),
                            Text(
                              (Localizations.localeOf(context).languageCode ==
                                          'ar'
                                      ? 'العيادة: '
                                      : 'Clinic: ') +
                                  clinicLabel,
                              style: const TextStyle(
                                  color: Colors.teal,
                                  fontWeight: FontWeight.bold),
                            ),
                            if (statusLabel.isNotEmpty)
                              Text(
                                statusLabel,
                                style: const TextStyle(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold),
                              ),
                            Text(
                              Localizations.localeOf(context).languageCode ==
                                      'ar'
                                  ? 'موعد عيادات خارجية'
                                  : 'Outpatient Appointment',
                              style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              tooltip: 'Edit appointment',
                              onPressed: () {
                                _showEditOutpatientAppointment(appt);
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              tooltip: 'حذف الموعد',
                              onPressed: () async {
                                if (appointmentId.isEmpty) return;
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: Text(Localizations.localeOf(context)
                                                .languageCode ==
                                            'ar'
                                        ? 'تأكيد الحذف'
                                        : 'Confirm Deletion'),
                                    content: Text(Localizations.localeOf(
                                                    context)
                                                .languageCode ==
                                            'ar'
                                        ? 'هل أنت متأكد أنك تريد حذف هذا الموعد؟'
                                        : 'Are you sure you want to delete this appointment?'),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(false),
                                        child: Text(
                                            Localizations.localeOf(context)
                                                        .languageCode ==
                                                    'ar'
                                                ? 'لا'
                                                : 'No'),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(context).pop(true),
                                        child: Text(
                                            Localizations.localeOf(context)
                                                        .languageCode ==
                                                    'ar'
                                                ? 'نعم'
                                                : 'Yes'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true) {
                                  final success =
                                      await _deleteOutpatientAppointment(
                                          appointmentId);
                                  final message = success
                                      ? (Localizations.localeOf(context)
                                                  .languageCode ==
                                              'ar'
                                          ? 'تم حذف الموعد بنجاح'
                                          : 'Appointment deleted successfully')
                                      : (Localizations.localeOf(context)
                                                  .languageCode ==
                                              'ar'
                                          ? 'تعذر حذف الموعد'
                                          : 'Unable to delete appointment');
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(message),
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
// ...existing code...
          ],
        ),
      ),
    );
  }
}
