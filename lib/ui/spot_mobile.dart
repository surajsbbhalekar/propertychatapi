import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../model/chat_attachment.dart';
import 'chat_media.dart';

/// A single-column app viewport on every target, including a wide Flutter Web
/// debug window. The separate Next.js frontend owns the desktop workspace.
class SpotAppViewport extends StatelessWidget {
  const SpotAppViewport({super.key, required this.child});
  final Widget child;
  static const maxWidth = 600.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = math.min(constraints.maxWidth, maxWidth);
      if (constraints.maxWidth <= maxWidth) return child;
      final media = MediaQuery.of(context);
      return ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Center(child: SizedBox(
          key: const ValueKey('spot-app-viewport'),
          width: width, height: constraints.maxHeight,
          child: MediaQuery(
            data: media.copyWith(size: Size(width, constraints.maxHeight)),
            child: child,
          ),
        )),
      );
    });
  }
}

/// Spot365's own mobile tab bar; only destinations supported by the app are shown.
class SpotMobileNavigation extends StatelessWidget {
  const SpotMobileNavigation({super.key, required this.selectedIndex, required this.onChanged});
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  static const labels = ['Chats', 'Groups', 'Announcements', 'Profile'];
  static const icons = [Icons.chat_bubble_outline_rounded, Icons.groups_outlined, Icons.campaign_outlined, Icons.person_outline_rounded];
  static const selectedIcons = [Icons.chat_bubble_rounded, Icons.groups_rounded, Icons.campaign_rounded, Icons.person_rounded];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      child: SafeArea(top: false, child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: colors.outlineVariant))),
        child: Row(children: List.generate(labels.length, (index) {
          final active = index == selectedIndex;
          return Expanded(child: Semantics(
            button: true, selected: active, label: labels[index],
            child: InkWell(
              key: ValueKey('mobile-tab-$index'),
              onTap: () => onChanged(index),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 52, height: 32,
                    decoration: BoxDecoration(
                      color: active ? colors.primaryContainer : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(active ? selectedIcons[index] : icons[index],
                      size: 23, color: active ? colors.onPrimaryContainer : colors.onSurfaceVariant)),
                  const SizedBox(height: 3),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(labels[index], style: TextStyle(
                    color: active ? colors.primary : colors.onSurfaceVariant, fontSize: 11,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500))),
                ]),
              ),
            ),
          ));
        })),
      )),
    );
  }
}

String spotThreadTime(BuildContext context, DateTime date) {
  final time = date.toLocal(), now = DateTime.now();
  final day = DateTime(time.year, time.month, time.day);
  final today = DateTime(now.year, now.month, now.day);
  if (day == today) return TimeOfDay.fromDateTime(time).format(context);
  if (day == DateTime(today.year, today.month, today.day - 1)) return 'Yesterday';
  return '${time.day}/${time.month}/${time.year.toString().substring(2)}';
}

class SpotMobileThreadTile extends StatelessWidget {
  const SpotMobileThreadTile({
    super.key, required this.avatar, required this.title, required this.preview, required this.onTap,
    this.contextLabel, this.time, this.unread = 0, this.requests = 0, this.onMore,
  });
  final Widget avatar;
  final String title, preview;
  final String? contextLabel, time;
  final int unread, requests;
  final VoidCallback? onTap, onMore;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final attention = unread > 0 || requests > 0;
    return Material(color: colors.surface, child: InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 12, 12), child: Row(children: [
        avatar,
        const SizedBox(width: 13),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(
            color: colors.onSurface, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(
            color: attention ? colors.onSurface : colors.onSurfaceVariant,
            fontSize: 14, fontWeight: attention ? FontWeight.w600 : FontWeight.w400)),
          if (contextLabel != null && contextLabel!.isNotEmpty) ...[
            const SizedBox(height: 5),
            Row(children: [
              Icon(Icons.apartment_outlined, size: 13, color: colors.primary),
              const SizedBox(width: 4),
              Expanded(child: Text(contextLabel!, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11))),
            ]),
          ],
        ])),
        if (time != null || attention || onMore != null) ...[
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            if (time != null) Text(time!, style: TextStyle(fontSize: 11,
              color: attention ? colors.primary : colors.onSurfaceVariant, fontWeight: attention ? FontWeight.w700 : FontWeight.w400)),
            if (unread > 0) Padding(padding: const EdgeInsets.only(top: 5), child: Badge(
              backgroundColor: colors.primary, textColor: colors.onPrimary,
              label: Text(unread > 99 ? '99+' : '$unread'))),
            if (requests > 0) Padding(padding: const EdgeInsets.only(top: 5), child: Badge(
              backgroundColor: colors.primary, textColor: colors.onPrimary, label: Text('$requests requests'))),
            if (onMore != null) IconButton(
              tooltip: 'Choose property inquiry', visualDensity: VisualDensity.compact,
              onPressed: onMore, icon: const Icon(Icons.expand_more, size: 18)),
          ]),
        ],
      ])),
    ));
  }
}

class SpotChatComposer extends StatelessWidget {
  const SpotChatComposer({super.key, required this.controller, required this.onSend,
    this.onChanged, this.onAddProperty, this.onAttach, this.attachment, this.onRemoveAttachment,
    this.enabled = true, this.sending = false});
  final TextEditingController controller;
  final VoidCallback onSend;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onAddProperty,onAttach,onRemoveAttachment;
  final ChatAttachmentDraft? attachment;
  final bool enabled, sending;

  bool get canSend=>enabled&&!sending&&(controller.text.trim().isNotEmpty||attachment!=null);
  void _submit(){
    final composing=controller.value.composing;
    if(canSend&&(!composing.isValid||composing.isCollapsed))onSend();
  }

  // Desktop/web Enter sends; Shift+Enter explicitly inserts a newline.
  // IME composition must not send uncommitted text.
  void _newline(){
    if(!enabled||sending)return;
    final value=controller.value,selection=value.selection;
    if(value.composing.isValid&&!value.composing.isCollapsed)return;
    final start=selection.isValid?selection.start:value.text.length;
    final end=selection.isValid?selection.end:value.text.length;
    if(value.text.length-(end-start)>=4000)return;
    final text=value.text.replaceRange(start,end,'\n');
    controller.value=TextEditingValue(text:text,selection:TextSelection.collapsed(offset:start+1));
    onChanged?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant))),
      child: Padding(padding: const EdgeInsets.fromLTRB(10, 9, 10, 9), child: Column(
        mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          if(attachment!=null)...[
            ChatAttachmentPreview(draft:attachment!,onRemove:sending?null:onRemoveAttachment),
            const SizedBox(height:8),
          ],
          Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
            Expanded(child: DecoratedBox(
              decoration: BoxDecoration(color: colors.surfaceContainerHighest,borderRadius: BorderRadius.circular(21)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (onAddProperty != null)
                  IconButton(tooltip: 'Add property', onPressed: enabled&&!sending ? onAddProperty : null,
                    icon: Icon(Icons.add_home_outlined, color: colors.primary)),
                if(onAttach!=null)
                  IconButton(tooltip:'Attach PDF or image',onPressed:enabled&&!sending?onAttach:null,
                    icon:Icon(Icons.attach_file,color:colors.primary)),
                Expanded(child:CallbackShortcuts(
                  bindings:{
                    const SingleActivator(LogicalKeyboardKey.enter,includeRepeats:false):_submit,
                    const SingleActivator(LogicalKeyboardKey.numpadEnter,includeRepeats:false):_submit,
                    const SingleActivator(LogicalKeyboardKey.enter,shift:true,includeRepeats:false):_newline,
                    const SingleActivator(LogicalKeyboardKey.numpadEnter,shift:true,includeRepeats:false):_newline,
                  },
                  child:TextField(
                    controller: controller, enabled: enabled, onChanged: onChanged,
                    key: const ValueKey('mobile-message-input'),
                    keyboardType: TextInputType.multiline, textInputAction: TextInputAction.send,
                    onSubmitted:(_)=>_submit(),
                    textCapitalization: TextCapitalization.sentences, maxLength: 4000, minLines: 1, maxLines: 5,
                    decoration: InputDecoration(
                      hintText: attachment==null?'Message':'Add a caption', counterText: '', filled: false,
                      border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    ),
                  ),
                )),
              ]),
            )),
            const SizedBox(width: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, child) => SizedBox(width: 48, height: 48, child: IconButton.filled(
                tooltip: 'Send message',
                onPressed: canSend ? _submit : null,
                style: IconButton.styleFrom(backgroundColor: colors.primary, foregroundColor: colors.onPrimary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                icon: sending ? const SizedBox(width: 19, height: 19, child: CircularProgressIndicator(strokeWidth: 2)) :
                  const Icon(Icons.send_rounded, size: 21),
              )),
            ),
          ]),
        ],
      )),
    );
  }
}

class SpotMessageBubble extends StatelessWidget {
  const SpotMessageBubble({super.key, required this.message, required this.mine, required this.time,
    this.sender, this.deliveryIcon, this.deliveryColor, this.onRetry, this.sending = false,this.media});
  final String message, time;
  final String? sender;
  final bool mine, sending;
  final IconData? deliveryIcon;
  final Color? deliveryColor;
  final VoidCallback? onRetry;
  final Widget? media;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, bounds) => Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: (bounds.maxWidth * .84).clamp(0.0, 480.0).toDouble()),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(13, 9, 12, 7),
          decoration: BoxDecoration(
            color: mine ? colors.primaryContainer : colors.surface,
            border: Border.all(color: mine ? Colors.transparent : colors.outlineVariant),
            borderRadius: BorderRadius.only(topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(mine ? 16 : 5), bottomRight: Radius.circular(mine ? 5 : 16)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
            if (sender != null) Padding(padding: const EdgeInsets.only(bottom: 4),
              child: Text(sender!, style: TextStyle(color: colors.primary, fontWeight: FontWeight.w700, fontSize: 12))),
            if(media!=null)media!,
            if(message.isNotEmpty)SelectableText(message, style: TextStyle(color: colors.onSurface, fontSize: 15, height: 1.35)),
            if (time.isNotEmpty || sending || deliveryIcon != null) Padding(padding: const EdgeInsets.only(top: 5),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(sending ? 'Sending…' : time, style: TextStyle(fontSize: 10, color: colors.onSurfaceVariant)),
                if (deliveryIcon != null) Padding(padding: const EdgeInsets.only(left: 4),
                  child: Icon(deliveryIcon, size: 15, color: deliveryColor ?? colors.onSurfaceVariant)),
              ])),
            if (onRetry != null) TextButton.icon(onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 15), label: const Text('Retry')),
          ]),
        ),
      ),
    ));
  }
}

class SpotConversationDate extends StatelessWidget {
  const SpotConversationDate({super.key, required this.date});
  final DateTime date;
  static bool sameDay(DateTime? a, DateTime? b) {
    if (a == null || b == null) return false;
    final left = a.toLocal(), right = b.toLocal();
    return left.year == right.year && left.month == right.month && left.day == right.day;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final local = date.toLocal(), now = DateTime.now();
    final label = sameDay(local, now) ? 'Today' :
      sameDay(local, DateTime(now.year, now.month, now.day - 1)) ? 'Yesterday' :
        MaterialLocalizations.of(context).formatShortDate(local);
    return Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 9),
      child: DecoratedBox(
        decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(8)),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: colors.onSurfaceVariant))),
      ),
    ));
  }
}
