import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import '../storage/session_storage.dart';

class ApiClient {
  ApiClient(this.storage, {http.Client? client})
      : _client = client ?? http.Client();
  final SessionStorage storage;
  final http.Client _client;

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _request('GET', path, query: query);
  Future<dynamic> post(String path,
          {Object? body, bool authenticated = true}) =>
      _request('POST', path, body: body, authenticated: authenticated);
  Future<dynamic> put(String path,
          {Object? body, bool authenticated = true}) =>
      _request('PUT', path, body: body, authenticated: authenticated);
  Future<dynamic> patch(String path,
          {Object? body, bool authenticated = true}) =>
      _request('PATCH', path, body: body, authenticated: authenticated);
  Future<dynamic> delete(String path,
          {Object? body, bool authenticated = true}) =>
      _request('DELETE', path, body: body, authenticated: authenticated);

  Future<dynamic> multipart(String path,
      {required List<int> bytes,
      required String filename,
      String fieldName = 'image',
      Map<String, String> fields = const {},
      bool retry = true}) async {
    final request = http.MultipartRequest(
        'POST', Uri.parse('${ApiConstants.baseUrl}$path'));
    final token = await storage.accessToken;
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.fields.addAll(fields);
    request.files.add(http.MultipartFile.fromBytes(fieldName, bytes,
        filename: filename));
    try {
      final streamed = await request.send().timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      final decoded = _decode(response.body);
      if (response.statusCode == 401 && retry && await _refresh()) {
        return multipart(path,
            bytes: bytes,
            filename: filename,
            fieldName: fieldName,
            fields: fields,
            retry: false);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(_message(decoded, response.statusCode), statusCode: response.statusCode);
      }
      return decoded;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
          'Unable to connect to the AI service. Please try again.');
    }
  }

  Future<dynamic> multipartFiles(String path,
      {required Map<String, String> fields,
      required List<http.MultipartFile> files,
      bool authenticated = true}) async {
    final request = http.MultipartRequest('POST', Uri.parse('${ApiConstants.baseUrl}$path'));
    if (authenticated) {
      final token = await storage.accessToken;
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
    }
    request.fields.addAll(fields);
    request.files.addAll(files);
    try {
      final response = await http.Response.fromStream(await request.send().timeout(const Duration(seconds: 90)));
      final decoded = _decode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(_message(decoded, response.statusCode), statusCode: response.statusCode);
      }
      return decoded;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('Unable to submit your profile. Please try again.');
    }
  }

  Future<dynamic> _request(String method, String path,
      {Object? body,
      Map<String, String>? query,
      bool authenticated = true,
      bool retry = true}) async {
    var uri = Uri.parse('${ApiConstants.baseUrl}$path');
    if (query != null) uri = uri.replace(queryParameters: query);
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authenticated) {
      final token = await storage.accessToken;
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    late http.Response response;
    try {
      response = await (method == 'GET'
              ? _client.get(uri, headers: headers)
              : method == 'PUT'
                  ? _client.put(uri,
                      headers: headers, body: jsonEncode(body ?? {}))
                  : method == 'PATCH'
                      ? _client.patch(uri,
                          headers: headers, body: jsonEncode(body ?? {}))
                  : method == 'DELETE'
                          ? _client.delete(uri,
                              headers: headers,
                              body: body == null ? null : jsonEncode(body))
                          : _client.post(uri,
                              headers: headers, body: jsonEncode(body ?? {})))
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw const ApiException(
          'Unable to connect to the server. Please check your internet connection.');
    }
    if (response.statusCode == 401 &&
        authenticated &&
        retry &&
        await _refresh()) {
      return _request(method, path, body: body, query: query, retry: false);
    }
    final decoded = _decode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      // ignore: avoid_print
      if (response.statusCode == 400) print('API 400 raw body [$method $path]: ${response.body}');
      throw ApiException(_message(decoded, response.statusCode), statusCode: response.statusCode);
    }
    return decoded;
  }

  Future<bool> _refresh() async {
    final token = await storage.refreshToken;
    if (token == null) return false;
    try {
      final data = await post(ApiConstants.refresh,
          body: {'refresh': token},
          authenticated: false) as Map<String, dynamic>;
      final access = data['access']?.toString();
      if (access == null) return false;
      await storage.saveTokens(access, data['refresh']?.toString() ?? token);
      return true;
    } catch (_) {
      return false;
    }
  }

  dynamic _decode(String value) {
    if (value.trim().isEmpty) return <String, dynamic>{};
    try {
      return jsonDecode(value);
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  String _message(dynamic body, [int? statusCode]) {
    if (body is Map) {
      final fieldErrors = body.entries
          .where((entry) => !const {
                'detail',
                'error',
                'message',
                'non_field_errors'
              }.contains('${entry.key}'))
          .where((entry) => entry.value != null && '${entry.value}'.isNotEmpty)
          .map((entry) => '${entry.key}: ${entry.value is List ? entry.value.join(', ') : entry.value}')
          .toList();
      if (fieldErrors.isNotEmpty) return fieldErrors.join('\n');
      final value = body['detail'] ?? body['error'] ?? body['message'] ?? body['non_field_errors'];
      if (value != null && '$value'.trim().isNotEmpty) return '$value';
    }
    if (body is List && body.isNotEmpty) return body.join(', ');
    return statusCode == null
        ? 'Something went wrong. Please try again later.'
        : 'The server could not complete this request (HTTP $statusCode).';
  }
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}
