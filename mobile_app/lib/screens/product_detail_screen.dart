import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_providers.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  final Product product;
  const ProductDetailScreen({super.key, required this.product});

  @override
  ConsumerState<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  int _qty = 1;
  bool _initializedQty = false;
  final _reviewCtrl = TextEditingController();
  int _rating = 5;

  @override
  void dispose() {
    _reviewCtrl.dispose();
    super.dispose();
  }

  void _openImageZoom(BuildContext context, String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Center(child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain)),
            ),
            Positioned(
              top: 40,
              right: 16,
              child: IconButton.filled(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitReview() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _reviewCtrl.text.trim().isEmpty) return;
    await FirebaseFirestore.instance
        .collection('products')
        .doc(widget.product.id)
        .collection('reviews')
        .add({
      'uid': user.uid,
      'userName': user.displayName ?? 'Customer',
      'rating': _rating,
      'comment': _reviewCtrl.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    _reviewCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Review posted!')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(appUserProvider).valueOrNull;
    final isDealer = user?.isApprovedDealer ?? false;
    final p = widget.product;

    if (!_initializedQty) {
      _qty = isDealer ? p.minOrderQty : 1;
      _initializedQty = true;
    }

    final unitPrice = p.effectivePrice(isDealer: isDealer, qty: _qty);

    return Scaffold(
      appBar: AppBar(title: Text(p.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GestureDetector(
            onTap: () => _openImageZoom(context, p.primaryImage),
            child: Stack(
              children: [
                Hero(
                  tag: 'prod-${p.id}',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: CachedNetworkImage(
                      imageUrl: p.primaryImage,
                      height: 260,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const Positioned(
                  bottom: 10,
                  right: 10,
                  child: Chip(
                    avatar: Icon(Icons.zoom_in, size: 18),
                    label: Text('Tap to Zoom'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(p.categoryName, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(p.name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.star_rounded, color: Colors.amber, size: 20),
              Text(' ${p.ratingAvg} (${p.ratingCount} reviews)  •  SKU: ${p.sku}'),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('₹${unitPrice.toStringAsFixed(0)}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              if (isDealer)
                Text('Retail ₹${p.retailPrice.toStringAsFixed(0)}',
                    style: const TextStyle(decoration: TextDecoration.lineThrough, color: Colors.grey)),
              const Spacer(),
              Text(p.stock > 0 ? 'In Stock (${p.stock})' : 'Out of Stock',
                  style: TextStyle(color: p.stock > 0 ? AquaTheme.success : AquaTheme.error, fontWeight: FontWeight.w600)),
            ],
          ),
          if (isDealer && p.tierDiscounts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Dealer Wholesale Tiers (MOQ: ${p.minOrderQty})', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    ...p.tierDiscounts.map((t) => Text('• Buy ${t['minQty']}+ units -> ${t['discountPercent']}% extra off')),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(p.description),
          const SizedBox(height: 16),
          const Text('Specifications', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: p.specifications.entries
                  .map((e) => ListTile(
                        dense: true,
                        title: Text(e.key),
                        trailing: Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Customer Reviews', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 8),
          Row(
            children: [
              DropdownButton<int>(
                value: _rating,
                items: [5, 4, 3, 2, 1].map((r) => DropdownMenuItem(value: r, child: Text('$r ★'))).toList(),
                onChanged: (v) => setState(() => _rating = v ?? 5),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _reviewCtrl,
                  decoration: const InputDecoration(hintText: 'Write a review...', border: OutlineInputBorder(), isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: _submitReview, icon: const Icon(Icons.send)),
            ],
          ),
          const SizedBox(height: 8),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('products')
                .doc(p.id)
                .collection('reviews')
                .orderBy('createdAt', descending: true)
                .limit(10)
                .snapshots(),
            builder: (_, snap) {
              if (!snap.hasData || snap.data!.docs.isEmpty) {
                return const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No reviews yet.'));
              }
              return Column(
                children: snap.data!.docs.map((d) {
                  final r = d.data();
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${r['userName'] ?? 'User'} • ${r['rating']} ★', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(r['comment'] ?? ''),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 80),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              IconButton.outlined(
                onPressed: () {
                  final minQ = isDealer ? p.minOrderQty : 1;
                  if (_qty > minQ) setState(() => _qty--);
                },
                icon: const Icon(Icons.remove),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('$_qty', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              IconButton.outlined(
                onPressed: () => setState(() => _qty++),
                icon: const Icon(Icons.add),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: p.stock > 0
                      ? () {
                          ref.read(cartProvider.notifier).add(p, qty: _qty);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Added $_qty × ${p.name} to cart')),
                          );
                        }
                      : null,
                  child: Text('Add • ₹${(unitPrice * _qty).toStringAsFixed(0)}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
