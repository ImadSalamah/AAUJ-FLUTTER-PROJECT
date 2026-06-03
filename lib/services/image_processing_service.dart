// ignore_for_file: use_build_context_synchronously

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:heic_to_png_jpg/heic_to_png_jpg.dart';
import 'dart:io';

class ImageProcessingException implements Exception {
  final String message;
  ImageProcessingException(this.message);
  @override
  String toString() => message;
}

class ImageProcessingService {

  static Future<Uint8List> processImage({
    required dynamic image,
    String quality = 'high',
  }) async {
    try {
      if (image == null) throw ImageProcessingException('الصورة فارغة');

      Uint8List rawBytes = await _getRawBytes(image);
      if (rawBytes.isEmpty) throw ImageProcessingException('فشل تحميل الصورة');

      // ✅ التحقق من حجم الملف قبل المعالجة
      final sizeMB = rawBytes.length / (1024 * 1024);
      debugPrint('📦 حجم الصورة: ${sizeMB.toStringAsFixed(2)} MB');

      String fileName = '';
      if (image is XFile) fileName = image.name.toLowerCase();
      else if (image is File) fileName = image.path.toLowerCase();
      else if (image is String) fileName = image.toLowerCase();

      final isHeic = fileName.endsWith('.heic') || fileName.endsWith('.heif');

      if (isHeic) {
        debugPrint('🔄 تحويل صورة HEIC...');
        return await _convertHeicToJpg(rawBytes, quality);
      }

      // ✅ على الـ Web (بما فيها Safari iOS): اضغط باستخدام dart:ui
      if (kIsWeb) {
        return await _compressForWeb(rawBytes, quality);
      }

      return await _compressImage(rawBytes, quality);

    } catch (e) {
      debugPrint('❌ خطأ في معالجة الصورة: $e');
      rethrow;
    }
  }

  /// ✅ ضغط الصور على الـ Web باستخدام dart:ui
  /// مصلح لـ Safari iOS — بدون raw RGBA intermediate step
  static Future<Uint8List> _compressForWeb(
    Uint8List imageBytes,
    String quality,
  ) async {
    try {
      // على الويب flutter_image_compress مش مدعوم
      // نستخدم dart:ui لتقليص وضغط الصورة
      final codec = await ui.instantiateImageCodec(
        imageBytes,
        targetWidth: 1200,
        targetHeight: 1200,
      );
      final frame = await codec.getNextFrame();

      // ✅ FIX: مباشرة encode كـ PNG من الـ frame.image
      // بدل ما نمر على raw RGBA اللي بيفشل على Safari iOS
      final pngBytes = await frame.image.toByteData(
        format: ui.ImageByteFormat.png,
      );

      if (pngBytes == null) {
        debugPrint('⚠️ Web compress failed, using original');
        return imageBytes;
      }

      final compressed = pngBytes.buffer.asUint8List();
      debugPrint('✅ Web compress: ${imageBytes.length} → ${compressed.length} bytes');
      return compressed;

    } catch (e) {
      debugPrint('⚠️ Web compress error: $e، استخدام الأصلية');
      // ✅ Fallback: رجّع الأصلية بدل ما تطير exception
      return imageBytes;
    }
  }

  static Future<Uint8List> _convertHeicToJpg(
    Uint8List heicBytes,
    String quality,
  ) async {
    try {
      final qualityValue = _getQualityValue(quality);
      final converted = await HeicConverter.convertToJPG(
        heicData: heicBytes,
        quality: qualityValue,
      );
      if (converted.isEmpty) throw ImageProcessingException('فشل تحويل HEIC');
      debugPrint('✅ تحويل HEIC نجح: ${converted.length} bytes');
      return converted;
    } catch (e) {
      debugPrint('⚠️ فشل heic_to_png_jpg: $e، محاولة flutter_image_compress...');
      try {
        return await _compressHeicWithFlutterCompress(heicBytes, quality);
      } catch (e2) {
        debugPrint('❌ فشلت جميع محاولات التحويل: $e2');
        throw ImageProcessingException('فشل تحويل صورة HEIC - جرب صيغة أخرى');
      }
    }
  }

  static Future<Uint8List> _compressImage(
    Uint8List imageBytes,
    String quality,
  ) async {
    try {
      final qualityValue = _getQualityValue(quality);
      final compressed = await FlutterImageCompress.compressWithList(
        imageBytes,
        format: CompressFormat.jpeg,
        quality: qualityValue,
      );
      if (compressed.isEmpty) {
        debugPrint('⚠️ فشل الضغط، استخدام الأصلية');
        return imageBytes;
      }
      debugPrint('✅ ضغط الصورة نجح: ${compressed.length} bytes');
      return compressed;
    } catch (e) {
      debugPrint('⚠️ خطأ في الضغط: $e، استخدام الأصلية');
      return imageBytes;
    }
  }

  static Future<Uint8List> _compressHeicWithFlutterCompress(
    Uint8List heicBytes,
    String quality,
  ) async {
    final qualityValue = _getQualityValue(quality);
    try {
      final compressed = await FlutterImageCompress.compressWithList(
        heicBytes,
        format: CompressFormat.jpeg,
        quality: qualityValue,
        minWidth: 1200,
        minHeight: 1200,
      );
      if (compressed.isNotEmpty) return compressed;
    } catch (_) {}

    final compressed = await FlutterImageCompress.compressWithList(
      heicBytes,
      format: CompressFormat.jpeg,
      quality: qualityValue,
    );
    if (compressed.isNotEmpty) return compressed;
    throw ImageProcessingException('فشل تحويل HEIC بجميع الطرق');
  }

  static Future<Uint8List> _getRawBytes(dynamic image) async {
    if (image is Uint8List) return image;
    if (image is XFile) return await image.readAsBytes();
    if (image is File) return await image.readAsBytes();
    if (image is String) return await File(image).readAsBytes();
    throw ImageProcessingException('نوع صورة غير مدعوم: ${image.runtimeType}');
  }

  static int _getQualityValue(String quality) {
    switch (quality.toLowerCase()) {
      case 'high': return 85;
      case 'medium': return 75;
      case 'low': return 60;
      default: return 75;
    }
  }

  static bool isFileSizeValid(Uint8List bytes, {int maxMB = 50}) {
    return bytes.length <= (maxMB * 1024 * 1024);
  }

  static Future<Uint8List> processRawImageBytes(
    Uint8List imageBytes, {
    String quality = 'high',
    String? imageName,
  }) async {
    try {
      if (imageBytes.isEmpty) {
        throw ImageProcessingException('بيانات الصورة فارغة');
      }

      bool isHeic = false;
      if (imageName != null) {
        final lower = imageName.toLowerCase();
        isHeic = lower.endsWith('.heic') || lower.endsWith('.heif');
      }

      if (isHeic) {
        debugPrint('🔄 تحويل HEIC من السيرفر...');
        return await _convertHeicToJpg(imageBytes, quality);
      }

      return await _compressImage(imageBytes, quality);
    } catch (e) {
      debugPrint('❌ خطأ في معالجة بيانات الصورة: $e');
      rethrow;
    }
  }
}