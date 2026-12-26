import 'package:flutter_test/flutter_test.dart';
import 'package:aquapurex_mobile/models/models.dart';

void main() {
  test('Product effectivePrice computes retail and dealer tier discounts', () {
    const product = Product(
      id: 'p1',
      sku: 'AQP-PUR-001',
      name: 'AquaPurex Apex RO',
      categoryId: 'purifiers',
      categoryName: 'Water Purifiers',
      description: 'Test purifier',
      specifications: {},
      images: [],
      retailPrice: 15000,
      wholesalePrice: 10000,
      minOrderQty: 3,
      tierDiscounts: [
        {'minQty': 5, 'discountPercent': 5},
        {'minQty': 10, 'discountPercent': 10},
      ],
      stock: 20,
      ratingAvg: 4.8,
      ratingCount: 10,
      isActive: true,
    );

    expect(product.effectivePrice(isDealer: false, qty: 1), 15000);
    expect(product.effectivePrice(isDealer: true, qty: 3), 10000);
    expect(product.effectivePrice(isDealer: true, qty: 5), 9500);
    expect(product.effectivePrice(isDealer: true, qty: 10), 9000);
  });
}
