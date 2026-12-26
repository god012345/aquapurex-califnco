import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);

final firebaseAuthStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

final appUserProvider = StreamProvider<AppUser?>((ref) {
  final authUser = ref.watch(firebaseAuthStateProvider).valueOrNull;
  if (authUser == null) return Stream.value(null);
  return FirebaseFirestore.instance
      .collection('users')
      .doc(authUser.uid)
      .snapshots()
      .map((snap) => snap.exists ? AppUser.fromMap(snap.data()!, snap.id) : null);
});

final categoriesProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  return FirebaseFirestore.instance
      .collection('categories')
      .orderBy('sortOrder')
      .snapshots()
      .map((s) => s.docs.map((d) => d.data()).toList());
});

final productsProvider = StreamProvider<List<Product>>((ref) {
  return FirebaseFirestore.instance
      .collection('products')
      .where('isActive', isEqualTo: true)
      .snapshots()
      .map((s) => s.docs.map(Product.fromDoc).toList());
});

final wishlistProvider = StateNotifierProvider<WishlistNotifier, Set<String>>((ref) => WishlistNotifier());

class WishlistNotifier extends StateNotifier<Set<String>> {
  WishlistNotifier() : super({});
  void toggle(String productId) {
    state = state.contains(productId) ? ({...state}..remove(productId)) : {...state, productId};
  }
}

final recentlyViewedProvider = StateNotifierProvider<RecentlyViewedNotifier, List<String>>((ref) {
  return RecentlyViewedNotifier();
});

class RecentlyViewedNotifier extends StateNotifier<List<String>> {
  RecentlyViewedNotifier() : super([]);
  void record(String productId) {
    final next = [productId, ...state.where((id) => id != productId)];
    state = next.take(10).toList();
  }
}

class CartNotifier extends StateNotifier<List<CartItem>> {
  CartNotifier() : super([]);

  void add(Product product, {int qty = 1}) {
    final idx = state.indexWhere((c) => c.product.id == product.id);
    if (idx >= 0) {
      final updated = [...state];
      updated[idx] = CartItem(product: product, qty: updated[idx].qty + qty);
      state = updated;
    } else {
      state = [...state, CartItem(product: product, qty: qty)];
    }
  }

  void setQty(String productId, int qty) {
    if (qty <= 0) {
      state = state.where((c) => c.product.id != productId).toList();
      return;
    }
    state = state.map((c) => c.product.id == productId ? CartItem(product: c.product, qty: qty) : c).toList();
  }

  void clear() => state = [];
}

final cartProvider = StateNotifierProvider<CartNotifier, List<CartItem>>((ref) => CartNotifier());
