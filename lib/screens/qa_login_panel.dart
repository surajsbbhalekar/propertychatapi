import 'package:flutter/material.dart';

/// Only mounted in explicitly enabled local debug builds. The caller still
/// authenticates against Laravel's existing password login API.
class QaLoginPanel extends StatefulWidget {
  const QaLoginPanel({super.key, required this.onLogin});
  final Future<bool> Function(String mobile, String password) onLogin;

  @override
  State<QaLoginPanel> createState() => _QaLoginPanelState();
}

class _QaLoginPanelState extends State<QaLoginPanel> {
  String _mobile = '0000000001';
  final _password = TextEditingController();
  bool _busy = false;
  bool _failed = false;

  void _select(String mobile) {
    setState(() {
      _mobile = mobile;
      _password.clear();
      _failed = false;
    });
  }

  Future<void> _login() async {
    if (_busy || _password.text.isEmpty) return;
    setState(() { _busy = true; _failed = false; });
    try {
      final success = await widget.onLogin(_mobile, _password.text);
      if (mounted) {
        if (success) _password.clear();
        setState(() => _failed = !success);
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Local QA login', textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        const Text('Choose a test account and use its generated password.',
          textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            ChoiceChip(label: const Text('QA User 1'), selected: _mobile == '0000000001',
              onSelected: _busy ? null : (_) => _select('0000000001')),
            ChoiceChip(label: const Text('QA User 2'), selected: _mobile == '0000000002',
              onSelected: _busy ? null : (_) => _select('0000000002')),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          enabled: !_busy,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Temporary QA password',
            border: OutlineInputBorder()),
          onSubmitted: (_) => _login(),
        ),
        if (_failed) const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('QA sign-in failed. Check the generated password and API connection.'),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: _busy ? null : _login,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Sign in to test'),
          ),
        ),
      ],
    );
  }
}
