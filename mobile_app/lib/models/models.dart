import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String role; // customer | dealer | admin
  final String dealerStatus; // none | pending | approved | rejected
  final String referralCode;
  final List<Map<String, dynamic>> addresses;

  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.dealerStatus,
    required this.referralCode,
    required this.addresses,
  });

  bool get isApprovedDealer => role == 'dealer' && dealerStatus == 'approved';

  factory AppUser.fromMap(Map<String, dynamic> data, String uid) {
    return AppUser(
      uid: uid,
      name: (data['name'] ?? '') as String,
      email: (data['email'] ?? '') as String,
      phone: (data['phone'] ?? '') as String,
      role: (data['role'] ?? 'customer') as String,
      dealerStatus: (data['dealerStatus'] ?? 'none') as String,
      referralCode: (data['referralCode'] ?? '') as String,
      addresses: List<Map<String, dynamic>>.from(data['addresses'] ?? const []),
    );
  }
}

class Product {
  final String id;
  final String sku;
  final String name;
  final String categoryId;
  final String categoryName;
  final String description;
  final Map<String, dynamic> specifications;
  final List<String> images;
  final double retailPrice;
  final double wholesalePrice;
  final int minOrderQty;
  final List<Map<String, dynamic>> tierDiscounts;
  final int stock;
  final double ratingAvg;
  final int ratingCount;
  final bool isActive;

  const Product({
    required this.id,
    required this.sku,
    required this.name,
    required this.categoryId,
    required this.categoryName,
    required this.description,
    required this.specifications,
    required this.images,
    required this.retailPrice,
    required this.wholesalePrice,
    required this.minOrderQty,
    required this.tierDiscounts,
    required this.stock,
    required this.ratingAvg,
    required this.ratingCount,
    required this.isActive,
  });

  String get primaryImage =>
      images.isNotEmpty ? images.first : 'https://images.unsplash.com/photo-1585687433141-6941f92a76f5?auto=format&fit=crop&w=600&q=80';

  double effectivePrice({required bool isDealer, int qty = 1}) {
    if (!isDealer) return retailPrice;
    double bestPct = 0;
    for (final tier in tierDiscounts) {
      final minQ = (tier['minQty'] as num?)?.toInt() ?? 0;
      final pct = (tier['discountPercent'] as num?)?.toDouble() ?? 0;
      if (qty >= minQ && pct > bestPct) bestPct = pct;
    }
    return double.parse((wholesalePrice * (1 - bestPct / 100)).toStringAsFixed(2));
  }

  factory Product.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Product(
      id: doc.id,
      sku: (d['sku'] ?? '') as String,
      name: (d['name'] ?? '') as String,
      categoryId: (d['categoryId'] ?? '') as String,
      categoryName: (d['categoryName'] ?? '') as String,
      description: (d['description'] ?? '') as String,
      specifications: Map<String, dynamic>.from(d['specifications'] ?? const {}),
      images: List<String>.from(d['images'] ?? const []),
      retailPrice: ((d['retailPrice'] ?? 0) as num).toDouble(),
      wholesalePrice: ((d['wholesalePrice'] ?? 0) as num).toDouble(),
      minOrderQty: ((d['minOrderQty'] ?? 1) as num).toInt(),
      tierDiscounts: List<Map<String, dynamic>>.from(d['tierDiscounts'] ?? const []),
      stock: ((d['stock'] ?? 0) as num).toInt(),
      ratingAvg: ((d['ratingAvg'] ?? 4.5) as num).toDouble(),
      ratingCount: ((d['ratingCount'] ?? 0) as num).toInt(),
      isActive: (d['isActive'] ?? true) as bool,
    );
  }
}

class CartItem {
  final Product product;
  final int qty;
  const CartItem({required this.product, required this.qty});
}
