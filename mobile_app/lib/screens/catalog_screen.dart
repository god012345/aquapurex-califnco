import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_providers.dart';
import 'product_detail_screen.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  String _search = '';
  String _selectedCat = 'all';
  bool _inStockOnly = false;
  bool _wishlistOnly = false;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(appUserProvider).valueOrNull;
    final isDealer = user?.isApprovedDealer ?? false;
    final catsAsync = ref.watch(categoriesProvider);
    final prodsAsync = ref.watch(productsProvider);
    final wishlist = ref.watch(wishlistProvider);
    final recentIds = ref.watch(recentlyViewedProvider);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AquaTheme.primaryTeal, AquaTheme.accentCyan],
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isDealer ? 'Wholesale Dealer Portal' : 'Pure Water, Smarter Living',
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isDealer
                                  ? 'Bulk tier discounts active • Use code DEALER5'
                                  : '50+ Purifiers, Filters & Spares • Use code PURE10',
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.verified_user_rounded, color: Colors.white, size: 36),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search RO purifiers, pumps, filters, SKUs...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                catsAsync.when(
                  data: (cats) => SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: const Text('All'),
                            selected: _selectedCat == 'all',
                            onSelected: (_) => setState(() => _selectedCat = 'all'),
                          ),
                        ),
                        ...cats.map(
                          (c) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(c['name'] ?? ''),
                              selected: _selectedCat == c['id'],
                              onSelected: (_) => setState(() => _selectedCat = c['id'] as String),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  loading: () => const SizedBox(height: 38),
                  error: (_, __) => const SizedBox.shrink(),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('In Stock'),
                      selected: _inStockOnly,
                      onSelected: (v) => setState(() => _inStockOnly = v),
                    ),
                    FilterChip(
                      label: Text('Wishlist (${wishlist.length})'),
                      selected: _wishlistOnly,
                      onSelected: (v) => setState(() => _wishlistOnly = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        prodsAsync.when(
          data: (allProducts) {
            final recentProducts = allProducts.where((p) => recentIds.contains(p.id)).toList();
            final filtered = allProducts.where((p) {
              if (_selectedCat != 'all' && p.categoryId != _selectedCat) return false;
              if (_inStockOnly && p.stock <= 0) return false;
              if (_wishlistOnly && !wishlist.contains(p.id)) return false;
              if (_search.isNotEmpty) {
                final hay = '${p.name} ${p.sku} ${p.categoryName} ${p.description}'.toLowerCase();
                if (!hay.contains(_search)) return false;
              }
              return true;
            }).toList();

            if (filtered.isEmpty) {
              return const SliverFillRemaining(
                child: Center(child: Text('No products match your filters.')),
              );
            }

            return SliverList(
              delegate: SliverChildListDelegate([
                if (recentProducts.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 6),
                    child: Text('Recently Viewed', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                  SizedBox(
                    height: 92,
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: recentProducts.length,
                      itemBuilder: (_, i) {
                        final rp = recentProducts[i];
                        return GestureDetector(
                          onTap: () => _openProduct(context, rp),
                          child: Container(
                            width: 190,
                            margin: const EdgeInsets.only(right: 10),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: CachedNetworkImage(
                                    imageUrl: rp.primaryImage,
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(rp.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.67,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) => _ProductCard(
                      product: filtered[i],
                      isDealer: isDealer,
                      isWishlisted: wishlist.contains(filtered[i].id),
                      onToggleWishlist: () => ref.read(wishlistProvider.notifier).toggle(filtered[i].id),
                      onTap: () => _openProduct(context, filtered[i]),
                      onAddToCart: () {
                        final qty = isDealer ? filtered[i].minOrderQty : 1;
                        ref.read(cartProvider.notifier).add(filtered[i], qty: qty);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Added $qty × ${filtered[i].name} to cart')),
                        );
                      },
                    ),
                  ),
                ),
              ]),
            );
          },
          loading: () => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
          error: (e, _) => SliverFillRemaining(child: Center(child: Text('Error loading catalog: $e'))),
        ),
      ],
    );
  }

  void _openProduct(BuildContext context, Product p) {
    ref.read(recentlyViewedProvider.notifier).record(p.id);
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(product: p)));
  }
}

class _ProductCard extends StatelessWidget {
  final Product product;
  final bool isDealer;
  final bool isWishlisted;
  final VoidCallback onToggleWishlist;
  final VoidCallback onTap;
  final VoidCallback onAddToCart;

  const _ProductCard({
    required this.product,
    required this.isDealer,
    required this.isWishlisted,
    required this.onToggleWishlist,
    required this.onTap,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    final displayPrice = isDealer ? product.wholesalePrice : product.retailPrice;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'prod-${product.id}',
                    child: CachedNetworkImage(
                      imageUrl: product.primaryImage,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(color: Colors.grey.withValues(alpha: 0.15)),
                      errorWidget: (_, __, ___) => const Icon(Icons.water_drop_outlined, size: 40),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        iconSize: 16,
                        icon: Icon(
                          isWishlisted ? Icons.favorite : Icons.favorite_border,
                          color: isWishlisted ? Colors.redAccent : Colors.white,
                        ),
                        onPressed: onToggleWishlist,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.categoryName, style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.primary)),
                  const SizedBox(height: 2),
                  Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text('₹${displayPrice.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      if (isDealer) ...[
                        const SizedBox(width: 6),
                        Text(
                          '₹${product.retailPrice.toStringAsFixed(0)}',
                          style: const TextStyle(fontSize: 11, decoration: TextDecoration.lineThrough, color: Colors.grey),
                        ),
                      ],
                    ],
                  ),
                  if (isDealer)
                    Text('MOQ: ${product.minOrderQty}', style: const TextStyle(fontSize: 11, color: AquaTheme.primaryTeal)),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: product.stock > 0 ? onAddToCart : null,
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(34)),
                      child: Text(product.stock > 0 ? (isDealer ? 'Add Bulk' : 'Add to Cart') : 'Out of Stock', style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
