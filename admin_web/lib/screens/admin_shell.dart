import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/admin_api.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _selected = 0;

  static const _tabs = [
    (Icons.dashboard_rounded, 'Analytics'),
    (Icons.receipt_long_rounded, 'Live Orders'),
    (Icons.store_mall_directory_rounded, 'Dealers'),
    (Icons.inventory_2_rounded, 'Products'),
    (Icons.support_agent_rounded, 'Service & Complaints'),
    (Icons.people_alt_rounded, 'Customers'),
    (Icons.auto_awesome_rounded, 'AI Automation'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = const [
      _AnalyticsTab(),
      _OrdersTab(),
      _DealersTab(),
      _ProductsTab(),
      _ServiceDeskTab(),
      _CustomersTab(),
      _AutomationLogsTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.water_drop_rounded, color: Color(0xFF00B4D8)),
            SizedBox(width: 8),
            Text('AquaPurex Admin Control Center'),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout),
            label: const Text('Sign Out'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Row(
        children: [
          NavigationRail(
            extended: MediaQuery.of(context).size.width > 960,
            selectedIndex: _selected,
            onDestinationSelected: (i) => setState(() => _selected = i),
            destinations: _tabs
                .map((t) => NavigationRailDestination(icon: Icon(t.$1), label: Text(t.$2)))
                .toList(),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: pages[_selected]),
        ],
      ),
    );
  }
}

class _AnalyticsTab extends StatelessWidget {
  const _AnalyticsTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('orders').snapshots(),
      builder: (_, orderSnap) {
        final orders = orderSnap.data?.docs ?? [];
        final paidRevenue = orders
            .where((d) => d.data()['paymentStatus'] == 'paid')
            .fold<double>(0, (s, d) => s + ((d.data()['totalAmount'] ?? 0) as num).toDouble());

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Live Operations Overview', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _StatCard('Total Orders', '${orders.length}', Icons.shopping_bag, Colors.teal),
                _StatCard('Paid Revenue', '₹${paidRevenue.toStringAsFixed(0)}', Icons.currency_rupee, Colors.green),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('dealer_applications').where('status', isEqualTo: 'pending').snapshots(),
                  builder: (_, s) => _StatCard('Pending Dealers', '${s.data?.docs.length ?? 0}', Icons.pending_actions, Colors.orange),
                ),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('service_requests').where('status', isEqualTo: 'pending').snapshots(),
                  builder: (_, s) => _StatCard('Open Service Tickets', '${s.data?.docs.length ?? 0}', Icons.build, Colors.blue),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Text('Low Stock Alerts (Stock <= 10)', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance.collection('products').where('stock', isLessThanOrEqualTo: 10).snapshots(),
              builder: (_, snap) {
                final docs = snap.data?.docs ?? [];
                if (docs.isEmpty) return const Text('All products have healthy stock.');
                return Card(
                  child: Column(
                    children: docs.map((d) {
                      final p = d.data();
                      return ListTile(
                        leading: const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                        title: Text('${p['name']} (${p['sku']})'),
                        trailing: Text('Stock: ${p['stock']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                      );
                    }).toList(),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  const _StatCard(this.title, this.value, this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 10),
              Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              Text(title, style: const TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrdersTab extends StatelessWidget {
  const _OrdersTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('orders').orderBy('createdAt', descending: true).snapshots(),
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('No orders yet.'));
        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final d = docs[i].data();
            final id = docs[i].id;
            final currentStatus = (d['orderStatus'] ?? 'placed') as String;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text('Order #$id (${d['userRole']?.toString().toUpperCase()})', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('Buyer: ${d['userName']} (${d['userEmail']}) • Total: ₹${d['totalAmount']} • Payment: ${d['paymentStatus']}'),
                trailing: DropdownButton<String>(
                  value: currentStatus,
                  items: ['placed', 'confirmed', 'packed', 'shipped', 'delivered', 'cancelled']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s.toUpperCase())))
                      .toList(),
                  onChanged: (next) async {
                    if (next == null || next == currentStatus) return;
                    try {
                      await AdminApi.updateOrderStatus(id, next);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Order updated to $next')));
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                      }
                    }
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _DealersTab extends StatelessWidget {
  const _DealersTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('dealer_applications').orderBy('submittedAt', descending: true).snapshots(),
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('No dealer applications yet.'));
        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final d = docs[i].data();
            final uid = docs[i].id;
            final status = d['status'] ?? 'pending';
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text('${d['businessName']} (${d['name']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('Email: ${d['email']} • Phone: ${d['phone']} • GST: ${d['gstNumber']}\nAddress: ${d['businessAddress']}'),
                isThreeLine: true,
                trailing: status == 'pending'
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FilledButton(
                            onPressed: () => AdminApi.decideDealer(uid, 'approved'),
                            child: const Text('Approve'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => AdminApi.decideDealer(uid, 'rejected', reason: 'Incomplete verification'),
                            child: const Text('Reject'),
                          ),
                        ],
                      )
                    : Chip(label: Text(status.toString().toUpperCase())),
              ),
            );
          },
        );
      },
    );
  }
}

class _ProductsTab extends StatelessWidget {
  const _ProductsTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('products').snapshots(),
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Product Catalog (${docs.length} items)', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (_, i) {
                    final p = docs[i].data();
                    return Card(
                      child: ListTile(
                        title: Text('${p['name']} (${p['sku']})'),
                        subtitle: Text('${p['categoryName']} • Retail: ₹${p['retailPrice']} • Wholesale: ₹${p['wholesalePrice']} • MOQ: ${p['minOrderQty']}'),
                        trailing: Text('Stock: ${p['stock']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ServiceDeskTab extends StatelessWidget {
  const _ServiceDeskTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('service_requests').orderBy('createdAt', descending: true).snapshots(),
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('No service requests yet.'));
        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final s = docs[i].data();
            final id = docs[i].id;
            final current = (s['status'] ?? 'pending') as String;
            return Card(
              child: ListTile(
                title: Text('${s['productName']} — ${s['serviceType']}'),
                subtitle: Text('Customer: ${s['userName']} • Date: ${s['preferredDate']} • ${s['address']}'),
                trailing: DropdownButton<String>(
                  value: current,
                  items: ['pending', 'assigned', 'in_progress', 'completed', 'cancelled']
                      .map((v) => DropdownMenuItem(value: v, child: Text(v.toUpperCase())))
                      .toList(),
                  onChanged: (next) {
                    if (next != null && next != current) AdminApi.updateServiceStatus(id, next);
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _CustomersTab extends StatelessWidget {
  const _CustomersTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final u = docs[i].data();
            return Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(u['name'] ?? 'User'),
                subtitle: Text('${u['email']} • ${u['phone']}'),
                trailing: Chip(label: Text('${u['role']}'.toUpperCase())),
              ),
            );
          },
        );
      },
    );
  }
}

class _AutomationLogsTab extends StatelessWidget {
  const _AutomationLogsTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('automation_logs').orderBy('createdAt', descending: true).snapshots(),
      builder: (_, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('No daily automation runs logged yet.'));
        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final l = docs[i].data();
            return Card(
              child: ListTile(
                title: Text('${l['runDate']} — ${l['productName']} (${l['status']})'),
                subtitle: Text('${l['caption'] ?? ''}\nIG Media ID: ${l['igMediaId'] ?? '-'} • Error: ${l['errorMessage'] ?? 'None'}'),
                isThreeLine: true,
              ),
            );
          },
        );
      },
    );
  }
}
