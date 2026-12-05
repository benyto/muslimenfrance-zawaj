import 'dart:convert';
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
}
