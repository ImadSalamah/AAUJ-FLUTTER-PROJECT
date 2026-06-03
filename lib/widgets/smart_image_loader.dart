// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:typed_data';

/// ✅ Smart Image Loader
/// يتعامل مع أي امتداد صورة (HEIC, WebP, AVIF, LIVE, إلخ)
/// بدون أي تعديل على السيرفر
class SmartImageLoader extends StatefulWidget {
  final String imageUrl;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? placeholder;
  final Widget? errorWidget;
  final Duration timeout;

  const SmartImageLoader({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.placeholder,
    this.errorWidget,
    this.timeout = const Duration(seconds: 15),
  });

  @override
  State<SmartImageLoader> createState() => _SmartImageLoaderState();
}

class _SmartImageLoaderState extends State<SmartImageLoader> {
  Uint8List? _imageBytes;
  bool _loading = true;
  bool _failed = false;

  // ✅ امتدادات إشكالية لا يعرضها Flutter مباشرة
  static const _problematicExtensions = [
    '.heic', '.heif', '.avif', '.live',
    '.HEIC', '.HEIF', '.AVIF', '.LIVE',
  ];

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void didUpdateWidget(SmartImageLoader old) {
    super.didUpdateWidget(old);
    if (old.imageUrl != widget.imageUrl) {
      setState(() { _loading = true; _failed = false; _imageBytes = null; });
      _loadImage();
    }
  }

  Future<void> _loadImage() async {
    if (widget.imageUrl.isEmpty) {
      if (mounted) setState(() { _loading = false; _failed = true; });
      return;
    }

    // إذا الامتداد طبيعي → استخدم Image.network مباشرة (أسرع)
    if (!_isProblematicUrl(widget.imageUrl)) {
      if (mounted) setState(() { _loading = false; });
      return;
    }

    // الامتداد إشكالي → جرب strategies
    final strategies = _buildStrategies(widget.imageUrl);

    for (final url in strategies) {
      try {
        final bytes = await _fetchBytes(url);
        if (bytes != null && _isValidImageBytes(bytes)) {
          if (mounted) {
            setState(() {
              _imageBytes = bytes;
              _loading = false;
            });
          }
          return;
        }
      } catch (_) {
        continue;
      }
    }

    if (mounted) setState(() { _loading = false; _failed = true; });
  }

  // ✅ قائمة الـ URLs للتجربة بالترتيب
  List<String> _buildStrategies(String originalUrl) {
    return [
      originalUrl,                                    // 1. الأصلي أولاً
      _replaceExtension(originalUrl, 'jpg'),           // 2. jpg
      _replaceExtension(originalUrl, 'jpeg'),          // 3. jpeg
      _replaceExtension(originalUrl, 'png'),           // 4. png
      _replaceExtension(originalUrl, 'webp'),          // 5. webp
    ];
  }

  Future<Uint8List?> _fetchBytes(String url) async {
    final response = await http.get(
      Uri.parse(url),
      headers: const {
        'Accept': 'image/jpeg,image/png,image/webp,image/gif,image/*,*/*;q=0.8',
        'User-Agent': 'Mozilla/5.0 Flutter',
      },
    ).timeout(widget.timeout);

    if (response.statusCode == 200) return response.bodyBytes;
    return null;
  }

  // ✅ تحقق من الـ magic bytes إن الملف فعلاً صورة
  bool _isValidImageBytes(Uint8List bytes) {
    if (bytes.length < 12) return false;

    // JPEG
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return true;
    // PNG
    if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) return true;
    // GIF
    if (bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46) return true;
    // WebP (RIFF....WEBP)
    if (bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46) {
      if (bytes.length > 11) {
        final webp = String.fromCharCodes(bytes.sublist(8, 12));
        if (webp == 'WEBP') return true;
      }
    }
    // HEIC/HEIF (ftyp في bytes 4-7)
    if (bytes.length > 11) {
      final ftyp = String.fromCharCodes(bytes.sublist(4, 8));
      if (ftyp == 'ftyp') return true;
    }
    // BMP
    if (bytes[0] == 0x42 && bytes[1] == 0x4D) return true;

    return false;
  }

  bool _isProblematicUrl(String url) {
    final lower = url.toLowerCase();
    return _problematicExtensions.any((ext) => lower.endsWith(ext.toLowerCase()));
  }

  String _replaceExtension(String url, String newExt) {
    try {
      final uri = Uri.parse(url);
      final newPath = uri.path.replaceAll(RegExp(r'\.[^./]+$'), '.$newExt');
      return uri.replace(path: newPath).toString();
    } catch (_) {
      return url;
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width ?? double.infinity;
    final h = widget.height ?? double.infinity;

    // جار التحميل
    if (_loading) {
      return SizedBox(
        width: w,
        height: h,
        child: widget.placeholder ??
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    // فشل كل شي
    if (_failed) {
      return SizedBox(
        width: w,
        height: h,
        child: widget.errorWidget ?? _defaultError(),
      );
    }

    // ✅ امتداد إشكالي تم جلبه كـ bytes
    if (_imageBytes != null) {
      return Image.memory(
        _imageBytes!,
        fit: widget.fit,
        width: w,
        height: h,
        errorBuilder: (_, __, ___) => widget.errorWidget ?? _defaultError(),
      );
    }

    // ✅ امتداد عادي — استخدم Image.network مباشرة
    return Image.network(
      widget.imageUrl,
      fit: widget.fit,
      width: w,
      height: h,
      headers: const {'Accept': 'image/*'},
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return SizedBox(
          width: w,
          height: h,
          child: Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
              value: progress.expectedTotalBytes != null
                  ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                  : null,
            ),
          ),
        );
      },
      errorBuilder: (_, __, ___) => widget.errorWidget ?? _defaultError(),
    );
  }

  Widget _defaultError() {
    return Container(
      color: Colors.grey[200],
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.broken_image, size: 36, color: Colors.grey[400]),
          const SizedBox(height: 4),
          Text(
            'Image unavailable',
            style: TextStyle(fontSize: 11, color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }
}