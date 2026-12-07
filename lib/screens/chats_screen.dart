import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/conversation.dart';
import '../models/report.dart';
import '../providers/chat_provider.dart';
import '../providers/reports_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/empty_state.dart';
import '../widgets/report_photo.dart';

/// Frame 16 - Chats (F4). Active chats and chats about items that were
/// already returned, with unread counts that update live.
class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  /// "10:42 AM" today, "Yesterday", "Mon" this week, then "Nov 3".
  static String when(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = today.difference(DateTime(d.year, d.month, d.day)).inDays;
    if (days == 0) return DateFormat('h:mm a').format(d);
    if (days == 1) return 'Yesterday';
    if (days < 7) return DateFormat('EEE').format(d);
    return DateFormat('MMM d').format(d);
  }

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  bool _showResolved = false;

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();
    final reports = context.watch<ReportsProvider>();
    final colors = AppColors.of(context);

    bool resolved(Conversation c) =>
        reports.byId(c.reportId)?.status == ReportStatus.recovered;
    final active = chat.conversations.where((c) => !resolved(c)).toList();
    final done = chat.conversations.where(resolved).toList();
    final shown = _showResolved ? done : active;

    Widget body;
    if (chat.isLoading && chat.conversations.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.only(top: 80),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (chat.error != null && chat.conversations.isEmpty) {
      body = SizedBox(
        height: 360,
        child: EmptyState(
          icon: Icons.cloud_off,
          message: chat.error!,
          actionLabel: 'Retry',
          onAction: chat.loadConversations,
        ),
      );
    } else if (shown.isEmpty) {
      body = SizedBox(
        height: 360,
        child: EmptyState(
          icon: _showResolved ? Icons.task_alt : Icons.chat_bubble_outline,
          message: _showResolved
              ? 'Chats about returned items show here'
              : 'No chats yet. Open a report and tap Message.',
          actionLabel: _showResolved ? null : 'Browse reports',
          onAction: _showResolved ? null : () => context.go('/home'),
        ),
      );
    } else {
      body = Column(
        children: [
          if (!_showResolved) const _SafetyTip(),
          for (final c in shown)
            _ChatTile(
              conversation: c,
              name: chat.otherName(c),
              report: reports.byId(c.reportId),
              unread: chat.unreadIn(c.id),
              onTap: () => context.push('/chats/${c.id}'),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chats'),
        centerTitle: false,
        titleTextStyle: Theme.of(context).textTheme.headlineMedium,
        toolbarHeight: 64,
      ),
      body: RefreshIndicator(
        onRefresh: chat.loadConversations,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: false,
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: Text('Active (${active.length})'),
                ),
                ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.task_alt, size: 18),
                  label: Text('Resolved (${done.length})'),
                ),
              ],
              selected: {_showResolved},
              onSelectionChanged: (s) =>
                  setState(() => _showResolved = s.first),
            ),
            const SizedBox(height: 12),
            if (chat.error != null && chat.conversations.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Could not refresh. Showing your last chats.',
                  style: TextStyle(color: colors.textError),
                ),
              ),
            body,
          ],
        ),
      ),
    );
  }
}

class _SafetyTip extends StatelessWidget {
  const _SafetyTip();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.brandSubtle,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.brand.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: colors.textBrand),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Meet in public places', style: text.titleMedium),
                const SizedBox(height: 2),
                Text(
                  'Hand items over at a campus desk or a busy hall.',
                  style: text.bodyMedium?.copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({
    required this.conversation,
    required this.name,
    required this.report,
    required this.unread,
    required this.onTap,
  });

  final Conversation conversation;
  final String name;
  final Report? report;
  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final hasUnread = unread > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ChatAvatar(name: name, photoUrl: report?.photoUrl),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleMedium),
                          ),
                          Text(
                            ChatsScreen.when(conversation.lastMessageAt),
                            style: text.labelSmall?.copyWith(
                              color: hasUnread
                                  ? colors.textBrand
                                  : colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'About: ${report?.title ?? 'a report'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall
                            ?.copyWith(color: colors.textSecondary),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              conversation.lastMessage.isEmpty
                                  ? 'No messages yet'
                                  : conversation.lastMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium?.copyWith(
                                color: conversation.lastMessage.isEmpty
                                    ? colors.textTertiary
                                    : colors.textPrimary,
                              ),
                            ),
                          ),
                          if (hasUnread) ...[
                            const SizedBox(width: 8),
                            Badge(
                              label: Text('$unread'),
                              backgroundColor: colors.brand,
                              textColor: colors.onBrand,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Initials in a circle, with the report photo as a small badge.
class ChatAvatar extends StatelessWidget {
  const ChatAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.radius = 26,
    this.showPhoto = true,
  });

  final String name;
  final String? photoUrl;
  final double radius;
  final bool showPhoto;

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'))
      ..removeWhere((p) => p.isEmpty);
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final second = parts.length > 1 ? parts[1][0] : '';
    return (first + second).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final tones = [
      (colors.accentSubtle, colors.textAccent),
      (colors.lostSubtle, colors.textLost),
      (colors.brandSubtle, colors.textBrand),
      (colors.foundSubtle, colors.textFound),
    ];
    final tone = tones[name.hashCode.abs() % tones.length];
    final size = radius * 2;
    return SizedBox(
      width: size + 4,
      height: size + 4,
      child: Stack(
        children: [
          CircleAvatar(
            radius: radius,
            backgroundColor: tone.$1,
            child: Text(
              initials(name),
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: tone.$2, fontWeight: FontWeight.w600),
            ),
          ),
          if (showPhoto)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ReportPhoto(
                  url: photoUrl,
                  width: radius * 0.85,
                  height: radius * 0.85,
                  radius: 6,
                  iconSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
