import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'app_failure.dart';

class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.token,
    required this.httpClient,
  });
  final String baseUrl;
  final Future<String?> Function() token;
  final http.Client httpClient;

  Future<Map<String, dynamic>> get(String path) async {
    final bearer = await token();
    if (bearer == null) throw const AppFailure(FailureKind.unauthorized);
    final uri = Uri.parse('${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$path');
    final response = await httpClient
        .get(
          uri,
          headers: {
            'Authorization': 'Bearer $bearer',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode == 401) {
      throw const AppFailure(FailureKind.unauthorized);
    }
    if (response.statusCode == 429) {
      throw const AppFailure(FailureKind.rateLimit);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const AppFailure(FailureKind.unknown);
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> data,
  ) async {
    final request = http.Request(
      'POST',
      Uri.parse('${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$path'),
    );
    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode(data);
    return _send(request);
  }

  Future<Map<String, dynamic>> upload(
    String path,
    Uint8List bytes,
    String filename,
  ) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$path'),
    );
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: filename),
    );
    return _send(request);
  }

  Future<Map<String, dynamic>> delete(String path) => _send(
    http.Request(
      'DELETE',
      Uri.parse('${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$path'),
    ),
  );
  Future<Map<String, dynamic>> _send(http.BaseRequest request) async {
    final bearer = await token();
    if (bearer == null) throw const AppFailure(FailureKind.unauthorized);
    request.headers['Authorization'] = 'Bearer $bearer';
    request.headers['Accept'] = 'application/json';
    // MultipartRequest owns its Content-Type and boundary. No automatic retries:
    // a timeout may follow a completed upload or deletion.
    final response = await httpClient
        .send(request)
        .timeout(const Duration(seconds: 60));
    final body = await response.stream.bytesToString().timeout(
      const Duration(seconds: 60),
    );
    if (response.statusCode == 401) {
      throw const AppFailure(FailureKind.unauthorized);
    }
    if (response.statusCode == 429) {
      throw const AppFailure(FailureKind.rateLimit);
    }
    if (request.url.path.endsWith('/messages')) {
      if (response.statusCode == 402) {
        throw const AppFailure(FailureKind.subscriptionRequired);
      }
      if (response.statusCode == 403) {
        throw const AppFailure(FailureKind.messagingForbidden);
      }
      if (response.statusCode == 404) {
        throw const AppFailure(FailureKind.notFound);
      }
      if (response.statusCode == 400) {
        throw const AppFailure(FailureKind.invalidMessage);
      }
    }
    if (request.url.path.endsWith('/reports')) {
      if (response.statusCode == 409) {
        throw const AppFailure(FailureKind.reportAlreadySent);
      }
      if (response.statusCode == 400) {
        throw const AppFailure(FailureKind.invalidReport);
      }
      if (response.statusCode == 404) {
        throw const AppFailure(FailureKind.notFound);
      }
      if (response.statusCode == 403) {
        throw const AppFailure(FailureKind.unauthorized);
      }
    }
    if (response.statusCode == 413) {
      throw const AppFailure(FailureKind.photoTooLarge);
    }
    if (response.statusCode == 400 && request.method == 'POST') {
      throw const AppFailure(FailureKind.invalidPhoto);
    }
    Map<String, dynamic> data = {};
    try {
      if (body.isNotEmpty) {
        data = Map<String, dynamic>.from(jsonDecode(body) as Map);
      }
    } catch (_) {}
    if (data['code'] == 'PHOTO_LIMIT') {
      throw const AppFailure(FailureKind.photoLimit);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const AppFailure(FailureKind.unknown);
    }
    return data;
  }
}
