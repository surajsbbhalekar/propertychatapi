import 'dart:math';

import 'package:flutter/foundation.dart';

import '../model/chat_message.dart';
import '../services/chat_service.dart';
import '../services/realtime_service.dart';

class ChatProvider with ChangeNotifier {
  ChatProvider({
    ChatService? service,
    RealtimeService? realtime,
    this.onUnauthorized,
  })  : service = service ?? ChatService(),
        realtime = realtime ?? RealtimeService();

  final ChatService service;
  final RealtimeService realtime;
  final VoidCallback? onUnauthorized;
  final List<ChatMessage> messages = [];

  String? olderCursor;
  int? conversationId;
  String? _token;

  Future<void> open(String token, int id) async {
    _token = token;
    conversationId = id;
    messages.clear();
    final page = await service.messages(token, id);
    _merge(page.items);
    olderCursor = page.nextCursor;
    await service.read(token, id);
    realtime.startPolling(refreshLatest);
    notifyListeners();
  }

  Future<void> refreshLatest() async {
    if (_token == null || conversationId == null) return;
    try {
      final page = await service.messages(_token!, conversationId!);
      _merge(page.items);
      notifyListeners();
    } on ChatApiException catch (error) {
      if (error.status == 401) onUnauthorized?.call();
    }
  }

  Future<void> loadOlder() async {
    if (olderCursor == null || _token == null || conversationId == null) return;
    final page = await service.messages(
      _token!,
      conversationId!,
      cursor: olderCursor,
    );
    _merge(page.items);
    olderCursor = page.nextCursor;
    notifyListeners();
  }

  Future<void> send(String text, int myId, String myName) async {
    if (_token == null || conversationId == null || text.trim().isEmpty) return;
    final clientId = _uuid();
    final optimistic = ChatMessage(
      conversationId: conversationId!,
      senderId: myId,
      senderName: myName,
      message: text.trim(),
      clientMessageId: clientId,
      isMine: true,
      state: 'sending',
    );
    messages.add(optimistic);
    notifyListeners();
    await _persist(optimistic);
  }

  Future<void> retry(ChatMessage failed) async {
    if (failed.state != 'failed' || failed.clientMessageId == null) return;
    final index = messages.indexOf(failed);
    final sending = failed.copyWith(state: 'sending');
    if (index >= 0) messages[index] = sending;
    notifyListeners();
    await _persist(sending);
  }

  Future<void> _persist(ChatMessage optimistic) async {
    try {
      final canonical = await service.send(
        _token!,
        conversationId!,
        optimistic.message,
        optimistic.clientMessageId!,
      );
      final index = messages.indexWhere(
        (message) => message.clientMessageId == optimistic.clientMessageId,
      );
      if (index >= 0) messages[index] = canonical;
      _dedupe();
    } on ChatApiException catch (error) {
      if (error.status == 401) onUnauthorized?.call();
      _markFailed(optimistic.clientMessageId!);
    } catch (_) {
      _markFailed(optimistic.clientMessageId!);
    }
    notifyListeners();
  }

  void _markFailed(String clientId) {
    final index = messages.indexWhere(
      (message) => message.clientMessageId == clientId,
    );
    if (index >= 0) messages[index] = messages[index].copyWith(state: 'failed');
  }

  void addRealtime(ChatMessage message) {
    _merge([message]);
    notifyListeners();
  }

  void _merge(Iterable<ChatMessage> incoming) {
    for (final message in incoming) {
      final index = messages.indexWhere(
        (current) =>
            (message.id != null && current.id == message.id) ||
            (message.clientMessageId != null &&
                current.clientMessageId == message.clientMessageId),
      );
      if (index >= 0) {
        messages[index] = message;
      } else {
        messages.add(message);
      }
    }
    _dedupe();
    messages.sort((a, b) => (a.id ?? 1 << 62).compareTo(b.id ?? 1 << 62));
  }

  void _dedupe() {
    final ids = <int>{};
    messages.removeWhere((message) => message.id != null && !ids.add(message.id!));
  }

  String _uuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  @override
  void dispose() {
    realtime.dispose();
    super.dispose();
  }
}
