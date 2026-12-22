import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api.dart';

void main() => runApp(const SpotApp());

class SpotApp extends StatefulWidget {
  const SpotApp({super.key});
  @override
  State<SpotApp> createState() => _SpotAppState();
}

class _SpotAppState extends State<SpotApp> {
  final api = Api();
  final storage = const FlutterSecureStorage();
  final mobile = TextEditingController();
  final password = TextEditingController();
  Map<String, dynamic>? user;
  bool busy = true;
  String? error;
  bool restoreFailed = false;

  @override
  void initState() { super.initState(); restore(); }
  @override
  void dispose() { mobile.dispose(); password.dispose(); api.client.close(); super.dispose(); }

  Future<void> restore() async {
    setState(() { busy = true; error = null; restoreFailed = false; });
    try {
      api.token = await storage.read(key: 'session');
      if (api.token != null) {
        final result = await api.request('authuser');
        user = Map<String, dynamic>.from(result['data'] as Map);
      }
    } catch (e) {
      if (e is ApiException && (e.status == 401 || e.status == 403)) {
        await storage.delete(key: 'session');
        api.token = null;
      } else { error = e.toString(); restoreFailed = true; }
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> login() async {
    if (busy || mobile.text.trim().isEmpty || password.text.isEmpty) return;
    setState(() { busy = true; error = null; });
    try {
      final result = await api.request('login', method: 'POST', data: {'mobile': mobile.text.trim(), 'password': password.text});
      final token = result['token'] as String;
      final profile = Map<String, dynamic>.from(result['user'] as Map);
      await storage.write(key: 'session', value: token);
      api.token = token;
      user = profile;
      password.clear();
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> logout() async {
    if (busy) return;
    setState(() { busy = true; error = null; });
    try {
      await api.request('logout', method: 'POST');
      await storage.delete(key: 'session');
      api.token = null;
      user = null;
    } catch (e) { error = e.toString(); }
    finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Spot365', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff087c68)), useMaterial3: true),
    home: Scaffold(
      appBar: AppBar(title: const Text('spot365'), actions: [if (user != null) IconButton(onPressed: busy ? null : logout, icon: const Icon(Icons.logout), tooltip: 'Sign out')]),
      body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (busy) const LinearProgressIndicator(),
          if (error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(error!, style: const TextStyle(color: Colors.red))),
          if (restoreFailed) FilledButton(onPressed: busy ? null : restore, child: const Text('Retry session'))
          else if (user == null) ...[
            const Icon(Icons.home_work_outlined, size: 64),
            const SizedBox(height: 20),
            const Text('Welcome to Spot365', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            TextField(controller: mobile, enabled: !busy, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile number', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            TextField(controller: password, enabled: !busy, obscureText: true, decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder())),
            const SizedBox(height: 20),
            FilledButton(onPressed: busy ? null : login, child: const Text('Sign in')),
          ] else ...[
            Text('Welcome, ${user!['name'] ?? ''}', style: const TextStyle(fontSize: 24)),
            const Text('Your account is connected. Chat and property screens are not yet implemented.'),
          ],
        ],
      ))))),
    ),
  );
}
