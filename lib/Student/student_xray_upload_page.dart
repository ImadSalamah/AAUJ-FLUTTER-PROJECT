// ignore_for_file: use_build_context_synchronously, duplicate_ignore

import 'dart:convert';
import 'dart:typed_data';

import 'package:dcs/config/api_config.dart';
import 'package:dcs/services/auth_http_client.dart' as http;
import 'package:dcs/services/upload_image_to_server.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dcs/services/image_processing_service.dart';

import '../Student/student_sidebar.dart';

class StudentXrayUploadPage extends StatefulWidget {
  final String studentId;
  final String? studentName;
  final String? studentImageUrl;

  const StudentXrayUploadPage({
    super.key,
    required this.studentId,
    this.studentName,
    this.studentImageUrl,
  });

  @override
  State<StudentXrayUploadPage> createState() => _StudentXrayUploadPageState();
}

class _StudentXrayUploadPageState extends State<StudentXrayUploadPage> {
  XFile? xrayImage;
  List<Uint8List> xrayImageBytes = [];  // تغيير من صورة واحدة إلى قائمة
  bool _isUploading = false;
  List<Map<String, dynamic>> requests = [];
  List<Map<String, dynamic>> _uploadedImagesForRequest = [];
  Map<String, dynamic>? selectedRequest;
  String? _completedRequestId;
  bool _loadingRequests = true;
  bool _loadingUploadedImages = false;
  String? _studentStudyYear;

  @override
  void initState() {
    super.initState();
    _fetchStudentData();
    _fetchRequests();
  }

  // جلب بيانات الطالب بما فيها STUDY_YEAR
  Future<void> _fetchStudentData() async {
    try {
      final url = Uri.parse('${ApiConfig.baseUrl}/API/students/${widget.studentId}');
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final decoded = _tryDecodeJsonResponse(response);
        if (decoded != null) {
          final studyYear = decoded['STUDY_YEAR'] ?? 
                           decoded['study_year'] ?? 
                           decoded['studyYear'];
          if (mounted && studyYear != null) {
            setState(() {
              _studentStudyYear = studyYear.toString();
            });
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ فشل في جلب بيانات الطالب: $e');
    }
  }

  // دالة رفع الصورة عبر REST API العام
  Future<String?> _uploadImageToServer(dynamic image, {String? folder}) async {
    try {
      final prefix = folder != null ? '$folder/' : '';
      final fileName =
          '${prefix}xray-${DateTime.now().millisecondsSinceEpoch}.jpg';

      return uploadImageToServer(
        image,
        fileName: fileName,
      );
    } catch (e) {
      debugPrint('❌ خطأ في رفع الصورة: $e');
      return null;
    }
  }

  Future<void> _fetchRequests() async {
    setState(() {
      _loadingRequests = true;
    });

    try {
      final handled = await _fetchRequestsFromStudentEndpoint();
      if (!handled) {
        await _fetchRequestsFromGeneralEndpoint();
      }
    } catch (_) {
      setState(() {
        requests = [];
        _loadingRequests = false;
      });
    }
  }

  Future<bool> _fetchRequestsFromStudentEndpoint() async {
    final url = Uri.parse(
      '${ApiConfig.baseUrl}/API/student-xray-request/${widget.studentId}',
    );
    final response = await http.get(url);

    if (response.statusCode != 200) return false;
    final decoded = _tryDecodeJsonResponse(response);
    if (decoded == null) return false;
    try {
      List<Map<String, dynamic>> requestsData = [];

      if (decoded is List) {
        requestsData = decoded.whereType<Map<String, dynamic>>().toList();
      } else if (decoded is Map<String, dynamic>) {
        if (decoded['success'] != true) return false;
        final dataField = decoded['data'];
        if (dataField is List) {
          requestsData =
              dataField.whereType<Map<String, dynamic>>().toList();
        } else {
          return false;
        }
      } else {
        return false;
      }

      final normalized = _normalizeRequestList(requestsData);
      _setRequestState(normalized);
      return true;
    } catch (e) {
      debugPrint('❌ فشل في تحليل بيانات طلبات الأشعة للطالب: $e');
      return false;
    }
  }

  Future<void> _fetchRequestsFromGeneralEndpoint() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/API/xray_requests').replace(
      queryParameters: {'studentId': widget.studentId},
    );
    try {
      final response = await http.get(uri);
      if (response.statusCode == 200) {
        final dynamic decoded = _tryDecodeJsonResponse(response);
        if (decoded != null) {
          final listData = () {
            if (decoded is List) return decoded;
            if (decoded is Map && decoded['data'] is List) {
              return decoded['data'] as List;
            }
            return null;
          }();

          if (listData != null) {
            final normalized = _normalizeRequestList(
              listData.whereType<Map<String, dynamic>>().toList(),
            );
            _setRequestState(normalized);
            return;
          }
        }
      }
    } catch (e) {
      debugPrint('❌ فشل تحميل طلبات الأشعة: $e');
    }

    setState(() {
      requests = [];
      _loadingRequests = false;
    });
  }

  List<Map<String, dynamic>> _normalizeRequestList(
      List<Map<String, dynamic>> rawList) {
    return rawList
        .where((req) {
          // التأكد من أن الطلب يخص الطالب الحالي
          final reqStudentId = (req['student_id'] ?? req['STUDENT_ID'])?.toString() ?? '';
          return reqStudentId == widget.studentId;
        })
        .map((req) {
          String? status = req['status'] ?? req['STATUS'];
          status = status?.toString().toLowerCase();

          final cloudinaryUrl = req['cloudinary_url'] ??
              req['CLOUDINARY_URL'] ??
              req['image_url'] ??
              req['IMAGE_URL'];
          final cleanedCloudinaryUrl = (cloudinaryUrl == null ||
                  cloudinaryUrl.toString().isEmpty ||
                  cloudinaryUrl.toString() == 'null')
              ? null
              : cloudinaryUrl;

          return {
            'request_id': req['request_id'] ?? req['REQUEST_ID'],
            'patient_id': req['patient_id'] ?? req['PATIENT_ID'],
            'patient_name': req['patient_name'] ?? req['PATIENT_NAME'],
            'student_id': req['student_id'] ?? req['STUDENT_ID'],
            'student_name': req['student_name'] ?? req['STUDENT_NAME'],
            'xray_type': req['xray_type'] ?? req['XRAY_TYPE'],
            'clinic': req['clinic'] ??
                req['CLINIC'] ??
                req['clinic_name'] ??
                req['CLINIC_NAME'],
            'jaw': req['jaw'] ?? req['JAW'],
            'side': req['side'] ?? req['SIDE'],
            'tooth': req['tooth'] ?? req['TOOTH'],
            'created_at':
                req['created_at'] ?? req['CREATED_AT'] ?? req['TIMESTAMP'],
            'status': status ?? '',
            'cloudinary_url': cleanedCloudinaryUrl,
          };
        })
        .toList();
  }

  void _setRequestState(List<Map<String, dynamic>> normalized) {
    setState(() {
      requests = normalized;
      _loadingRequests = false;
    });
  }

  Future<void> _fetchUploadedImagesForRequest(String requestId) async {
    setState(() {
      _loadingUploadedImages = true;
      _uploadedImagesForRequest = [];
    });

    try {
      final uri = Uri.parse(
          '${ApiConfig.baseUrl}/API/xray-images/request/$requestId');
      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final dynamic data = _tryDecodeJsonResponse(response);
        if (data != null) {
          final listData = () {
            if (data is List) return data;
            if (data is Map && data['data'] is List) return data['data'] as List;
            return null;
          }();

          if (listData != null) {
            final normalized = listData.whereType<Map>().map((item) {
              String? pick(Map map, List<String> keys) {
                for (final key in keys) {
                  if (map.containsKey(key)) return map[key]?.toString();
                }
                return null;
              }

              final mapItem = Map<String, dynamic>.from(item);
              final imageUrl = pick(mapItem, ['image_url', 'IMAGE_URL']) ??
                  pick(mapItem, ['cloudinary_url', 'CLOUDINARY_URL']) ??
                  '';

              return {
                'image_id': pick(mapItem, ['image_id', 'IMAGE_ID']),
                'request_id': pick(mapItem, ['request_id', 'REQUEST_ID']),
                'patient_id': pick(mapItem, ['patient_id', 'PATIENT_ID']),
                'patient_name': pick(mapItem, ['patient_name', 'PATIENT_NAME']),
                'student_id': pick(mapItem, ['student_id', 'STUDENT_ID']),
                'student_name': pick(mapItem, ['student_name', 'STUDENT_NAME']),
                'xray_type': pick(mapItem, ['xray_type', 'XRAY_TYPE']),
                'image_url': imageUrl,
                'cloudinary_url':
                    pick(mapItem, ['cloudinary_url', 'CLOUDINARY_URL']),
                'uploaded_at': pick(mapItem,
                    ['uploaded_at', 'UPLOADED_AT', 'created_at', 'CREATED_AT']),
              };
            }).toList();

            setState(() {
              _uploadedImagesForRequest = normalized;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('❌ فشل في تحميل صور الطلب $requestId: $e');
    } finally {
      if (mounted) {
        setState(() => _loadingUploadedImages = false);
      }
    }
  }

  Future<void> _pickImage() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
      ).timeout(const Duration(seconds: 30), onTimeout: () => null);

      if (picked != null) {
        // تحقق من الحد الأقصى
        if (xrayImageBytes.length >= 2) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('الحد الأقصى صورتين فقط'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        try {
          final bytes = await ImageProcessingService.processImage(
            image: picked,
            quality: 'high',
          );

          if (bytes.isEmpty) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('الصورة فارغة أو لم تُحمل بشكل صحيح')));
            }
            return;
          }

          if (!ImageProcessingService.isFileSizeValid(bytes)) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('حجم الصورة كبير جداً. الحد الأقصى 50MB')));
            }
            return;
          }

          setState(() {
            xrayImage = picked;
            xrayImageBytes.add(bytes);  // ضيف بدل ما تستبدل
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('تم اختيار الصورة (${xrayImageBytes.length}/2)')),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('❌ خطأ في معالجة الصورة: $e')),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('❌ خطأ في اختيار الصورة: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('حدث خطأ في اختيار الصورة')));
      }
    }
  }

  void _removeImage() {
    setState(() {
      xrayImage = null;
      xrayImageBytes.clear();
    });

    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تم إزالة جميع الصور')));
  }

  // إزالة صورة معينة بالفهرس
  void _removeImageAt(int index) {
    setState(() {
      xrayImageBytes.removeAt(index);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم إزالة الصورة')),
    );
  }

  Future<void> _uploadXrayImage() async {
    if (xrayImageBytes.isEmpty || selectedRequest == null) return;

    final requestId = selectedRequest!['request_id']?.toString() ?? '';
    if (requestId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('رقم الطلب غير متوفر')),
      );
      return;
    }

    if (mounted) {
      setState(() => _isUploading = true);
    }

    try {
      debugPrint('☁️ جاري رفع ${xrayImageBytes.length} صورة...');
      
      // ارفع جميع الصور
      List<String> uploadedUrls = [];
      for (int i = 0; i < xrayImageBytes.length; i++) {
        debugPrint('📤 رفع صورة ${i + 1}/${xrayImageBytes.length}...');
        final uploadedUrl = await _uploadImageToServer(
          xrayImageBytes[i],
          folder: 'dental_xrays',
        );

        if (uploadedUrl == null || uploadedUrl.isEmpty) {
          throw Exception('فشل في رفع الصورة #${i + 1}');
        }
        uploadedUrls.add(uploadedUrl);
        debugPrint('✅ تم الرفع #${i + 1}: $uploadedUrl');
      }

      // POST واحد لكل صورة بنفس REQUEST_ID
      debugPrint('📄 جاري إنشاء سجلات الأشعة عبر POST...');
      final createUrl = Uri.parse('${ApiConfig.baseUrl}/API/xray_images');

      for (int i = 0; i < uploadedUrls.length; i++) {
        final payload = {
          'request_id': requestId,
          'xray_type': selectedRequest!['xray_type'],
          'image_url': uploadedUrls[i],
          'image_order': i + 1,
          'isLastImage': (i == uploadedUrls.length - 1),  // ✅ true للصورة الأخيرة
          'patient_id': selectedRequest!['patient_id'],
          'patient_name': selectedRequest!['patient_name'],
          'student_id': selectedRequest!['student_id'] ?? widget.studentId,
          'student_name': widget.studentName,
          'clinic': selectedRequest!['clinic'],
          'study_year': _studentStudyYear,
          'created_at': selectedRequest!['created_at'],
        }..removeWhere((key, value) =>
            value == null || (value is String && value.trim().isEmpty));

        debugPrint('📄 بيانات الإرسال #${i + 1}: $payload');

        final response = await http.post(
          createUrl,
          headers: {'Content-Type': 'application/json'},
          body: json.encode(payload),
        );

        if (response.statusCode != 200 && response.statusCode != 201) {
          throw Exception('فشل في الاتصال بالخادم: ${response.statusCode}');
        }
      }

      debugPrint('✅ تم إنشاء سجلات الأشعة بنجاح');

      if (mounted) {
        setState(() {
          _completedRequestId = requestId;
          xrayImageBytes.clear();
        });
      }

      await _fetchRequests();
      await _fetchUploadedImagesForRequest(requestId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ تم رفع ${uploadedUrls.length} صورة(صور) بنجاح'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      debugPrint('❌ خطأ في الرفع: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    const Color primaryColor = Color(0xFF2A7A94);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: const Text('رفع صورة الأشعة'),
        backgroundColor: primaryColor,
        elevation: 2,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchRequests,
            tooltip: 'تحديث',
          ),
        ],
      ),
      drawer: StudentSidebar(
        studentId: widget.studentId,
        studentName: widget.studentName,
        studentImageUrl: widget.studentImageUrl,
        allowedFeatures: const [
          'examined_patients',
          'add_patient',
          'appointments'
        ],
      ),
      body: _loadingRequests
          ? const Center(child: CircularProgressIndicator())
          : requests.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inbox, size: 64, color: Colors.grey),
                      SizedBox(height: 16),
                      Text(
                        'لا يوجد طلبات أشعة',
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : selectedRequest == null
                  ? _buildRequestsList()
                  : _buildUploadForm(),
    );
  }

  Widget _buildRequestsList() {
    // الطلبات قبل الرفع تأتي من XRAY_REQUESTS أو API العام،
    // لذلك نعرض كل ما يصل من السيرفر مع التركيز على الحالات التي تحتاج تحميل.
    final pendingRequests = requests.where(_needsUpload).toList();

    debugPrint(
        '📋 عدد الطلبات المعلقة (XRAY_REQUESTS): ${pendingRequests.length}');

    if (pendingRequests.isEmpty && _uploadedImagesForRequest.isNotEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildUploadedImagesSection(Theme.of(context).textTheme),
        ],
      );
    }

    if (pendingRequests.isEmpty && _uploadedImagesForRequest.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, size: 80, color: Colors.green),
            SizedBox(height: 16),
            Text(
              'لا توجد طلبات أشعة معلقة',
              style: TextStyle(
                  fontSize: 18,
                  color: Colors.green,
                  fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              'جميع طلباتك تم رفع صورها بنجاح',
              style: TextStyle(fontSize: 14, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: pendingRequests.length,
      itemBuilder: (context, idx) {
        final req = pendingRequests[idx];
        final patientName = req['patient_name'] ?? 'غير محدد';
        final xrayType = req['xray_type'] ?? 'غير محدد';
        final jaw = req['jaw'];
        final tooth = req['tooth'];
        final side = req['side'];
        final status = (req['status'] ?? '').toString().toLowerCase();
        final isArabicLocale =
            Localizations.localeOf(context).languageCode == 'ar';

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          child: ListTile(
            leading: const Icon(
              Icons.warning_amber,
              color: Colors.red,
            ),
            title: Text(
              'المريض: $patientName',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('نوع الأشعة: $xrayType'),
                if (jaw != null && jaw.toString().isNotEmpty)
                  Text('الفك: $jaw'),
                if (side != null && side.toString().isNotEmpty)
                  Text('الجهة: $side'),
                if (tooth != null && tooth.toString().isNotEmpty)
                  Text('السن: $tooth'),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _studentStatusBackgroundColor(status),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    _studentStatusLabel(status, isArabicLocale),
                    style: TextStyle(
                      color: _studentStatusTextColor(status),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (status == 'ready_for_student' || status == 'ready')
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      isArabicLocale
                          ? 'الفني أنهى التصوير، بإمكانك رفع الصورة الآن'
                          : 'Technician marked it done — please upload the image.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.blueGrey,
                      ),
                    ),
                  ),
              ],
            ),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              setState(() {
                selectedRequest = req;
                xrayImage = null;
                xrayImageBytes.clear();
                _completedRequestId = null;
                _uploadedImagesForRequest = [];
                _loadingUploadedImages = false;
              });
            },
          ),
        );
      },
    );
  }

  Widget _buildUploadForm() {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final size = MediaQuery.of(context).size;
    const Color primaryColor = Color(0xFF2A7A94);

    // استخراج البيانات مع قيم افتراضية
    final patientName = selectedRequest!['patient_name'] ?? 'غير محدد';
    final xrayType = selectedRequest!['xray_type'] ?? 'غير محدد';
    final jaw = selectedRequest!['jaw'];
    final side = selectedRequest!['side'];
    final tooth = selectedRequest!['tooth'];
    final createdAt = selectedRequest!['created_at'];
    final uploadCompleted = _uploadedImagesForRequest.isNotEmpty;

    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: size.width * 0.06 > 32 ? 32 : size.width * 0.06,
          vertical: 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // معلومات الطلب
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تفاصيل طلب الأشعة',
                      style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold, color: primaryColor),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow('المريض:', patientName),
                    _buildInfoRow('نوع الأشعة:', xrayType),
                    if (jaw != null && jaw.toString().isNotEmpty)
                      _buildInfoRow('الفك:', jaw.toString()),
                    if (side != null && side.toString().isNotEmpty)
                      _buildInfoRow('الجهة:', side.toString()),
                    if (tooth != null && tooth.toString().isNotEmpty)
                      _buildInfoRow('رقم السن:', tooth.toString()),
                    _buildInfoRow('تاريخ الطلب:', _formatDate(createdAt)),

                    // حالة الطلب
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: uploadCompleted
                            ? Colors.green[50]
                            : Colors.orange[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color:
                                uploadCompleted ? Colors.green : Colors.orange),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            uploadCompleted
                                ? Icons.check_circle
                                : Icons.pending,
                            color: uploadCompleted
                                ? Colors.green[700]
                                : Colors.orange[700],
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            uploadCompleted
                                ? 'تم رفع الصورة وحفظها'
                                : 'بانتظار رفع الصورة',
                            style: TextStyle(
                              color: uploadCompleted
                                  ? Colors.green[700]
                                  : Colors.orange[700],
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // معاينة الصورة
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      'صورة الأشعة',
                      style: textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: xrayImageBytes.isNotEmpty
                          ? Column(
                              children: [
                                Text(
                                  'الصور المختارة: ${xrayImageBytes.length}/2',
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF2A7A94),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: size.height * 0.3,
                                  child: Row(
                                    children: [
                                      for (int i = 0; i < xrayImageBytes.length; i++)
                                        Expanded(
                                          child: Stack(
                                            children: [
                                              ClipRRect(
                                                borderRadius: BorderRadius.circular(12),
                                                child: Image.memory(
                                                  xrayImageBytes[i],
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (context, error, stackTrace) {
                                                    return Container(
                                                      color: Colors.grey[200],
                                                      child: const Icon(Icons.error_outline, color: Colors.red),
                                                    );
                                                  },
                                                ),
                                              ),
                                              Positioned(
                                                top: 8,
                                                right: 8,
                                                child: Container(
                                                  padding: const EdgeInsets.all(4),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black54,
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: Text(
                                                    '${i + 1}/2',
                                                    style: const TextStyle(color: Colors.white, fontSize: 12),
                                                  ),
                                                ),
                                              ),
                                              Positioned(
                                                bottom: 8,
                                                right: 8,
                                                child: GestureDetector(
                                                  onTap: () => _removeImageAt(i),
                                                  child: Container(
                                                    padding: const EdgeInsets.all(4),
                                                    decoration: BoxDecoration(
                                                      color: Colors.red,
                                                      borderRadius: BorderRadius.circular(4),
                                                    ),
                                                    child: const Icon(Icons.close, color: Colors.white, size: 16),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : Container(
                              height: size.height * 0.25,
                              decoration: BoxDecoration(
                                color: Colors.grey[100],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey),
                              ),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.photo_library,
                                      size: 50, color: Colors.grey),
                                  SizedBox(height: 8),
                                  Text(
                                    'لم يتم اختيار صور (0/2)',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),

                    // أزرار التحكم
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _pickImage,
                          icon: const Icon(Icons.photo_library),
                          label: const Text('اختيار من المعرض'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                          ),
                        ),
                        if (xrayImageBytes.isNotEmpty)
                          ElevatedButton.icon(
                            onPressed: _removeImage,
                            icon: const Icon(Icons.delete),
                            label: const Text('إزالة الكل'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: xrayImageBytes.isEmpty || _isUploading
                            ? null
                            : _uploadXrayImage,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: _isUploading
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  ),
                                  SizedBox(width: 12),
                                  Text('جاري الرفع...'),
                                ],
                              )
                            : Text('رفع ${xrayImageBytes.length} صورة(صور)'),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            if (_loadingUploadedImages)
              const Center(child: CircularProgressIndicator())
            else if (_uploadedImagesForRequest.isNotEmpty)
              _buildUploadedImagesSection(textTheme),

            const SizedBox(height: 16),

            Center(
              child: TextButton(
                onPressed: () {
                  setState(() {
                    selectedRequest = null;
                    xrayImage = null;
                    xrayImageBytes.clear();
                    _uploadedImagesForRequest = [];
                    _completedRequestId = null;
                    _loadingUploadedImages = false;
                  });
                },
                child: const Text('رجوع إلى قائمة الطلبات'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadedImagesSection(TextTheme textTheme) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.photo_library, color: Color(0xFF2A7A94)),
                const SizedBox(width: 8),
                Text(
                  'الصور المسجلة لهذا الطلب',
                  style: textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (_completedRequestId != null)
                  Chip(
                    label: Text('رقم الطلب: $_completedRequestId'),
                    backgroundColor: Colors.green[50],
                    labelStyle: const TextStyle(color: Colors.green),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _uploadedImagesForRequest.length,
              itemBuilder: (context, idx) {
                final image = _uploadedImagesForRequest[idx];
                return _buildUploadedImageCard(image);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadedImageCard(Map<String, dynamic> image) {
    final imageUrl =
        (image['image_url'] ?? image['cloudinary_url'] ?? '').toString();
    final xrayType = image['xray_type']?.toString() ?? 'غير محدد';
    final uploadedAt = image['uploaded_at']?.toString() ?? '';
    final studentName = image['student_name']?.toString() ?? '';

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: imageUrl.isNotEmpty
              ? Image.network(
                  imageUrl,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 56,
                    height: 56,
                    color: Colors.grey[200],
                    child: const Icon(Icons.broken_image, color: Colors.grey),
                  ),
                )
              : Container(
                  width: 56,
                  height: 56,
                  color: Colors.grey[200],
                  child: const Icon(Icons.photo, color: Colors.grey),
                ),
        ),
        title: Text('نوع الأشعة: $xrayType'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (studentName.isNotEmpty) Text('الطالب: $studentName'),
            if (uploadedAt.isNotEmpty)
              Text('تاريخ الرفع: ${_formatDate(uploadedAt)}'),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value.isNotEmpty ? value : 'غير محدد'),
          ),
        ],
      ),
    );
  }

  Color _studentStatusBackgroundColor(String status) {
    final normalized = status.toLowerCase();
    if (normalized == 'completed') return Colors.green.shade50;
    if (normalized == 'ready_for_student' || normalized == 'ready') {
      return Colors.blue.shade50;
    }
    return Colors.orange.shade50;
  }

  Color _studentStatusTextColor(String status) {
    final normalized = status.toLowerCase();
    if (normalized == 'completed') return Colors.green.shade700;
    if (normalized == 'ready_for_student' || normalized == 'ready') {
      return Colors.blue.shade700;
    }
    return Colors.orange.shade700;
  }

  String _studentStatusLabel(String status, bool isArabic) {
    final normalized = status.toLowerCase();
    if (normalized == 'completed') {
      return isArabic ? '✅ تم رفع الصورة' : '✅ Uploaded';
    }
    if (normalized == 'ready_for_student' || normalized == 'ready') {
      return isArabic
          ? '🟢 تم التصوير، يمكنك رفع الصورة'
          : '🟢 Ready for your upload';
    }
    return isArabic ? '🟠 بانتظار تصوير فني الأشعة' : '🟠 Awaiting imaging';
  }

  bool _needsUpload(Map<String, dynamic> request) {
    final status = (request['status'] ?? '').toString().toLowerCase();
    const completedStatuses = {
      'completed',
      'archived',
      'cancelled',
      'ready',
    };
    if (completedStatuses.contains(status)) return false;
    final cloudinaryUrl = request['cloudinary_url'] ?? request['image_url'];
    if (cloudinaryUrl != null &&
        cloudinaryUrl.toString().isNotEmpty &&
        cloudinaryUrl.toString().toLowerCase() != 'null') {
      return false;
    }
    return true;
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'غير محدد';

    try {
      final dateStr = date.toString();
      if (dateStr.contains('T')) {
        return dateStr.split('T').first;
      }
      return dateStr.split(' ').first;
    } catch (e) {
      return date.toString();
    }
  }

  dynamic _tryDecodeJsonResponse(http.Response response) {
    final trimmed = response.body.trimLeft();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('<')) {
      debugPrint(
          '⚠️ تم استلام استجابة HTML من ${response.request?.method} ${response.request?.url}');
      return null;
    }

    try {
      return json.decode(response.body);
    } catch (e) {
      debugPrint(
          '❌ فشل في تحليل JSON من ${response.request?.method} ${response.request?.url}: $e');
      return null;
    }
  }
}
