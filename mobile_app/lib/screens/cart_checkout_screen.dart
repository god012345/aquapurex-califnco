import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:uuid/uuid.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../providers/app_providers.dart';
import '../services/api_service.dart';

class CartCheckoutScreen extends ConsumerStatefulWidget {
  const CartCheckoutScreen({super.key});

  @override
  ConsumerState<CartCheckoutScreen> createState() => _CartCheckoutScreenState();
}

class _CartCheckoutScreenState extends ConsumerState<CartCheckoutScreen> {
  final _couponCtrl = TextEditingController();
  final _addrCtrl = TextEditingController(text: 'Saidapet, Chennai, Tamil Nadu');
  final _cityCtrl = TextEditingController(text: 'Chennai');
  final _pinCtrl = TextEditingController(text: '600015');

  LatLng _pickedLatLng = const LatLng(13.0213, 80.2231); // Saidapet, Chennai
  bool _busy = false;
  String? _pendingOrderId;
  late final Razorpay _razorpay;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError);
  }

  @override
  void dispose() {
    _razorpay.clear();
    _couponCtrl.dispose();
    _addrCtrl.dispose();
    _cityCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _useCurrentGps() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        throw Exception('Location permission denied. Enter address manually.');
      }
      final pos = await Geolocator.getCurrentPosition();
      await _reverseGeocode(LatLng(pos.latitude, pos.longitude));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _reverseGeocode(LatLng point) async {
    setState(() => _pickedLatLng = point);
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=${point.latitude}&lon=${point.longitude}',
      );
      final resp = await http.get(uri, headers: {'User-Agent': AppConfig.osmUserAgent});
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final addr = (data['address'] ?? {}) as Map<String, dynamic>;
        setState(() {
          _addrCtrl.text = (data['display_name'] ?? _addrCtrl.text) as String;
          _cityCtrl.text = (addr['city'] ?? addr['town'] ?? addr['state_district'] ?? _cityCtrl.text) as String;
          _pinCtrl.text = (addr['postcode'] ?? _pinCtrl.text) as String;
        });
      }
    } catch (_) {}
  }

  Future<void> _startCheckout() async {
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) return;

    setState(() => _busy = true);
    try {
      final orderResp = await ApiService.createPaymentOrder(
        items: cart.map((c) => {'productId': c.product.id, 'qty': c.qty}).toList(),
        couponCode: _couponCtrl.text,
        shippingAddress: {
          'label': 'Delivery',
          'fullAddress': _addrCtrl.text.trim(),
          'city': _cityCtrl.text.trim(),
          'pincode': _pinCtrl.text.trim(),
          'lat': _pickedLatLng.latitude,
          'lng': _pickedLatLng.longitude,
        },
        idempotencyKey: const Uuid().v4(),
      );

      _pendingOrderId = orderResp['orderId'] as String;
      final user = ref.read(appUserProvider).valueOrNull;

      _razorpay.open({
        'key': orderResp['keyId'],
        'amount': orderResp['amountPaise'],
        'name': 'AquaPurex',
        'order_id': orderResp['razorpayOrderId'],
        'description': 'AquaPurex Order #${_pendingOrderId!.substring(0, 8).toUpperCase()}',
        'prefill': {
          'contact': user?.phone ?? '9999999999',
          'email': user?.email ?? 'customer@aquapurex.in',
        },
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
      setState(() => _busy = false);
    }
  }

  Future<void> _onPaymentSuccess(PaymentSuccessResponse response) async {
    try {
      await ApiService.verifyPayment(
        orderId: _pendingOrderId!,
        razorpayOrderId: response.orderId ?? '',
        razorpayPaymentId: response.paymentId ?? '',
        razorpaySignature: response.signature ?? '',
      );
      ref.read(cartProvider.notifier).clear();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => OrderSuccessScreen(orderId: _pendingOrderId!)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Verification failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onPaymentError(PaymentFailureResponse response) {
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Payment cancelled/failed: ${response.message ?? response.code}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final isDealer = ref.watch(appUserProvider).valueOrNull?.isApprovedDealer ?? false;
    final subtotal = cart.fold<double>(
      0,
      (sum, item) => sum + item.product.effectivePrice(isDealer: isDealer, qty: item.qty) * item.qty,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Cart & Checkout')),
      body: cart.isEmpty
          ? const Center(child: Text('Your cart is empty.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ...cart.map((item) {
                  final price = item.product.effectivePrice(isDealer: isDealer, qty: item.qty);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      title: Text(item.product.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('₹${price.toStringAsFixed(0)} × ${item.qty}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () => ref.read(cartProvider.notifier).setQty(item.product.id, item.qty - 1),
                          ),
                          Text('${item.qty}'),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: () => ref.read(cartProvider.notifier).setQty(item.product.id, item.qty + 1),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 8),
                TextField(
                  controller: _couponCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Coupon Code (e.g. PURE10, SAVE500, DEALER5)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Pick Delivery Location (OSM)', style: TextStyle(fontWeight: FontWeight.w700)),
                    TextButton.icon(
                      onPressed: _useCurrentGps,
                      icon: const Icon(Icons.my_location, size: 18),
                      label: const Text('Use GPS'),
                    ),
                  ],
                ),
                SizedBox(
                  height: 190,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: FlutterMap(
                      options: MapOptions(
                        initialCenter: _pickedLatLng,
                        initialZoom: 14,
                        onTap: (_, latLng) => _reverseGeocode(latLng),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: AppConfig.osmTileUrl,
                          userAgentPackageName: AppConfig.osmUserAgent,
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: _pickedLatLng,
                              width: 40,
                              height: 40,
                              child: const Icon(Icons.location_pin, color: AquaTheme.error, size: 40),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _addrCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Full Delivery Address', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _cityCtrl,
                        decoration: const InputDecoration(labelText: 'City', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _pinCtrl,
                        decoration: const InputDecoration(labelText: 'Pincode', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _busy ? null : _startCheckout,
                  child: _busy
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text('Pay ₹${subtotal.toStringAsFixed(0)} with Razorpay Test'),
                ),
              ],
            ),
    );
  }
}

class OrderSuccessScreen extends StatelessWidget {
  final String orderId;
  const OrderSuccessScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle_rounded, color: AquaTheme.success, size: 80),
              const SizedBox(height: 16),
              Text('Order Confirmed!', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('Order ID: $orderId', textAlign: TextAlign.center),
              const SizedBox(height: 6),
              const Text('Push, Email & SMS confirmation dispatched.', textAlign: TextAlign.center),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Back to AquaPurex'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
