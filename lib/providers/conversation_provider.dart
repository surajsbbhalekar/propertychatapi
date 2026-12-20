import 'package:flutter/foundation.dart';

import '../model/conversation.dart';
import '../services/chat_service.dart';

class ConversationProvider with ChangeNotifier {
  ConversationProvider({ChatService? service}) : service = service ?? ChatService();

  final ChatService service;
  final List<Conversation> conversations = [];
  String? nextCursor;
  bool loading = false;

  Future<void> refresh(String token) async {
    loading = true;
    notifyListeners();
    try {
      final page = await service.conversations(token);
      conversations
        ..clear()
        ..addAll(page.items);
      nextCursor = page.nextCursor;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> loadMore(String token) async {
    if (loading || nextCursor == null) return;
    loading = true;
    notifyListeners();
    try {
      final page = await service.conversations(token, cursor: nextCursor);
      final existing = conversations.map((item) => item.id).toSet();
      conversations.addAll(page.items.where((item) => existing.add(item.id)));
      nextCursor = page.nextCursor;
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
