import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dcs/auth_service.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

Future<String?> uploadImageToServer(
  dynamic image, {
  String fieldName = 'image',
  String? fileName,
  String? token,
  Duration timeout = const Duration(seconds: 60),
}) async {
  try {
    final authToken = token ?? await AuthService.getToken();
    if (authToken == null || authToken.isEmpty) {
      debugPrint('Upload aborted: missing auth token');
      return null;
    }

    final effectiveFileName =
        fileName ?? 'image-${DateTime.now().millisecondsSinceEpoch}.jpg';
    final multipartFile =
        await _buildMultipartFile(image, fieldName, effectiveFileName);
    if (multipartFile == null) {
      debugPrint('Upload aborted: unsupported image type ${image.runtimeType}');
      return null;
    }

    return await _attemptUpload(
      multipartFile: multipartFile,
      authToken: authToken,
      timeout: timeout,
    );
  } on SocketException {
    debugPrint('Upload error: no internet connection');
    throw Exception('لا يوجد اتصال بالإنترنت');
  } on TimeoutException {
    rethrow;
  } catch (e, st) {
    debugPrint('Upload error: $e\n$st');
    rethrow;
  }
}

/// ✅ محاولتين فقط — الثانية بعد 3 ثواني لو timeout
Future<String?> _attemptUpload({
  required http.MultipartFile multipartFile,
  required String authToken,
  required Duration timeout,
}) async {
  final uri = Uri.parse("https://dcs.aaup.edu/API/upload");

  for (int attempt = 1; attempt <= 2; attempt++) {
    try {
      debugPrint('📤 Upload attempt $attempt...');

      final request = http.MultipartRequest("POST", uri);
      request.headers.addAll({
        "Authorization": "Bearer $authToken",
        "Accept": "application/json",
      });
      request.files.add(multipartFile);

      final httpResponse = await request.send().timeout(
        timeout,
        onTimeout: () {
          throw TimeoutException('انتهت مهلة الرفع', timeout);
        },
      );

      final responseBody = await httpResponse.stream.bytesToString();
      debugPrint(
          '📥 Response ${httpResponse.statusCode}: $responseBody');

      if (httpResponse.statusCode == 200 ||
          httpResponse.statusCode == 201) {
        final url = _extractUploadedUrl(responseBody);
        if (url != null && url.isNotEmpty) {
          debugPrint('✅ Upload successful: $url');
          return url;
        }
        // ✅ السيرفر رد بـ 200 بس ما قدرنا نقرأ الـ URL
        // نرجع الـ responseBody كـ fallback بدل null
        debugPrint('⚠️ Upload succeeded but URL not parsed, using fallback');
        return responseBody.trim().isNotEmpty
            ? responseBody.trim()
            : 'uploaded';
      }

      debugPrint(
          '⚠️ Attempt $attempt failed: ${httpResponse.statusCode}');
    } on TimeoutException {
      debugPrint('⏳ Attempt $attempt timed out');
      if (attempt == 2) rethrow;
      await Future.delayed(const Duration(seconds: 3));
    }
  }

  return null;
}

Future<http.MultipartFile?> _buildMultipartFile(
  dynamic image,
  String fieldName,
  String fileName,
) async {
  // ✅ دايماً نحدد Content-Type صراحةً عشان السيرفر يقبل الملف
  final contentType = MediaType('image', 'jpeg');

  if (image is Uint8List) {
    return http.MultipartFile.fromBytes(
      fieldName,
      image,
      filename: fileName,
      contentType: contentType,
    );
  }
  if (image is XFile) {
    final bytes = await image.readAsBytes();
    return http.MultipartFile.fromBytes(
      fieldName,
      bytes,
      filename: fileName,
      contentType: contentType,
    );
  }
  if (image is File) {
    final bytes = await image.readAsBytes();
    return http.MultipartFile.fromBytes(
      fieldName,
      bytes,
      filename: fileName,
      contentType: contentType,
    );
  }
  return null;
}

String? _extractUploadedUrl(String responseBody) {
  final trimmed = responseBody.trim();
  if (trimmed.isEmpty) return null;

  try {
    final decoded = json.decode(trimmed);
    if (decoded is Map<String, dynamic>) {
      const candidateKeys = [
        'url',
        'imageUrl',
        'image_url',
        'fileUrl',
        'file_url',
        'path',
        'data',
      ];
      for (final key in candidateKeys) {
        final value = decoded[key];
        if (value is String && value.isNotEmpty) return value;
        if (value is Map<String, dynamic>) {
          final nested = _findUrlInMap(value);
          if (nested != null) return nested;
        }
      }
      final nested = _findUrlInMap(decoded);
      if (nested != null) return nested;
    } else if (decoded is String && decoded.isNotEmpty) {
      return decoded;
    }
  } catch (_) {}

  return trimmed;
}

String? _findUrlInMap(Map<String, dynamic> map) {
  for (final value in map.values) {
    if (value is String && _looksLikeUrl(value)) return value;
    if (value is Map<String, dynamic>) {
      final nested = _findUrlInMap(value);
      if (nested != null) return nested;
    }
  }
  return null;
}

bool _looksLikeUrl(String value) {
  final trimmed = value.trim();
  return trimmed.startsWith('http://') ||
      trimmed.startsWith('https://');
}