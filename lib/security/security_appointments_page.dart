import 'dart:convert';
import 'dart:typed_data';

import 'package:dcs/config/api_config.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:flutter/material.dart';

class SecurityAppointmentsPage extends StatefulWidget {
  const SecurityAppointmentsPage({super.key});

  @override
  State<SecurityAppointmentsPage> createState() =>
      _SecurityAppointmentsPageState();
}

class _SecurityAppointmentsPageState extends State<SecurityAppointmentsPage> {
  static const Color _primaryColor = Color(0xFF2A7A94);
  static const Color _backgroundColor = Color(0xFFF3F5F7);
  static const Color _cardColor = Colors.white;
  static const Color _borderColor = Color(0xFFEEEEEE);
  static const Color _textPrimary = Color(0xFF333333);
  static const Color _textSecondary = Color(0xFF666666);

  BoxDecoration get _panelDecoration => BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            // ignore: deprecated_member_use
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      );

  static const List<String> _patientImageFields = [
    'PATIENT_ID_IMAGE',
    'patientIdImage',
    'PATIENT_IMAGE',
    'patient_image',
    'idImage',
    'IDIMAGE',
    'id_image',
    'ID_IMAGE',
    'image',
    'IMAGE',
    'IMAGE_URL',
    'image_url',
    'patientImageUrl',
    'PATIENT_IMAGE_URL',
    'patientPhoto',
    'patient_photo',
    'photo',
    'PHOTO',
  ];

  Map<String, dynamic>? _safeMap(dynamic value) {
    if (value == null) return null;
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }

  String? _resolveOutpatientStudentName(Map<String, dynamic> appointment) {
    final raw = appointment['STUDENT_NAME'] ??
        appointment['studentName'] ??
        appointment['studentFullName'] ??
        appointment['student_full_name'];
    if (raw != null && raw.toString().trim().isNotEmpty) {
      return raw.toString().trim();
    }

    final studentRecord = _safeMap(appointment['STUDENT']) ??
        _safeMap(appointment['student']) ??
        _safeMap(appointment['STUDENT_DATA']) ??
        _safeMap(appointment['studentData']);
    if (studentRecord != null) {
      final nested = studentRecord['FULL_NAME'] ??
          studentRecord['NAME'] ??
          studentRecord['studentName'] ??
          studentRecord['fullName'];
      if (nested != null && nested.toString().trim().isNotEmpty) {
        return nested.toString().trim();
      }
    }
    return null;
  }

  String? _resolveImageValue(dynamic value) {
    if (value == null) return null;
    if (value is Uint8List) {
      final encoded = base64Encode(value);
      return 'data:image/jpeg;base64,$encoded';
    }
    if (value is List<int>) {
      final encoded = base64Encode(value);
      return 'data:image/jpeg;base64,$encoded';
    }
    if (value is Map) {
      for (final key in [
        'url',
        'URL',
        'path',
        'PATH',
        'value',
        'VALUE',
        'link',
        'LINK'
      ]) {
        final nested = _resolveImageValue(value[key]);
        if (nested != null) return nested;
      }
    }
    final cleaned = value.toString().trim();
    if (cleaned.isEmpty || cleaned.toLowerCase() == 'null') return null;
    return cleaned;
  }

  String? _scanForImageInMap(Map<String, dynamic>? data) {
    if (data == null) return null;
    for (final field in _patientImageFields) {
      final candidate = _resolveImageValue(data[field]);
      if (candidate != null) {
        return candidate;
      }
    }
    return null;
  }

  String? _extractPatientIdImage(Map<String, dynamic> appointment) {
    final rawImage = _scanForImageInMap(appointment) ??
        _scanForImageInMap(_safeMap(appointment['PATIENT'])) ??
        _scanForImageInMap(_safeMap(appointment['patient'])) ??
        _scanForImageInMap(_safeMap(appointment['PATIENT_DATA'])) ??
        _scanForImageInMap(_safeMap(appointment['patientData']));
    if (rawImage == null) return null;
    return _normalizeImageUrl(rawImage);
  }

  String _buildAbsoluteUrl(String path) {
    final base = ApiConfig.baseUrl;
    final normalizedBase =
        base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '$normalizedBase$normalizedPath';
  }

  String? _normalizeImageUrl(String raw) {
    var url = raw.trim();
    if (url.isEmpty || url.toLowerCase() == 'null') {
      return null;
    }
    if (url.startsWith('data:')) {
      return url;
    }
    if (url.startsWith('/')) {
      url = _buildAbsoluteUrl(url);
    } else if (url.startsWith('http://') || url.startsWith('https://')) {
      // leave as-is
    } else if (url.contains('res.cloudinary.com')) {
      var normalized = url;
      if (!normalized.startsWith('http')) {
        normalized = 'https://$normalized';
      }
      url = normalized.replaceFirst('https://https://', 'https://');
    } else {
      url = _buildAbsoluteUrl(url);
    }
    final fixed = _fixCloudinaryUrl(url);
    return fixed ?? url;
  }

  String? _fixCloudinaryUrl(String url) {
    try {
      if (url.contains('res.cloudinary.com')) {
        final regex = RegExp(r'/v(\d+)/');
        final match = regex.firstMatch(url);
        if (match != null) {
          final timestamp = match.group(1);
          if (timestamp != null && timestamp.length > 10) {
            final validTimestamp = timestamp.substring(0, 10);
            return url.replaceFirst('/v$timestamp/', '/v$validTimestamp/');
          }
        }
      }
    } catch (_) {
      // ignore
    }
    return null;
  }

  final Map<String, String?> _patientImageCache = {};
  final Map<String, Future<String?>> _patientImageRequests = {};
  final String _patientAssignmentsApi =
      '${ApiConfig.baseUrl}/API/patient_assignments';
  final Map<String, Future<String?>> _assignedStudentRequests = {};
  final Map<String, String?> _assignedStudentCache = {};

  String? _firstNonEmptyFromSource(
      Map<String, dynamic>? source, List<String> keys) {
    if (source == null) return null;
    for (final key in keys) {
      final value = source[key];
      final cleaned = value?.toString().trim();
      if (cleaned != null &&
          cleaned.isNotEmpty &&
          cleaned.toLowerCase() != 'null') {
        return cleaned;
      }
    }
    return null;
  }

  String? _resolvePatientIdentifier(Map<String, dynamic> appointment) {
    final idKeys = [
      'PATIENT_ID_NUMBER',
      'patientIdNumber',
      'IDNUMBER',
      'idNumber',
    ];
    final uidKeys = [
      'PATIENT_UID',
      'patientUid',
      'PATIENT_ID',
      'patientId',
      'ID',
      'id',
    ];

    final nestedPatient = _safeMap(appointment['patient']) ??
        _safeMap(appointment['PATIENT']) ??
        _safeMap(appointment['PATIENT_DATA']) ??
        _safeMap(appointment['patientData']);

    final idFromAppointment = _firstNonEmptyFromSource(appointment, idKeys);
    final idFromNested = _firstNonEmptyFromSource(nestedPatient, idKeys);
    final uidFromAppointment = _firstNonEmptyFromSource(appointment, uidKeys);
    final uidFromNested = _firstNonEmptyFromSource(nestedPatient, uidKeys);

    return idFromAppointment ??
        idFromNested ??
        uidFromAppointment ??
        uidFromNested;
  }

  Widget _buildOutpatientStudentAssignment(Map<String, dynamic> appointment) {
    final patientIdentifier = _resolvePatientIdentifier(appointment);
    if (patientIdentifier == null || patientIdentifier.isEmpty) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<String?>(
      future: _getAssignedStudentName(patientIdentifier),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.only(top: 4),
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }

        final assignedName = snapshot.data;
        if (assignedName != null && assignedName.trim().isNotEmpty) {
          return Text(
            'طالب العيادة: $assignedName',
            style: const TextStyle(color: _textSecondary),
          );
        }

        return const SizedBox.shrink();
      },
    );
  }

  Future<String?> _fetchAssignedStudentName(String patientId) async {
    try {
      final uri = Uri.parse('$_patientAssignmentsApi/$patientId');
      final response = await http.get(uri);
      if (response.statusCode != 200) return null;
      final decoded = json.decode(response.body);
      if (decoded is List) {
        for (final item in decoded) {
          final candidate = _extractAssignedStudentName(_safeMap(item));
          if (candidate != null) {
            return candidate;
          }
        }
      } else if (decoded is Map) {
        final candidate = _extractAssignedStudentName(_safeMap(decoded));
        if (candidate != null) {
          return candidate;
        }
        final nested = _safeMap(decoded['data']);
        final nestedCandidate = _extractAssignedStudentName(nested);
        if (nestedCandidate != null) {
          return nestedCandidate;
        }
      }
    } catch (_) {
      // ignore errors
    }
    return null;
  }

  String? _extractAssignedStudentName(Map<String, dynamic>? data) {
    if (data == null) return null;
    final fields = [
      'FULL_NAME',
      'full_name',
      'STUDENT_FULL_NAME',
      'studentFullName',
      'STUDENT_NAME',
      'studentName',
      'NAME',
      'name',
    ];
    for (final field in fields) {
      final value = data[field];
      final cleaned = value?.toString().trim();
      if (cleaned != null &&
          cleaned.isNotEmpty &&
          cleaned.toLowerCase() != 'null') {
        return cleaned;
      }
    }
    final first = data['STUDENT_FIRST_NAME'] ??
        data['student_first_name'] ??
        data['FIRST_NAME'] ??
        data['first_name'];
    final last = data['STUDENT_LAST_NAME'] ??
        data['student_last_name'] ??
        data['LAST_NAME'] ??
        data['last_name'];
    if (first != null && last != null) {
      final firstClean = first.toString().trim();
      final lastClean = last.toString().trim();
      if (firstClean.isNotEmpty || lastClean.isNotEmpty) {
        return '$firstClean ${lastClean.isEmpty ? '' : lastClean}'.trim();
      }
    }
    return null;
  }

  Future<String?> _getAssignedStudentName(String patientId) {
    final normalizedId = patientId.trim();
    if (normalizedId.isEmpty) return Future.value(null);
    if (_assignedStudentCache.containsKey(normalizedId)) {
      return Future.value(_assignedStudentCache[normalizedId]);
    }
    if (_assignedStudentRequests.containsKey(normalizedId)) {
      return _assignedStudentRequests[normalizedId]!;
    }

    final request = _fetchAssignedStudentName(normalizedId).then((value) {
      _assignedStudentCache[normalizedId] = value;
      return value;
    }).whenComplete(() {
      _assignedStudentRequests.remove(normalizedId);
    });
    _assignedStudentRequests[normalizedId] = request;
    return request;
  }

  String? _extractImageFromResponse(dynamic data) {
    if (data == null) return null;
    if (data is List) {
      for (final element in data) {
        final resolved = _extractImageFromResponse(element);
        if (resolved != null) return resolved;
      }
      return null;
    }

    final map = _safeMap(data);
    if (map == null) return null;

    final candidates = <Map<String, dynamic>?>[
      map,
      _safeMap(map['data']),
      _safeMap(map['patient']),
      _safeMap(map['PATIENT']),
      _safeMap(map['PATIENT_DATA']),
    ];

    for (final candidateMap in candidates) {
      final candidate = _scanForImageInMap(candidateMap);
      if (candidate != null) {
        return _normalizeImageUrl(candidate);
      }
    }
    return null;
  }

  Future<String?> _fetchPatientImage(String patientIdentifier) async {
    final encodedIdentifier = Uri.encodeComponent(patientIdentifier);
    final endpoints = [
      ApiConfig.uri('/API/patients/by-appointment-id/$encodedIdentifier'),
      ApiConfig.uri('/API/patients/$encodedIdentifier'),
    ];

    for (final uri in endpoints) {
      final image = await _fetchPatientImageFromUri(uri);
      if (image != null) {
        return image;
      }
    }
    return null;
  }

  Future<String?> _fetchPatientImageFromUri(Uri uri) async {
    try {
      final response = await http.get(uri);
      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        return _extractImageFromResponse(decoded);
      }
    } catch (_) {
      // ignore errors and continue with other endpoints
    }
    return null;
  }

  Future<String?> _getPatientImage(String patientIdentifier) {
    final normalizedId = patientIdentifier.trim();
    if (normalizedId.isEmpty) return Future.value(null);
    if (_patientImageCache.containsKey(normalizedId)) {
      return Future.value(_patientImageCache[normalizedId]);
    }
    if (_patientImageRequests.containsKey(normalizedId)) {
      return _patientImageRequests[normalizedId]!;
    }

    final future = _fetchPatientImage(normalizedId).then((value) {
      _patientImageCache[normalizedId] = value;
      return value;
    }).whenComplete(() {
      _patientImageRequests.remove(normalizedId);
    });
    _patientImageRequests[normalizedId] = future;
    return future;
  }

  bool _isLoading = true;
  bool _hasError = false;
  List<Map<String, dynamic>> _primaryAppointments = [];
  List<Map<String, dynamic>> _outpatientAppointments = [];
  final TextEditingController _nameController = TextEditingController();
  DateTime? _selectedDate = DateTime.now();
  String get _nameFilter => _nameController.text.trim().toLowerCase();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadAppointments();
  }

  Future<void> _loadAppointments() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    try {
      final results = await Future.wait([
        _fetchPrimaryAppointments(),
        _fetchOutpatientAppointments(),
      ]);
      setState(() {
        _primaryAppointments = results[0];
        _outpatientAppointments = results[1];
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Security appointments failed: $e');
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  void _pickFilterDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  void _clearFilterDate() {
    setState(() {
      _selectedDate = null;
    });
  }

  bool _matchesFilters(Map<String, dynamic> appointment, bool isOutpatient) {
    final patientName = (appointment['PATIENT_NAME'] ??
            appointment['patientName'] ??
            appointment['patientName'])
        .toString()
        .toLowerCase();
    if (_nameFilter.isNotEmpty && !patientName.contains(_nameFilter)) {
      return false;
    }

    if (_selectedDate != null) {
      final apptDateRaw = appointment['APPOINTMENT_DATE']?.toString() ??
          appointment['date']?.toString();
      if (apptDateRaw != null && apptDateRaw.isNotEmpty) {
        final normalized = apptDateRaw.split('T').first;
        final filterNormalized =
            _selectedDate!.toIso8601String().split('T').first;
        if (normalized != filterNormalized) {
          return false;
        }
      } else {
        return false;
      }
    }

    return true;
  }

  String _sectionTitle(bool isOutpatient) {
    return isOutpatient ? 'مواعيد العيادات العلاجية' : 'مواعيد الفحص الأولي';
  }

 Future<List<Map<String, dynamic>>> _fetchPrimaryAppointments() async {
  final url = ApiConfig.uri('/API/appointments');
  final response = await http.get(url);

  if (response.statusCode != 200) {
    throw Exception('Failed to load primary appointments');
  }

  final decoded = json.decode(response.body);

  List rawList;

  if (decoded is List) {
    rawList = decoded;
  } else if (decoded is Map && decoded['data'] is List) {
    rawList = decoded['data'];
  } else {
    throw FormatException(
        'Unexpected response format: ${decoded.runtimeType}');
  }

  return rawList
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}
Future<List<Map<String, dynamic>>> _fetchOutpatientAppointments() async {
  final url = ApiConfig.uri('/API/outpatientAppointments');
  final response = await http.get(url);

  if (response.statusCode != 200) {
    throw Exception('Failed to load outpatient appointments');
  }

  final decoded = json.decode(response.body);

  List rawList;

  if (decoded is List) {
    rawList = decoded;
  } else if (decoded is Map && decoded['data'] is List) {
    rawList = decoded['data'];
  } else {
    throw FormatException(
        'Unexpected outpatient response format: ${decoded.runtimeType}');
  }

  return rawList
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

  List<Map<String, dynamic>> get _filteredPrimaryAppointments =>
      _primaryAppointments
          .where((appointment) => _matchesFilters(appointment, false))
          .toList();

  List<Map<String, dynamic>> get _filteredOutpatientAppointments =>
      _outpatientAppointments
          .where((appointment) => _matchesFilters(appointment, true))
          .toList();

  Widget _buildAppointmentTile(
    Map<String, dynamic> appointment, {
    required bool isOutpatient,
  }) {
    final date = appointment['APPOINTMENT_DATE']?.toString() ??
        appointment['date']?.toString();
    final start =
        appointment['START_TIME']?.toString() ?? appointment['START_TIME'];
    final end = appointment['END_TIME']?.toString() ?? appointment['END_TIME'];
    final patientName = appointment['PATIENT_NAME'] ??
        appointment['patientName'] ??
        appointment['PATIENT_NAME'];
    final patientId = appointment['PATIENT_ID_NUMBER'] ??
        appointment['patientIdNumber'] ??
        appointment['PATIENT_ID_NUMBER'];
    final clinic = appointment['CLINIC'] ??
        appointment['clinic'] ??
        appointment['clinicName'] ??
        'F';
    final studentId =
        appointment['STUDENT_ID'] ?? appointment['studentId'] ?? '';
    final rawStudentName = appointment['STUDENT_NAME'] ??
        appointment['studentName'] ??
        appointment['studentFullName'] ??
        appointment['student_full_name'];
    final studentRecord = appointment['STUDENT'] ??
        appointment['student'] ??
        appointment['STUDENT_DATA'] ??
        appointment['studentData'];
    final studentFromRecord = studentRecord is Map
        ? studentRecord['FULL_NAME'] ??
            studentRecord['NAME'] ??
            studentRecord['studentName'] ??
            studentRecord['fullName']
        : null;
    final studentName = rawStudentName ?? studentFromRecord;
    final outpatientStudentName =
        isOutpatient ? _resolveOutpatientStudentName(appointment) : null;
    const dateLabel = 'التاريخ';
    const clinicLabel = 'العيادة';
    const studentIdLabel = 'رقم الطالب';
    const primaryLabel = 'الفحص الأساسي';
    const idLabel = 'الهوية';

    final leading = _buildAppointmentLeading(appointment, isOutpatient);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: _panelDecoration,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leading,
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  patientName?.toString() ?? 'مجهول',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                if (date != null)
                  Text(
                    '$dateLabel: ${date.toString().split('T')[0]} '
                    '(${start ?? ''} - ${end ?? ''})',
                    style: const TextStyle(color: _textSecondary),
                  ),
                if (studentName != null && studentName.toString().isNotEmpty)
                  Text('اسم الطالب: ${studentName.toString()}',
                      style: const TextStyle(color: _textSecondary)),
                if (outpatientStudentName != null &&
                    outpatientStudentName.isNotEmpty)
                  Text('طالب العيادة: $outpatientStudentName',
                      style: const TextStyle(color: _textSecondary))
                else if (isOutpatient)
                  _buildOutpatientStudentAssignment(appointment),
                if (patientId != null)
                  Text('$idLabel: ${patientId.toString()}',
                      style: const TextStyle(color: _textSecondary)),
                if (clinic != null)
                  Text(
                    isOutpatient
                        ? '$clinicLabel: $clinic'
                        : '$clinicLabel: ${clinic.toString().isEmpty ? primaryLabel : clinic}',
                    style: const TextStyle(color: _textSecondary),
                  ),
                if (studentId != null && studentId.toString().isNotEmpty)
                  Text('$studentIdLabel: $studentId',
                      style: const TextStyle(color: _textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppointmentLeading(
    Map<String, dynamic> appointment,
    bool isOutpatient,
  ) {
    final idImageUrl = _extractPatientIdImage(appointment);
    if (idImageUrl != null) {
      return _buildAppointmentThumbnail(idImageUrl, isOutpatient);
    }

    final patientIdentifier = _resolvePatientIdentifier(appointment);
    if (patientIdentifier == null) {
      return _buildDefaultLeading(isOutpatient);
    }

    return FutureBuilder<String?>(
      future: _getPatientImage(patientIdentifier),
      builder: (context, snapshot) {
        final imageUrl = snapshot.data;
        if (imageUrl != null) {
          return _buildAppointmentThumbnail(imageUrl, isOutpatient);
        }
        return _buildDefaultLeading(
          isOutpatient,
          isLoading: snapshot.connectionState == ConnectionState.waiting,
        );
      },
    );
  }

  Widget _buildDefaultLeading(bool isOutpatient, {bool isLoading = false}) {
    return CircleAvatar(
      radius: 30,
      backgroundColor: Colors.grey[200],
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            isOutpatient ? Icons.local_hospital : Icons.medical_services,
            color: isOutpatient ? Colors.green : Colors.blueGrey,
          ),
          if (isLoading)
            const Positioned(
              bottom: 4,
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAppointmentThumbnail(String imageUrl, bool isOutpatient) {
    final imageWidget = _buildAdaptedImage(
      imageUrl,
      width: isOutpatient ? 60 : 70,
      height: isOutpatient ? 60 : 70,
    );

    if (isOutpatient) {
      return GestureDetector(
        onTap: () => _showImagePreview(imageUrl),
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.grey[200],
          ),
          child: ClipOval(child: imageWidget),
        ),
      );
    }

    return GestureDetector(
      onTap: () => _showImagePreview(imageUrl),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 70,
          height: 70,
          child: imageWidget,
        ),
      ),
    );
  }

  Widget _buildAdaptedImage(
    String imageUrl, {
    required double width,
    required double height,
  }) {
    if (imageUrl.startsWith('data:')) {
      final decoded = _decodeDataUrl(imageUrl);
      if (decoded != null) {
        return SizedBox(
          width: width,
          height: height,
          child: Image.memory(
            decoded,
            width: width,
            height: height,
            fit: BoxFit.cover,
          ),
        );
      }
      return _buildImageErrorPlaceholder(width, height);
    }

    return SizedBox(
      width: width,
      height: height,
      child: Image.network(
        imageUrl,
        width: width,
        height: height,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Center(
            child: CircularProgressIndicator(strokeWidth: 2),
          );
        },
        errorBuilder: (context, error, stackTrace) =>
            _buildImageErrorPlaceholder(width, height),
      ),
    );
  }

  Widget _buildImageErrorPlaceholder(double width, double height) {
    return Container(
      width: width,
      height: height,
      color: Colors.grey[200],
      child: const Center(
        child: Icon(Icons.broken_image, color: Colors.grey),
      ),
    );
  }

  Widget _buildPreviewImage(String imageUrl) {
    if (imageUrl.startsWith('data:')) {
      final decoded = _decodeDataUrl(imageUrl);
      if (decoded != null) {
        return Image.memory(
          decoded,
          fit: BoxFit.contain,
        );
      }
      return const Center(
        child: Icon(Icons.broken_image, size: 60, color: Colors.white),
      );
    }
    return Image.network(
      imageUrl,
      fit: BoxFit.contain,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return const Center(child: CircularProgressIndicator());
      },
      errorBuilder: (context, error, stackTrace) => const Center(
        child: Icon(Icons.broken_image, size: 60, color: Colors.white),
      ),
    );
  }

  Uint8List? _decodeDataUrl(String dataUrl) {
    try {
      final commaIndex = dataUrl.indexOf(',');
      final payload =
          commaIndex >= 0 ? dataUrl.substring(commaIndex + 1) : dataUrl;
      return base64Decode(payload);
    } catch (_) {
      return null;
    }
  }

  Widget _buildSection(String title, List<Map<String, dynamic>> items,
      {required bool isOutpatient}) {
    final sectionChildren = <Widget>[
      Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 18,
          color: _primaryColor,
        ),
      ),
      const SizedBox(height: 12),
      ...items.map(
          (item) => _buildAppointmentTile(item, isOutpatient: isOutpatient)),
    ];

    if (items.isEmpty) {
      sectionChildren
        ..clear()
        ..addAll([
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: _primaryColor,
            ),
          ),
          const SizedBox(height: 8),
          const Text('لا توجد مواعيد'),
        ]);
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: _panelDecoration,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: sectionChildren,
      ),
    );
  }

  void _showImagePreview(String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 60),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            color: Colors.black,
            child: InteractiveViewer(
              panEnabled: true,
              child: _buildPreviewImage(imageUrl),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return Container(
      decoration: _panelDecoration,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'اسم المريض',
              prefixIcon: Icon(Icons.person_search),
              border: OutlineInputBorder(),
              filled: true,
              fillColor: Colors.white,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today),
                  label: Text(
                    _selectedDate == null
                        ? 'تصفية حسب التاريخ'
                        : '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}',
                    style: const TextStyle(color: _textSecondary),
                  ),
                  onPressed: _pickFilterDate,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: _borderColor),
                  ),
                ),
              ),
              if (_selectedDate != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.clear),
                  color: Colors.redAccent,
                  onPressed: _clearFilterDate,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          title: const Text('مواعيد الأمن'),
          backgroundColor: _primaryColor,
          centerTitle: true,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _hasError
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'فشل تحميل المواعيد',
                          style: TextStyle(color: _textSecondary),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadAppointments,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryColor,
                          ),
                          child: const Text('أعد المحاولة'),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadAppointments,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildFilters(),
                          const SizedBox(height: 12),
                          _buildSection(
                            _sectionTitle(false),
                            _filteredPrimaryAppointments,
                            isOutpatient: false,
                          ),
                          const SizedBox(height: 24),
                          _buildSection(
                            _sectionTitle(true),
                            _filteredOutpatientAppointments,
                            isOutpatient: true,
                          ),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}
