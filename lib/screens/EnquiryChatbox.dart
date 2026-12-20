import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/chat_provider.dart';

class EnquiryChatbox extends StatefulWidget {
  final int conversationId, propertyId, receiverId, myId;
  final String userName, token;
  const EnquiryChatbox({super.key, required this.conversationId, required this.propertyId, required this.receiverId, required this.userName, required this.token, required this.myId});
  @override State<EnquiryChatbox> createState() => _EnquiryChatboxState();
}

class _EnquiryChatboxState extends State<EnquiryChatbox> with WidgetsBindingObserver {
  final input = TextEditingController();
  final scroll = ScrollController();
  @override void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); WidgetsBinding.instance.addPostFrameCallback((_) => context.read<ChatProvider>().open(widget.token, widget.conversationId)); }
  @override void didChangeAppLifecycleState(AppLifecycleState state) { if (state == AppLifecycleState.resumed) context.read<ChatProvider>().refreshLatest(); }
  @override void dispose() { WidgetsBinding.instance.removeObserver(this); input.dispose(); scroll.dispose(); context.read<ChatProvider>().realtime.stop(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffe5ddd5),
    appBar: AppBar(backgroundColor: const Color(0xff1b5e20), title: Text(widget.userName, style: const TextStyle(color: Colors.white))),
    body: Column(children: [
      Expanded(child: Consumer<ChatProvider>(builder: (_, provider, __) => ListView.builder(
        controller: scroll, padding: const EdgeInsets.all(15), itemCount: provider.messages.length,
        itemBuilder: (_, index) { final message = provider.messages[index]; return Align(
          alignment: message.isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: message.isMine ? const Color(0xffdcf8c6) : Colors.white, borderRadius: BorderRadius.circular(12)), child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(message.message), if (message.state != 'sent') Text(message.state, style: TextStyle(fontSize: 10, color: message.state == 'failed' ? Colors.red : Colors.grey))])));
        },
      ))),
      Container(color: Colors.white, padding: const EdgeInsets.all(8), child: Row(children: [
        Expanded(child: TextField(controller: input, maxLength: 4000, decoration: const InputDecoration(hintText: 'Type a message', counterText: ''))),
        IconButton(tooltip: 'Send message', icon: const Icon(Icons.send, color: Color(0xff075e54)), onPressed: () async { final text = input.text; input.clear(); await context.read<ChatProvider>().send(text, widget.myId, ''); }),
      ])),
    ]),
  );
}
