import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../providers/app_providers.dart';
import '../services/api_service.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final products = ref.watch(productsProvider).valueOrNull ?? [];

    if (uid == null) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('orders')
          .where('userId', isEqualTo: uid)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('No orders placed yet.'));
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final d = docs[i].data();
            final items = List<Map<String, dynamic>>.from(d['items'] ?? const []);
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Order #${docs[i].id.substring(0, 8).toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Chip(label: Text('${d['orderStatus']}'.toUpperCase(), style: const TextStyle(fontSize: 11))),
                      ],
                    ),
                    Text('Payment: ${d['paymentStatus']} • Total: ₹${d['totalAmount']}'),
                    const SizedBox(height: 6),
                    ...items.map((it) => Text('• ${it['qty']} × ${it['name']}')),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.replay),
                        label: const Text('Reorder'),
                        onPressed: () {
                          for (final it in items) {
                            final match = products.where((p) => p.id == it['productId']).firstOrNull;
                            if (match != null) {
                              ref.read(cartProvider.notifier).add(match, qty: (it['qty'] as num).toInt());
                            }
                          }
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Items added to cart!')));
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class ServiceScreen extends StatefulWidget {
  const ServiceScreen({super.key});

  @override
  State<ServiceScreen> createState() => _ServiceScreenState();
}

class _ServiceScreenState extends State<ServiceScreen> {
  final _prodCtrl = TextEditingController(text: 'AquaPurex Apex RO+UV+UF 12L');
  final _dateCtrl = TextEditingController(text: '2026-12-20');
  final _addrCtrl = TextEditingController(text: 'Saidapet, Chennai');
  final _notesCtrl = TextEditingController();
  String _type = 'filter_change';
  bool _submitting = false;

  Future<void> _book() async {
    setState(() => _submitting = true);
    try {
      await ApiService.createServiceRequest(
        productId: '',
        productName: _prodCtrl.text.trim(),
        serviceType: _type,
        preferredDate: _dateCtrl.text.trim(),
        address: _addrCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
      );
      _notesCtrl.clear();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Service booked!')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Book Technician Service', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _type,
          decoration: const InputDecoration(labelText: 'Service Type', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'installation', child: Text('New Installation')),
            DropdownMenuItem(value: 'filter_change', child: Text('Filter / Membrane Change')),
            DropdownMenuItem(value: 'repair', child: Text('Repair / Leakage')),
            DropdownMenuItem(value: 'amc', child: Text('Annual Maintenance (AMC)')),
          ],
          onChanged: (v) => setState(() => _type = v ?? 'filter_change'),
        ),
        const SizedBox(height: 10),
        TextField(controller: _prodCtrl, decoration: const InputDecoration(labelText: 'Purifier Model', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _dateCtrl, decoration: const InputDecoration(labelText: 'Preferred Date (YYYY-MM-DD)', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _addrCtrl, decoration: const InputDecoration(labelText: 'Service Address', border: OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(controller: _notesCtrl, decoration: const InputDecoration(labelText: 'Notes', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _submitting ? null : _book,
          child: Text(_submitting ? 'Booking...' : 'Book Service'),
        ),
        const SizedBox(height: 20),
        const Text('Service History', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (uid != null)
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('service_requests')
                .where('userId', isEqualTo: uid)
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (_, snap) {
              if (!snap.hasData) return const SizedBox.shrink();
              return Column(
                children: snap.data!.docs.map((d) {
                  final r = d.data();
                  return Card(
                    child: ListTile(
                      title: Text('${r['productName']} (${r['serviceType']})'),
                      subtitle: Text('Date: ${r['preferredDate']} • ${r['address']}'),
                      trailing: Chip(label: Text('${r['status']}'.toUpperCase(), style: const TextStyle(fontSize: 11))),
                    ),
                  );
                }).toList(),
              );
            },
          ),
      ],
    );
  }
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: uid == null
          ? const SizedBox.shrink()
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('notifications')
                  .where('userId', isEqualTo: uid)
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (_, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                if (snap.data!.docs.isEmpty) return const Center(child: Text('No notifications yet.'));
                return ListView(
                  children: snap.data!.docs.map((d) {
                    final n = d.data();
                    return ListTile(
                      leading: Icon(Icons.notifications_active, color: n['isRead'] == true ? Colors.grey : AquaTheme.accentCyan),
                      title: Text(n['title'] ?? ''),
                      subtitle: Text(n['body'] ?? ''),
                      onTap: () => d.reference.update({'isRead': true}),
                    );
                  }).toList(),
                );
              },
            ),
    );
  }
}

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(appUserProvider).valueOrNull;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(user?.name ?? 'AquaPurex User', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${user?.email ?? ''}\nRole: ${user?.role.toUpperCase() ?? 'CUSTOMER'}'),
            isThreeLine: true,
          ),
        ),
        const SizedBox(height: 12),
        if (user != null && user.referralCode.isNotEmpty)
          Card(
            child: ListTile(
              leading: const Icon(Icons.card_giftcard, color: AquaTheme.accentCyan),
              title: const Text('Referral Code'),
              subtitle: Text('Share ${user.referralCode} for 10% off (PURE10)'),
            ),
          ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: () => FirebaseAuth.instance.signOut(),
          icon: const Icon(Icons.logout),
          label: const Text('Sign Out'),
        ),
      ],
    );
  }
}
