import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/chat_service.dart';

class LinkWebDeviceScreen extends StatefulWidget {
  final String token;
  const LinkWebDeviceScreen({super.key, required this.token});
  @override State<LinkWebDeviceScreen> createState() => _LinkWebDeviceScreenState();
}

class _LinkWebDeviceScreenState extends State<LinkWebDeviceScreen> {
  final _api = ChatService();
  final _camera = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  bool _busy = false;
  String? _error;
  final _pattern = RegExp(r'^spot365-link:v1:([a-f0-9-]{36}):([a-f0-9]{64})$');

  Future<void> scan(BarcodeCapture capture) async {
    if (_busy || !mounted) return;
    for (final barcode in capture.barcodes) {
      final match = _pattern.firstMatch(barcode.rawValue ?? '');
      if (match == null) continue;
      setState(() { _busy = true; _error = null; });
      try {
        await _camera.stop();
        if (!mounted) return;
        final approve = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Link this web browser?'),
          content: const Text('Only approve a QR code you just opened on your own Spot365 browser. This gives that browser access to your account for up to 12 hours. Never scan a QR code sent by someone else.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Approve'))],
        ));
        if (approve == true && mounted) {
          await _api.approveLink(widget.token, match.group(1)!, match.group(2)!);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Browser approved.')));
            Navigator.pop(context); return;
          }
        }
      } catch (_) {
        if (mounted) setState(() => _error = 'Code expired or could not be approved. Generate another QR code.');
      }
      if (mounted) {
        setState(() => _busy = false);
        try { await _camera.start(); } catch (_) { if (mounted) setState(() => _error = 'Camera unavailable. Check camera permission.'); }
      }
      return;
    }
  }

  @override void dispose() { _camera.dispose(); _api.client.close(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Link web device')),
    body: Column(children: [
      const Padding(padding: EdgeInsets.all(16), child: Text('Open Spot365 on your own browser, tap Link with QR code, then scan it here.')),
      if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
      Expanded(child: MobileScanner(controller: _camera, onDetect: scan)),
    ]),
  );
}
