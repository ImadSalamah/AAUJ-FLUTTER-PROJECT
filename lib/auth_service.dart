// auth_service.dart
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class AuthService {
  // جلب التوكن من SharedPreferences
  static Future<String?> getToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('auth_token');
    } catch (e) {
      return null;
    }
  }

  // جلب معلومات المستخدم كاملة
  static Future<Map<String, dynamic>?> getUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userDataString = prefs.getString('userData');
      if (userDataString != null) {
        return json.decode(userDataString);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // جلب الـ USER_ID
  static Future<String?> getUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('USER_ID');
    } catch (e) {
      return null;
    }
  }

  // جلب الـ ROLE
  static Future<String?> getUserRole() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('ROLE');
    } catch (e) {
      return null;
    }
  }

  // جلب الاسم الكامل
  static Future<String?> getFullName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('FULL_NAME');
    } catch (e) {
      return null;
    }
  }

  static Future<int> getIsDean() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt('IS_DEAN') ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // جلب البريد الإلكتروني
  static Future<String?> getEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('EMAIL');
    } catch (e) {
      return null;
    }
  }

  // التحقق إذا المستخدم مسجل دخول
  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  // حفظ آخر route
  static Future<void> saveLastRoute(String route) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_route', route);
    } catch (e) {
      // ignore
    }
  }

  // جلب آخر route
  static Future<String?> getLastRoute() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('last_route');
    } catch (e) {
      return null;
    }
  }

  // تسجيل خروج وحذف البيانات
  static Future<void> logout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.remove('userData');
      await prefs.remove('USER_ID');
      await prefs.remove('ROLE');
      await prefs.remove('FULL_NAME');
      await prefs.remove('EMAIL');
      await prefs.remove('IS_DEAN');
      await prefs.remove('token'); // remove legacy token entry if present
      await prefs.remove('last_route'); // clear last route on logout
    // ignore: empty_catches
    } catch (e) {
    }
  }

  // إنشاء headers مع التوكن
  static Future<Map<String, String>> getAuthHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // 🔥 التحقق من صلاحية التوكن فوراً
  static Future<bool> validateTokenValidity() async {
    try {
      final token = await getToken();
      if (token == null || token.isEmpty) {
        return false; // No token
      }
      
      // Try to make a simple API call to validate token
      // If 403, it will be caught by the http client notifier
      // But we return false here for immediate validation
      
      // Check expiry if token is JWT (has 3 parts separated by dots)
      final parts = token.split('.');
      if (parts.length == 3) {
        try {
          // Decode the payload (second part)
          final payload = parts[1];
          // Add padding if needed
          final padding = switch (payload.length % 4) {
            2 => '==',
            3 => '=',
            _ => '',
          };
          final normalized = payload.replaceAll('-', '+').replaceAll('_', '/') + padding;
          final decoded = utf8.decode(base64Url.decode(normalized));
          final json = jsonDecode(decoded);
          
          // Check exp claim
          if (json['exp'] != null) {
            final exp = json['exp'];
            final expiryTime = DateTime.fromMillisecondsSinceEpoch(exp * 1000);
            if (DateTime.now().isAfter(expiryTime)) {
              return false; // Token expired
            }
          }
        } catch (e) {
          // If we can't decode, assume valid for now
          return true;
        }
      }
      
      return true;
    } catch (e) {
      return false;
    }
  }
}
