import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiHealthService {
  static Future checkConnection() async {
    try {
      final uri = Uri(
        scheme: 'http',
        host: 'localhost',
        port: 4000,
        path: '/api/v1/health',
      );

      final response = await http.get(uri).timeout(const Duration(seconds: 5));

      if (response.statusCode != 200) return false;

      final data = jsonDecode(response.body);

      return data['success'] == true && data['data']['status'] == 'ok';
    } catch (error) {
      return false;
    }
  }
}
