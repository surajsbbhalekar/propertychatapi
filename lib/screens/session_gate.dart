import 'package:flutter/material.dart';
import '../helper/authtokenuser.dart';
import 'auth_screen.dart';
import 'main_home_tabs.dart';

/// Restore the existing session immediately; there is no timed startup screen.
class SessionGate extends StatefulWidget {
  const SessionGate({super.key, this.readToken});
  final Future<String?> Function()? readToken;

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late final Future<String?> _session;

  @override
  void initState() {
    super.initState();
    _session = _restore();
  }

  Future<String?> _restore() async {
    try {
      return await (widget.readToken ?? Authtokenuser.getToken)();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _session,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold();
        }
        return snapshot.data?.isNotEmpty == true
            ? const MainHomeTabs()
            : const AuthScreen();
      },
    );
  }
}
