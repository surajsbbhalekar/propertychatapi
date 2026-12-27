import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey,TextInputAction;
import 'dart:typed_data';
import 'package:spot365/model/chat_attachment.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spot365/ui/spot_mobile.dart';
import 'package:spot365/ui/spot_theme.dart';
import 'package:provider/provider.dart';
import 'package:spot365/providers/group_provider.dart';
import 'package:spot365/screens/chat_inbox_screen.dart';

void main() {
  testWidgets('wide Flutter web viewport still shows one app column', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => SpotAppViewport(child: child ?? const SizedBox.shrink()),
      home: Scaffold(body: Builder(builder: (context) => Text('app-width:${MediaQuery.sizeOf(context).width}'))),
    ));
    expect(tester.getSize(find.byKey(const ValueKey('spot-app-viewport'))).width, 600);
    expect(find.text('app-width:600.0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile navigation shows functional tabs at phone width', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var selected = 0;
    await tester.pumpWidget(MaterialApp(theme: SpotTheme.build(Brightness.light),
      home: StatefulBuilder(builder: (context, setState) => Scaffold(
        bottomNavigationBar: SpotMobileNavigation(selectedIndex: selected,
          onChanged: (index) => setState(() => selected = index)),
      )),
    ));
    for (final tab in SpotMobileNavigation.labels) {
      expect(find.text(tab), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('mobile-tab-1')));
    await tester.pump();
    expect(selected, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('thread tile exposes property context, unread and inquiry chooser', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var opened = false, chose = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SpotMobileThreadTile(
      avatar: const CircleAvatar(child: Text('A')), title: 'A property contact',
      preview: 'Is the property still available?', contextLabel: 'Three bedroom apartment · 2 properties',
      time: 'Yesterday', unread: 3, onTap: () => opened = true, onMore: () => chose = true,
    ))));
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Three bedroom apartment · 2 properties'), findsOneWidget);
    await tester.tap(find.text('A property contact'));
    await tester.tap(find.byTooltip('Choose property inquiry'));
    expect(opened, isTrue);
    expect(chose, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile composer rejects blank messages and opens actual property action', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var sent = '', added = false;
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: SpotTheme.build(Brightness.dark), home: Scaffold(
      bottomNavigationBar: SpotChatComposer(controller: controller, onSend: () => sent = controller.text,
        onAddProperty: () => added = true),
    )));
    final sendButton = find.widgetWithIcon(IconButton, Icons.send_rounded);
    expect(tester.widget<IconButton>(sendButton).onPressed, isNull);
    await tester.tap(find.byTooltip('Add property'));
    expect(added, isTrue);
    await tester.enterText(find.byKey(const ValueKey('mobile-message-input')), 'Hello from mobile');
    await tester.pump();
    expect(tester.widget<IconButton>(sendButton).onPressed, isNotNull);
    await tester.tap(sendButton);
    expect(sent, 'Hello from mobile');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Enter and keyboard Send submit, while Shift+Enter inserts a newline', (tester) async {
    final controller=TextEditingController();
    addTearDown(controller.dispose);
    final sent=<String>[];
    await tester.pumpWidget(MaterialApp(home:Scaffold(bottomNavigationBar:SpotChatComposer(
      controller:controller,onSend:(){sent.add(controller.text);controller.clear();},
    ))));
    final field=find.byKey(const ValueKey('mobile-message-input'));
    await tester.enterText(field,'first');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);await tester.pump();
    expect(sent,['first']);
    await tester.enterText(field,'second');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);await tester.pump();
    expect(controller.text,'second\n');
    expect(sent.length,1);
    await tester.testTextInput.receiveAction(TextInputAction.send);await tester.pump();
    expect(sent,['first','second\n']);
  });

  testWidgets('attachment-only composer can send PDF with empty caption', (tester) async {
    final controller=TextEditingController();
    addTearDown(controller.dispose);
    final draft=ChatAttachmentDraft.create('brochure.pdf',Uint8List.fromList([37,80,68,70,45]));
    var sent=0,attached=0;
    await tester.binding.setSurfaceSize(const Size(320,640));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home:Scaffold(bottomNavigationBar:SpotChatComposer(
      controller:controller,onSend:()=>sent++,attachment:draft,onAttach:()=>attached++,
      onAddProperty:(){},onRemoveAttachment:(){},
    ))));
    expect(find.text('brochure.pdf'),findsOneWidget);
    await tester.tap(find.byTooltip('Attach PDF or image'));expect(attached,1);
    await tester.tap(find.byTooltip('Send message'));expect(sent,1);
    expect(tester.takeException(),isNull);
  });

  testWidgets('inbox uses the dedicated mobile UI instead of the desktop pane', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var created = false;
    await tester.pumpWidget(MaterialApp(home: ChangeNotifierProvider(
      create: (_) => GroupProvider(),
      child: ChatInboxScreen(onCreateGroup: () => created = true),
    )));
    await tester.pump();
    expect(find.text('Spot365'), findsOneWidget);
    expect(find.text('New group'), findsOneWidget);
    expect(find.text('Discover groups'), findsOneWidget);
    expect(find.text('Browse groups to explore listings or open a private inquiry.'), findsNothing);
    await tester.tap(find.text('New group'));
    expect(created, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
