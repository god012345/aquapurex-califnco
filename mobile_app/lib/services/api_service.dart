import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../core/config.dart';

class ApiService {
  static Future<Map<String, String>> _headers() async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('${AppConfig.apiBaseUrl}$path');
    final resp = await http.post(uri, headers: await _headers(), body: jsonEncode(body)).timeout(
          const Duration(seconds: 45),
        );
    final decoded = resp.body.isNotEmpty ? jsonDecode(resp.body) as Map<String, dynamic> : <String, dynamic>{};
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return decoded;
    }
    throw Exception(decoded['detail'] ?? 'Request failed (${resp.statusCode})');
  }

  static Future<void> registerProfile({required String name, required String phone, String? fcmToken}) async {
    await post('/api/v1/auth/register-profile', {
      'name': name,
      'phone': phone,
      if (fcmToken != null) 'fcmToken': fcmToken,
    });
  }

  static Future<void> applyAsDealer({
    required String businessName,
    required String gstNumber,
    required String businessAddress,
    required String phone,
  }) async {
    await post('/api/v1/dealers/apply', {
      'businessName': businessName,
      'gstNumber': gstNumber,
      'businessAddress': businessAddress,
      'phone': phone,
    });
  }

  static Future<Map<String, dynamic>> createPaymentOrder({
    required List<Map<String, dynamic>> items,
    String? couponCode,
    required Map<String, dynamic> shippingAddress,
    required String idempotencyKey,
  }) {
    return post('/api/v1/orders/create-payment', {
      'items': items,
      if (couponCode != null && couponCode.trim().isNotEmpty) 'couponCode': couponCode.trim().toUpperCase(),
      'shippingAddress': shippingAddress,
      'idempotencyKey': idempotencyKey,
    });
  }

  static Future<Map<String, dynamic>> verifyPayment({
    required String orderId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) {
    return post('/api/v1/orders/verify-payment', {
      'orderId': orderId,
      'razorpayOrderId': razorpayOrderId,
      'razorpayPaymentId': razorpayPaymentId,
      'razorpaySignature': razorpaySignature,
    });
  }

  static Future<Map<String, dynamic>> createServiceRequest({
    required String productId,
    required String productName,
    required String serviceType,
    required String preferredDate,
    required String address,
    required String notes,
  }) {
    return post('/api/v1/service-requests', {
      'productId': productId,
      'productName': productName,
      'serviceType': serviceType,
      'preferredDate': preferredDate,
      'address': address,
      'notes': notes,
    });
  }
}
