import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../services/api_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isRegister = false;
  bool _applyAsDealer = false;
  bool _loading = false;
  String? _error;

  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _bizNameCtrl = TextEditingController();
  final _gstCtrl = TextEditingController();
  final _bizAddrCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _bizNameCtrl.dispose();
    _gstCtrl.dispose();
    _bizAddrCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      String? fcmToken;
      try {
        fcmToken = await FirebaseMessaging.instance.getToken();
      } catch (_) {}

      if (_isRegister) {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text,
        );
        await cred.user?.updateDisplayName(_nameCtrl.text.trim());
        await ApiService.registerProfile(
          name: _nameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          fcmToken: fcmToken,
        );
        if (_applyAsDealer) {
          await ApiService.applyAsDealer(
            businessName: _bizNameCtrl.text.trim(),
            gstNumber: _gstCtrl.text.trim(),
            businessAddress: _bizAddrCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
          );
        }
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text,
        );
        await ApiService.registerProfile(
          name: FirebaseAuth.instance.currentUser?.displayName ?? 'AquaPurex User',
          phone: _phoneCtrl.text.trim(),
          fcmToken: fcmToken,
        );
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AquaTheme.primaryTeal, AquaTheme.accentCyan],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Column(
                      children: [
                        Icon(Icons.water_drop_rounded, color: Colors.white, size: 44),
                        SizedBox(height: 8),
                        Text(
                          'AquaPurex',
                          style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          'Pure Water. Smart Living.',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Sign In')),
                      ButtonSegment(value: true, label: Text('Create Account')),
                    ],
                    selected: {_isRegister},
                    onSelectionChanged: (s) => setState(() => _isRegister = s.first),
                  ),
                  const SizedBox(height: 16),
                  if (_isRegister) ...[
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Full Name', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Phone (+91...)', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder()),
                  ),
                  if (_isRegister) ...[
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Apply as Wholesale Dealer'),
                      subtitle: const Text('Requires Admin approval for bulk pricing'),
                      value: _applyAsDealer,
                      onChanged: (v) => setState(() => _applyAsDealer = v),
                    ),
                    if (_applyAsDealer) ...[
                      TextField(
                        controller: _bizNameCtrl,
                        decoration: const InputDecoration(labelText: 'Business Name', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _gstCtrl,
                        decoration: const InputDecoration(labelText: 'GST Number (Optional)', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _bizAddrCtrl,
                        decoration: const InputDecoration(labelText: 'Business Address', border: OutlineInputBorder()),
                      ),
                    ],
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: AquaTheme.error, fontSize: 13)),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_isRegister ? 'Register' : 'Sign In'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PendingDealerGate extends StatelessWidget {
  final String dealerStatus;
  const PendingDealerGate({super.key, required this.dealerStatus});

  @override
  Widget build(BuildContext context) {
    final isRejected = dealerStatus == 'rejected';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dealer Verification'),
        actions: [
          IconButton(
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isRejected ? Icons.cancel_outlined : Icons.hourglass_top_rounded,
                size: 64,
                color: isRejected ? AquaTheme.error : AquaTheme.warning,
              ),
              const SizedBox(height: 16),
              Text(
                isRejected ? 'Dealer Application Rejected' : 'Dealer Approval Pending',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                isRejected
                    ? 'Please contact AquaPurex support or re-apply from a customer account.'
                    : 'Our Admin team is reviewing your business application. You will receive an SMS, Email, and Push notification once approved.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
