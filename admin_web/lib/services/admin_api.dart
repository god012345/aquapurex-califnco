import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class AdminApi {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://aquapurex-api.onrender.com',
  );

  static Future<Map<String, String>> _headers() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Future<void> _send(String method, String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('$apiBaseUrl$path');
    final headers = await _headers();
    final resp = method == 'PATCH'
        ? await http.patch(uri, headers: headers, body: jsonEncode(body))
        : await http.post(uri, headers: headers, body: jsonEncode(body));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      final err = resp.body.isNotEmpty ? (jsonDecode(resp.body)['detail'] ?? resp.body) : 'HTTP ${resp.statusCode}';
      throw Exception(err);
    }
  }

  static Future<void> decideDealer(String uid, String decision, {String reason = ''}) =>
      _send('POST', '/api/v1/admin/dealers/$uid/decision', {'decision': decision, 'rejectionReason': reason});

  static Future<void> updateOrderStatus(String orderId, String status) =>
      _send('PATCH', '/api/v1/admin/orders/$orderId/status', {'orderStatus': status});

  static Future<void> updateServiceStatus(String requestId, String status, {String notes = ''}) =>
      _send('PATCH', '/api/v1/admin/service-requests/$requestId', {'status': status, 'adminNotes': notes});

  static Future<void> createProduct(Map<String, dynamic> payload) =>
      _send('POST', '/api/v1/admin/products', payload);

  static Future<void> updateProduct(String productId, Map<String, dynamic> payload) =>
      _send('PATCH', '/api/v1/admin/products/$productId', payload);
}
