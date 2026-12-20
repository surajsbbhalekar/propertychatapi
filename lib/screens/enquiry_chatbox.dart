import 'dart:async';
import 'package:flutter/material.dart';
import '../services/chat_push_service.dart';
import 'package:provider/provider.dart';
import '../providers/chat_provider.dart';

class EnquiryChatbox extends StatefulWidget {
  final int conversationId, propertyId, receiverId, myId;
  final String userName, token;
  final String? propertyTitle, thumbnailUrl;
  const EnquiryChatbox({super.key, required this.conversationId, required this.propertyId, required this.receiverId, required this.userName, required this.token, required this.myId, this.propertyTitle, this.thumbnailUrl});
  @override State<EnquiryChatbox> createState() => _EnquiryChatboxState();
}
class _EnquiryChatboxState extends State<EnquiryChatbox> with WidgetsBindingObserver {
  final input = TextEditingController();
  final scroll = ScrollController();
  late final ChatProvider chat;
  StreamSubscription<int>? _push;
  bool ready = false;
  String? error;
  @override void initState() {
    super.initState();
    chat = context.read<ChatProvider>();
    _push = ChatPushService.instance.hints.listen(chat.pushHint);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _open(); });
  }
  Future<void> _open() async {
    setState(() { ready = false; error = null; });
    try {
      await chat.open(widget.token, widget.conversationId);
      if (mounted) setState(() => ready = true);
    } catch (_) {
      if (mounted) setState(() => error = 'Could not open this conversation. Please retry.');
    }
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    chat.setForeground(state == AppLifecycleState.resumed);
  }
  @override void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _push?.cancel();
    chat.close();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }
  @override Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: dark ? const Color(0xff111e19) : const Color(0xfff0f5f1),
      appBar: AppBar(title: Consumer<ChatProvider>(builder: (_,provider,__) => Column(crossAxisAlignment: CrossAxisAlignment.start, children:[Text(widget.userName),Text(provider.presenceLabel,style: Theme.of(context).textTheme.labelSmall)])), backgroundColor: scheme.surface),
      body: SafeArea(top: false, child: Column(children: [
        if ((widget.propertyTitle ?? '').isNotEmpty) Container(color: scheme.surface, padding: const EdgeInsets.all(12), child: Row(children: [
          if ((widget.thumbnailUrl ?? '').startsWith('https://')) ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(widget.thumbnailUrl!, width: 58, height: 48, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(width: 58, child: Icon(Icons.home_outlined)))),
          if ((widget.thumbnailUrl ?? '').startsWith('https://')) const SizedBox(width: 10),
          Expanded(child: Text(widget.propertyTitle!, style: const TextStyle(fontWeight: FontWeight.w600))),
        ])),
        if (error != null) ListTile(title: Text(error!), trailing: TextButton(onPressed: _open, child: const Text('Retry'))),
        if (!ready && error == null) const LinearProgressIndicator(),
        Expanded(child: Consumer<ChatProvider>(builder: (_, provider, __) => ListView.builder(
          controller: scroll, padding: const EdgeInsets.all(12), itemCount: ready ? provider.messages.length + 1 : 0,
          reverse: true,
          itemBuilder: (_, index) {
            if (index == provider.messages.length) return provider.olderCursor == null ? const SizedBox.shrink() : Center(child: TextButton(onPressed: () async { try { await provider.loadOlder(); } catch (_) {} }, child: const Text('Load older messages')));
            final message = provider.messages[provider.messages.length - 1 - index];
            final bubble = message.isMine ? (dark ? const Color(0xff265640) : const Color(0xffd9f4e5)) : scheme.surface;
            return Align(alignment: message.isMine ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .82), margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: bubble, borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(message.message, style: TextStyle(color: scheme.onSurface)),
                  if (message.createdAt != null) Text(TimeOfDay.fromDateTime(message.createdAt!.toLocal()).format(context), style: Theme.of(context).textTheme.labelSmall),
                  if (message.state == 'failed') TextButton(onPressed: () => provider.retry(message), child: const Text('Retry')),
                  if (message.state == 'sending') const Text('Sending…', style: TextStyle(fontSize: 11)),
                ])));
          },
        ))),
        Container(color: scheme.surface, padding: const EdgeInsets.all(8), child: Row(children: [
          Expanded(child: TextField(controller: input, onChanged: chat.textChanged, enabled: ready, maxLength: 4000, decoration: InputDecoration(hintText: 'Message', counterText: '', filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)))),
          const SizedBox(width: 6),
          FilledButton(onPressed: !ready ? null : () async {
            final text = input.text.trim();
            if (text.isEmpty) return;
            input.clear();
            chat.textChanged('');
            await chat.send(text, widget.myId, '');
          }, child: const Icon(Icons.send)),
        ])),
      ])),
    );
  }
}
