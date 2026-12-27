import 'dart:math';

import 'package:flutter/foundation.dart';

import '../model/chat_message.dart';
import '../model/chat_attachment.dart';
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
  final Map<String,ChatAttachmentDraft> _pendingAttachments = {};
  ChatAttachmentDraft? pendingAttachment(ChatMessage message) => _pendingAttachments[message.clientMessageId];

  String? olderCursor;
  int? conversationId;
  String? _token;
  int _generation = 0;
  bool _disposed = false;
  bool _foreground = true, _syncing = false, _initialized = false;
  int _after = 0, _acked = 0, _delay = 5;
  DateTime? _typedAt;
  bool? online, typing;
  String get presenceLabel => typing == true ? 'typing…' : online == true ? 'Online' : online == false ? 'Offline' : 'Status unavailable';
  bool _current(int generation) => !_disposed && generation == _generation;
  void _notify() { if (!_disposed) notifyListeners(); }

  Future<void> open(String token, int id) async {
    realtime.stop();
    final generation = ++_generation;
    _token = token;
    conversationId = id;
    messages.clear();
    _pendingAttachments.clear();
    _after = _acked = 0; _syncing = false; _initialized = false; _typedAt = null; online = typing = null;
    final page = await service.messages(token, id);
    if (!_current(generation)) return;
    _merge(page.items);
    olderCursor = page.nextCursor;
    for (final message in page.items) { if ((message.id ?? 0) > _after) _after = message.id!; }
    if (!_current(generation)) return;
    _initialized = true;
    if (_foreground) realtime.startPolling(refreshLatest, delay: () => _delay);
    _notify();
  }

  void textChanged(String value) {
    final wasTyping = _isTyping;
    _typedAt = value.trim().isEmpty ? null : DateTime.now();
    if (!wasTyping && _typedAt != null) realtime.wake();
  }
  bool get _isTyping => _typedAt != null && DateTime.now().difference(_typedAt!).inMilliseconds < 4500;

  void setForeground(bool value) {
    _foreground = value;
    if (!value) {
      realtime.stop(); _typedAt = null; online = typing = null;
      _notify();
    } else if (_initialized && _token != null && conversationId != null) {
      realtime.startPolling(refreshLatest, delay: () => _delay);
      realtime.wake();
    }
  }

  void pushHint(int id) { if (conversationId == id && _foreground) realtime.wake(); }

  Future<void> refreshLatest() async {
    if (_token == null || conversationId == null || !_foreground || !_initialized || _syncing) return;
    final generation = _generation;
    final requested = _after;
    _syncing = true;
    try {
      final data = await service.sync(_token!, conversationId!, afterId: requested,
        readThrough: requested > _acked ? requested : null, typing: _isTyping);
      if (!_current(generation) || !_foreground) return;
      _acked = requested;
      _merge(data.messages);
      for (final message in data.messages) { if ((message.id ?? 0) > _after) _after = message.id!; }
      online = data.online; typing = data.typing;
      _delay = data.hasMore || _isTyping || typing == true ? 3 : data.messages.isNotEmpty || online == true ? 5 : 15;
      _notify();
    } on ChatApiException catch (error) {
      if (_current(generation)) {online = typing = null; _notify(); if (error.status == 401) onUnauthorized?.call();}
      rethrow;
    } catch (_) {
      if (_current(generation)) {online = typing = null; _notify();}
      rethrow;
    } finally {
      if (_current(generation)) _syncing = false;
    }
  }

  Future<void> loadOlder() async {
    if (olderCursor == null || _token == null || conversationId == null) return;
    final generation = _generation;
    final page = await service.messages(
      _token!,
      conversationId!,
      cursor: olderCursor,
    );
    if (!_current(generation)) return;
    _merge(page.items);
    olderCursor = page.nextCursor;
    _notify();
  }

  Future<void> send(String text, int myId, String myName, {ChatAttachmentDraft? attachment}) async {
    if (_token == null || conversationId == null || (text.trim().isEmpty && attachment == null)) return;
    final clientId = _uuid();
    final optimistic = ChatMessage(
      conversationId: conversationId!,
      senderId: myId,
      senderName: myName,
      message: text.trim(),
      clientMessageId: clientId,
      isMine: true,
      state: 'sending',
      attachment: attachment?.info,
      createdAt: DateTime.now(),
    );
    if (attachment != null) _pendingAttachments[clientId] = attachment;
    messages.add(optimistic);
    _notify();
    await _persist(optimistic);
  }

  Future<void> retry(ChatMessage failed) async {
    if (failed.state != 'failed' || failed.clientMessageId == null) return;
    final index = messages.indexOf(failed);
    final sending = failed.copyWith(state: 'sending');
    if (index < 0 || _token == null || conversationId != failed.conversationId) return;
    messages[index] = sending;
    _notify();
    await _persist(sending);
  }

  Future<void> _persist(ChatMessage optimistic) async {
    final generation = _generation;
    try {
      final canonical = await service.send(
        _token!,
        conversationId!,
        optimistic.message,
        optimistic.clientMessageId!,
        attachment: _pendingAttachments[optimistic.clientMessageId],
      );
      if (!_current(generation)) return;
      final index = messages.indexWhere(
        (message) => message.clientMessageId == optimistic.clientMessageId,
      );
      if (index >= 0 && !messages[index].deletedForEveryone) messages[index] = canonical;
      _pendingAttachments.remove(optimistic.clientMessageId);
      _dedupe();
      _typedAt = null;
      realtime.wake();
    } on ChatApiException catch (error) {
      if (error.status == 401) onUnauthorized?.call();
      if (_current(generation)) _markFailed(optimistic.clientMessageId!);
    } catch (_) {
      if (_current(generation)) _markFailed(optimistic.clientMessageId!);
    }
    _notify();
  }

  void _markFailed(String clientId) {
    final index = messages.indexWhere(
      (message) => message.clientMessageId == clientId,
    );
    if (index >= 0 && messages[index].id == null) messages[index] = messages[index].copyWith(state: 'failed');
  }

  void addRealtime(ChatMessage message) {
    _merge([message]);
    _notify();
  }

  void _merge(Iterable<ChatMessage> incoming) {
    for (final message in incoming) {
      final index = messages.indexWhere(
        (current) =>
            (message.id != null && current.id == message.id) ||
            (message.clientMessageId != null &&
                current.clientMessageId == message.clientMessageId),
      );
      if (message.id != null && message.clientMessageId != null) _pendingAttachments.remove(message.clientMessageId);
      if (index >= 0) {
        if (!messages[index].deletedForEveryone) messages[index] = message;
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

  void close() {
    _generation++;
    realtime.stop();
    _token = null;
    conversationId = null;
    olderCursor = null;
    _after = _acked = 0; _syncing = false; _initialized = false; online = typing = null; _typedAt = null;
    messages.clear();
    _pendingAttachments.clear();
  }

  @override
  void dispose() {
    _disposed = true;
    _pendingAttachments.clear();
    _generation++;
    realtime.dispose();
    super.dispose();
  }
}
