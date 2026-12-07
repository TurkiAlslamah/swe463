import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/message.dart';
import '../models/report.dart';
import '../providers/chat_provider.dart';
import '../providers/reports_provider.dart';
import '../services/chat_service.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import '../widgets/empty_state.dart';
import '../widgets/report_photo.dart';
import 'chats_screen.dart';

/// Frame 17 - one chat (F4), with its report pinned at the top.
/// New messages from the other person arrive live through Realtime.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.conversationId});

  final String conversationId;

  static const List<String> quickReplies = [
    'On my way!',
    'Can you send a photo?',
    'Thanks!',
  ];

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  late final ChatProvider _chat;

  @override
  void initState() {
    super.initState();
    _chat = context.read<ChatProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _chat.open(widget.conversationId);
    });
  }

  @override
  void dispose() {
    _chat.close(widget.conversationId);
    _input.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final wasTyped = text == _input.text;
    if (wasTyped) _input.clear();
    try {
      await _chat.send(widget.conversationId, text);
    } catch (e) {
      // Give the text back so nothing is lost.
      if (wasTyped && mounted && _input.text.isEmpty) _input.text = text;
      messenger.showSnackBar(SnackBar(
        content: Text('Message not sent. ${ChatService.describe(e)}'),
      ));
    }
  }

  Future<void> _markRecovered(Report report) async {
    final reports = context.read<ReportsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Mark as recovered?'),
        content: const Text(
            'Everyone will see that this item went back to its owner.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Mark recovered'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await reports.markRecovered(report.id);
      messenger
          .showSnackBar(const SnackBar(content: Text('Marked as recovered')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text('Could not update. ${ReportService.describe(e)}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();
    final conversation = chat.byId(widget.conversationId);
    final report = conversation == null
        ? null
        : context.watch<ReportsProvider>().byId(conversation.reportId);
    final messages = chat.messagesFor(widget.conversationId);
    final loadError = chat.messageErrorFor(widget.conversationId);
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final name = conversation == null ? 'Chat' : chat.otherName(conversation);
    final firstName = name.split(' ').first;
    final isOwner = report != null && report.ownerId == chat.myId;

    if (conversation == null && !chat.isLoading && messages == null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.chat_bubble_outline,
          message: chat.error ?? 'Chat not found',
          actionLabel: 'Back to chats',
          onAction: () => context.go('/chats'),
        ),
      );
    }

    Widget list;
    if (messages == null) {
      list = loadError != null
          ? EmptyState(
              icon: Icons.cloud_off,
              message: loadError,
              actionLabel: 'Retry',
              onAction: () => chat.loadMessages(widget.conversationId),
            )
          : const Center(child: CircularProgressIndicator());
    } else {
      list = ListView(
        reverse: true,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        children: _buildItems(context, chat, messages).reversed.toList(),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            ChatAvatar(name: name, radius: 20, showPhoto: false),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium),
                  Text('KFUPM student',
                      style: text.bodySmall
                          ?.copyWith(color: colors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (report != null)
            _ReportBanner(
              report: report,
              isOwner: isOwner,
              onOpen: () => context.push('/reports/${report.id}'),
              onMarkRecovered: () => _markRecovered(report),
            ),
          Expanded(child: list),
          _Composer(
            controller: _input,
            hint: 'Message $firstName…',
            onSend: _send,
          ),
        ],
      ),
    );
  }

  List<Widget> _buildItems(
      BuildContext context, ChatProvider chat, List<Message> messages) {
    final items = <Widget>[const _SafetyChip()];
    if (messages.isEmpty) {
      items.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          'Say hello and agree on a place to meet.',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: AppColors.of(context).textSecondary),
        ),
      ));
    }
    DateTime? lastDay;
    for (final m in messages) {
      final day = DateTime(m.sentAt.year, m.sentAt.month, m.sentAt.day);
      if (day != lastDay) {
        items.add(_DayChip(day: day));
        lastDay = day;
      }
      items.add(_Bubble(
        message: m,
        mine: chat.isMine(m),
        pending: chat.isPending(m),
      ));
    }
    return items;
  }
}

class _ReportBanner extends StatelessWidget {
  const _ReportBanner({
    required this.report,
    required this.isOwner,
    required this.onOpen,
    required this.onMarkRecovered,
  });

  final Report report;
  final bool isOwner;
  final VoidCallback onOpen;
  final VoidCallback onMarkRecovered;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final found = report.type == ReportType.found;
    final recovered = report.status == ReportStatus.recovered;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Material(
        color: colors.surface,
        elevation: 1,
        shadowColor: colors.textPrimary.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ReportPhoto(
                  url: report.photoUrl,
                  width: 52,
                  height: 52,
                  radius: 12,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(report.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          _Tag(
                            label: recovered
                                ? 'Recovered'
                                : (found ? 'Found' : 'Lost'),
                            color: recovered
                                ? colors.textSecondary
                                : (found ? colors.textFound : colors.textLost),
                            background: recovered
                                ? colors.surfaceMuted
                                : (found
                                    ? colors.foundSubtle
                                    : colors.lostSubtle),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              ReportService.buildingLabel(report.buildingId),
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall
                                  ?.copyWith(color: colors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (isOwner && !recovered)
                  FilledButton.tonalIcon(
                    onPressed: onMarkRecovered,
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Returned'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  )
                else
                  Icon(Icons.chevron_right, color: colors.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 7, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: color)),
        ],
      ),
    );
  }
}

class _SafetyChip extends StatelessWidget {
  const _SafetyChip();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: colors.brandSubtle,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shield_outlined, size: 16, color: colors.textBrand),
            const SizedBox(width: 6),
            Text('Meet in a public place on campus',
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: colors.textBrand)),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    final label = diff == 0
        ? 'Today'
        : diff == 1
            ? 'Yesterday'
            : DateFormat('EEE, MMM d').format(day);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 10, bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: colors.surfaceMuted,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(label,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: colors.textSecondary)),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.mine,
    required this.pending,
  });

  final Message message;
  final bool mine;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final fg = mine ? colors.onBrand : colors.textPrimary;
    final time = DateFormat('h:mm a').format(message.sentAt);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.72,
        ),
        decoration: BoxDecoration(
          color: mine ? colors.brand : colors.surface,
          border: mine ? null : Border.all(color: colors.border),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 6),
            bottomRight: Radius.circular(mine ? 6 : 18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message.text, style: text.bodyLarge?.copyWith(color: fg)),
            const SizedBox(height: 2),
            Text(
              pending ? 'Sending…' : time,
              style:
                  text.labelSmall?.copyWith(color: fg.withValues(alpha: 0.75)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.hint,
    required this.onSend,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: colors.canvas,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final reply in ChatScreen.quickReplies)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(reply),
                        onPressed: () => onSend(reply),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.send,
                      onSubmitted: onSend,
                      decoration: InputDecoration(
                        hintText: hint,
                        counterText: '',
                        filled: true,
                        fillColor: colors.surfaceMuted,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    tooltip: 'Send',
                    onPressed: () => onSend(controller.text),
                    icon: const Icon(Icons.send_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: colors.brand,
                      foregroundColor: colors.onBrand,
                      minimumSize: const Size(48, 48),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
