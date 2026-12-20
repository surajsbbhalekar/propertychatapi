import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'chat_service.dart';

/// FCM is only a best-effort wake-up signal. No message text is trusted from it.
class ChatPushService {
  ChatPushService._();
  static final instance = ChatPushService._();
  static const enabled = bool.fromEnvironment('SPOT365_FCM_ENABLED', defaultValue: false);
  final _hints = StreamController<int>.broadcast();
  Stream<int> get hints => _hints.stream;
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _incoming;
  String? _session;
  int _generation = 0;
  String? _registeredToken;
  final _api = ChatService();

  Future<void> bind(String token) async {
    if (!enabled || kIsWeb || ![TargetPlatform.android, TargetPlatform.iOS].contains(defaultTargetPlatform)) return;
    if (_session == token) return;
    await close();
    final generation = ++_generation;
    _session = token;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      if (generation != _generation) return;
      final messaging = FirebaseMessaging.instance;
      final permission = await messaging.requestPermission();
      if (generation != _generation || permission.authorizationStatus == AuthorizationStatus.denied) return;
      final platform = defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
      Future<void> register(String fcm) async {
        if (generation != _generation || fcm == _registeredToken) return;
        try {
          await _api.registerDevice(token, fcm, platform);
          if (generation == _generation) _registeredToken = fcm;
        } catch (_) { /* cursor sync remains available without push */ }
      }
      _incoming = FirebaseMessaging.onMessage.listen((message) {
        if (generation != _generation || message.data['type'] != 'property_message') return;
        final id = int.tryParse(message.data['conversation_id']?.toString() ?? '');
        if (id != null) _hints.add(id);
      });
      _refresh = messaging.onTokenRefresh.listen((fcm) { register(fcm); });
      final fcm = await messaging.getToken();
      if (fcm != null) await register(fcm);
    } catch (_) { /* no Firebase configuration: fall back to HTTP sync */ }
  }

  Future<void> close() async {
    _generation++;
    _session = _registeredToken = null;
    await _refresh?.cancel(); _refresh = null;
    await _incoming?.cancel(); _incoming = null;
  }

  Future<void> logout() async {
    await close();
    if (enabled && !kIsWeb && Firebase.apps.isNotEmpty) {
      try { await FirebaseMessaging.instance.deleteToken().timeout(const Duration(seconds: 5)); } catch (_) {}
    }
  }
}
