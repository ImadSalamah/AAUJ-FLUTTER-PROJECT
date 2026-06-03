import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'token_forbidden_notifier.dart';

// Re-export http types so existing `http.*` usages keep working.
export 'package:http/http.dart';

/// HTTP client that automatically attaches the saved auth token to every request.
class AuthHttpClient extends http.BaseClient {
  AuthHttpClient(this._inner);

  final http.Client _inner;

  Future<String?> _getToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('auth_token');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final token = await _getToken();

    if (token != null &&
        token.isNotEmpty &&
        !request.headers.containsKey('Authorization')) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    // Default content type if caller did not provide one.
    request.headers.putIfAbsent('Content-Type', () => 'application/json');
    
    // ✅ **NEW: Force no-cache for all requests**
    // This prevents any caching at all levels (client, proxy, server)
    request.headers['Cache-Control'] = 'no-cache, no-store, must-revalidate';
    request.headers['Pragma'] = 'no-cache';
    request.headers['Expires'] = '0';

    return _inner.send(request);
  }

  @override
  Future<http.Response> get(Uri url, {Map<String, String>? headers}) async {
    final response = await super.get(url, headers: headers);
    _handleForbiddenResponse(response);
    return response;
  }

  @override
  Future<http.Response> post(Uri url,
      {Map<String, String>? headers, Object? body, Encoding? encoding}) async {
    final response = await super.post(
      url,
      headers: headers,
      body: body,
      encoding: encoding,
    );
    _handleForbiddenResponse(response);
    return response;
  }

  @override
  Future<http.Response> put(Uri url,
      {Map<String, String>? headers, Object? body, Encoding? encoding}) async {
    final response = await super.put(
      url,
      headers: headers,
      body: body,
      encoding: encoding,
    );
    _handleForbiddenResponse(response);
    return response;
  }

  @override
  Future<http.Response> patch(Uri url,
      {Map<String, String>? headers, Object? body, Encoding? encoding}) async {
    final response = await super.patch(
      url,
      headers: headers,
      body: body,
      encoding: encoding,
    );
    _handleForbiddenResponse(response);
    return response;
  }

  @override
  Future<http.Response> delete(Uri url,
      {Map<String, String>? headers, Object? body, Encoding? encoding}) async {
    final response = await super.delete(
      url,
      headers: headers,
      body: body,
      encoding: encoding,
    );
    _handleForbiddenResponse(response);
    return response;
  }

  void _handleForbiddenResponse(http.Response response) {
    if (response.statusCode != 403) return;
    final message = response.body.toLowerCase();
    if (message.contains('token') ||
        message.contains('jwt') ||
        message.contains('authorization') ||
        message.contains('session') ||
        response.headers['www-authenticate']
                ?.toLowerCase()
                .contains('token') ==
            true ||
        response.headers['www-authenticate']
                ?.toLowerCase()
                .contains('invalid') ==
            true) {
      notifyTokenForbidden();
    }
  }
}

// Shared instance used across the app.
final AuthHttpClient authHttpClient = AuthHttpClient(http.Client());

// Convenience helpers mirroring the common http methods.
Future<http.Response> get(Uri url, {Map<String, String>? headers}) =>
    authHttpClient.get(url, headers: headers);

Future<http.Response> post(Uri url,
        {Map<String, String>? headers, Object? body, Encoding? encoding}) =>
    authHttpClient.post(url, headers: headers, body: body, encoding: encoding);

Future<http.Response> put(Uri url,
        {Map<String, String>? headers, Object? body, Encoding? encoding}) =>
    authHttpClient.put(url, headers: headers, body: body, encoding: encoding);

Future<http.Response> patch(Uri url,
        {Map<String, String>? headers, Object? body, Encoding? encoding}) =>
    authHttpClient.patch(url, headers: headers, body: body, encoding: encoding);

Future<http.Response> delete(Uri url,
        {Map<String, String>? headers, Object? body, Encoding? encoding}) =>
    authHttpClient.delete(url,
        headers: headers, body: body, encoding: encoding);