// lib/main.dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const ManualLoginApp());
}

class ManualLoginApp extends StatelessWidget {
  const ManualLoginApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Manual Login (Firestore)',
      theme: ThemeData(
        primarySwatch: Colors.purple,
      ),
      home: const LoginScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;
  String _message = '';

  final CollectionReference<Map<String, dynamic>> users =
      FirebaseFirestore.instance.collection('users');

  /// Main login function (debug-friendly)
  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _loading = true;
      _message = '';
    });

    final enteredEmail = _emailCtrl.text.trim();
    final enteredPassword = _passCtrl.text; // don't auto-trim password if you allow trailing spaces intentionally

    try {
      // 1) Try exact match on 'email' field
      QuerySnapshot<Map<String, dynamic>> qs =
          await users.where('email', isEqualTo: enteredEmail).limit(1).get();

      debugPrint('DEBUG: after exact email query, docsFound=${qs.docs.length} for "$enteredEmail"');

      // 2) If nothing found, attempt case-insensitive fallback using 'email_lower' field
      if (qs.docs.isEmpty) {
        final lower = enteredEmail.toLowerCase();
        qs = await users.where('email_lower', isEqualTo: lower).limit(1).get();
        debugPrint('DEBUG: after email_lower fallback, docsFound=${qs.docs.length} for "$lower"');
      }

      if (qs.docs.isEmpty) {
        setState(() {
          _message = 'Invalid email or password';
          _loading = false;
        });
        return;
      }

      final doc = qs.docs.first;
      final data = doc.data();

      // Safely convert values to strings (works when fields are string or number)
      final storedEmail = data['email']?.toString() ?? '(missing)';
      final storedPass = data['password']?.toString() ?? '(missing)';
      final storedName = data['name']?.toString() ?? '(no-name)';
      final storedPhone = (data['phone'] ?? data['number'])?.toString() ?? '';

      // debug prints (only for local debugging)
      debugPrint('DEBUG: docId=${doc.id}');
      debugPrint('DEBUG: storedEmail="$storedEmail"');
      debugPrint('DEBUG: storedPass="$storedPass"');
      debugPrint('DEBUG: enteredEmail="$enteredEmail"');
      debugPrint('DEBUG: enteredPass="$enteredPassword" (len=${enteredPassword.length})');

      final enteredNorm = enteredPassword.trim();
      final storedNorm = storedPass.trim();

      debugPrint('DEBUG: compared enteredNorm="$enteredNorm" to storedNorm="$storedNorm"');

      if (enteredNorm == storedNorm) {
        setState(() => _loading = false);
        Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) =>
                DashboardScreen(name: storedName, email: storedEmail, phone: storedPhone)));
      } else {
        setState(() {
          _message = 'Invalid email or password';
          _loading = false;
        });
      }
    } catch (e, st) {
      debugPrint('Login error: $e\n$st');
      setState(() {
        _message = 'Login error: $e';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Clean/professional simple layout
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  const Text('Welcome Back', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  const Text('Sign in to your account', style: TextStyle(color: Colors.black54)),
                  const SizedBox(height: 26),
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.email_outlined),
                          ),
                          validator: (v) => v == null || v.trim().isEmpty ? 'Enter email' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Password',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          validator: (v) => v == null || v.isEmpty ? 'Enter password' : null,
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _loading ? null : _login,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            child: _loading
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Text('Login', style: TextStyle(fontSize: 16)),
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (_message.isNotEmpty) Text(_message, style: const TextStyle(color: Colors.red)),
                        const SizedBox(height: 14),
                        const Divider(),
                        const SizedBox(height: 8),
                        const Text('This demo uses Firestore for user data. Do not use plain-text passwords in real apps.', style: TextStyle(color: Colors.black54)),
                      ],
                    ),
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

class DashboardScreen extends StatelessWidget {
  final String name;
  final String email;
  final String phone;
  const DashboardScreen({required this.name, required this.email, required this.phone, super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Welcome, $name', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text(email, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 18),
            Text('Phone: $phone', style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 26),
            ElevatedButton(
              onPressed: () {
                // simple return to login
                Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
              },
              child: const Text('Sign out'),
            ),
          ]),
        ),
      ),
    );
  }
}
