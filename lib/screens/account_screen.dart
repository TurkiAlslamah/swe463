import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/report.dart';
import '../providers/auth_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/reports_provider.dart';
import '../providers/saved_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/empty_state.dart';
import '../widgets/report_card.dart';
import '../widgets/report_list_skeleton.dart';
import '../widgets/status_chip.dart';
import 'chats_screen.dart';

/// Frame 18 - My Account: profile, counts, saved reports, own reports with
/// their status, and sign out. Features F5 and F8.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  Future<void> _confirmSignOut(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
            'You will need your KFUPM email and password to sign in again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    // The router goes back to Sign In by itself after sign-out.
    if (ok == true) auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final reports = context.watch<ReportsProvider>();
    final savedCount = context.watch<SavedProvider>().ids.length;
    final unread = context.watch<NotificationsProvider>().unreadCount;
    final text = Theme.of(context).textTheme;

    final mine = reports.mine;
    final recovered =
        mine.where((r) => r.status == ReportStatus.recovered).length;
    final active = mine.length - recovered;
    // A found report marked recovered = an item this user handed back.
    final helped = mine
        .where((r) =>
            r.type == ReportType.found && r.status == ReportStatus.recovered)
        .length;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: reports.loadReports,
          // Start the spinner below the status bar.
          edgeOffset: MediaQuery.paddingOf(context).top,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _ProfileHeader(
                user: user,
                stats: _StatsCard(
                  reports: mine.length,
                  saved: savedCount,
                  recovered: recovered,
                  helped: helped,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: _MenuCard(
                  children: [
                    _MenuRow(
                      icon: Icons.bookmark_border,
                      title: 'Saved reports',
                      subtitle: savedCount == 0
                          ? 'Nothing saved yet'
                          : '$savedCount saved',
                      onTap: () => context.push('/saved'),
                    ),
                    const Divider(indent: 72),
                    _MenuRow(
                      icon: Icons.notifications_none,
                      title: 'Notifications',
                      subtitle: unread == 0
                          ? 'Smart matches for your lost items'
                          : '$unread new',
                      badge: unread,
                      onTap: () => context.push('/notifications'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                child: Row(
                  children: [
                    Expanded(child: Text('My reports', style: text.titleLarge)),
                    if (mine.isNotEmpty)
                      Text('$active active · $recovered recovered',
                          style: text.bodySmall),
                  ],
                ),
              ),
              if (reports.isOffline)
                _OfflineNote(
                  savedAt: reports.lastUpdated,
                  onRetry: reports.loadReports,
                ),
              ..._myReports(context, reports, mine),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: _MenuCard(
                  children: [
                    _MenuRow(
                      icon: Icons.logout,
                      title: 'Sign out',
                      danger: true,
                      onTap: () => _confirmSignOut(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The "My reports" list, or its loading, error or empty state.
  List<Widget> _myReports(
      BuildContext context, ReportsProvider reports, List<Report> mine) {
    if (reports.isLoading && reports.reports.isEmpty) {
      return const [SizedBox(height: 240, child: ReportListSkeleton(count: 3))];
    }
    if (reports.error != null) {
      // error is only set when there is nothing saved to show.
      return [
        EmptyState(
          icon: Icons.cloud_off,
          message: reports.error!,
          actionLabel: 'Retry',
          onAction: reports.loadReports,
        ),
      ];
    }
    if (mine.isEmpty) {
      return [
        EmptyState(
          icon: Icons.post_add,
          message: 'You have not posted any reports yet',
          actionLabel: 'Post a report',
          onAction: () => context.go('/report'),
        ),
      ];
    }
    return [
      for (final r in mine)
        ReportCard(
          report: r,
          showType: true,
          trailing: StatusChip(status: r.status),
          onTap: () => context.push('/reports/${r.id}'),
        ),
    ];
  }
}

/// Clay header with the user's initials, name and email. The stats card
/// sits half on the clay: the clay stops 48 px above the bottom.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user, required this.stats});

  final AppUser? user;
  final Widget stats;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final top = MediaQuery.paddingOf(context).top;
    final name = user?.name ?? '';
    final email = user?.email ?? '';

    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: 48,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.brand,
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(36)),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, top + 20, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('Account',
                    style:
                        text.headlineMedium?.copyWith(color: colors.onBrand)),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.onBrand.withValues(alpha: 0.35),
                      ),
                      child: CircleAvatar(
                        radius: 34,
                        backgroundColor: colors.brandSubtle,
                        child: Text(
                          ChatAvatar.initials(name),
                          style: text.titleLarge
                              ?.copyWith(color: colors.textBrand),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleLarge
                                ?.copyWith(color: colors.onBrand),
                          ),
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyMedium?.copyWith(
                                color: colors.onBrand.withValues(alpha: 0.85)),
                          ),
                          if (AuthProvider.isKfupmEmail(email)) ...[
                            const SizedBox(height: 6),
                            const _VerifiedPill(),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              stats,
            ],
          ),
        ),
      ],
    );
  }
}

/// "KFUPM verified": only @kfupm.edu.sa emails can make an account.
class _VerifiedPill extends StatelessWidget {
  const _VerifiedPill();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colors.onBrand.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_user_outlined, size: 14, color: colors.onBrand),
          const SizedBox(width: 6),
          Text(
            'KFUPM verified',
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: colors.onBrand),
          ),
        ],
      ),
    );
  }
}

/// Three counts (reports, saved, recovered) and a thank-you line when the
/// user has handed found items back.
class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.reports,
    required this.saved,
    required this.recovered,
    required this.helped,
  });

  final int reports;
  final int saved;
  final int recovered;
  final int helped;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              _Stat(
                  value: reports, label: 'Reports', color: colors.textPrimary),
              _Stat(value: saved, label: 'Saved', color: colors.textBrand),
              _Stat(
                  value: recovered,
                  label: 'Recovered',
                  color: colors.textAccent),
            ],
          ),
          if (helped > 0) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.accentSubtle,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.join_inner, size: 20, color: colors.textAccent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'You helped $helped '
                      '${helped == 1 ? 'person' : 'people'} '
                      'get their things back.',
                      style:
                          text.bodyMedium?.copyWith(color: colors.textAccent),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One count in the stats card.
class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color});

  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text('$value', style: text.headlineMedium?.copyWith(color: color)),
          const SizedBox(height: 2),
          Text(label, style: text.bodySmall),
        ],
      ),
    );
  }
}

/// White rounded card that holds menu rows.
class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

/// A tappable row: icon in a soft square, title, subtitle, arrow.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.badge = 0,
    this.danger = false,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;

  /// Number shown in a small badge next to the arrow (hidden when 0).
  final int badge;

  /// Red style, used for Sign out.
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final tint = danger ? colors.errorSubtle : colors.brandSubtle;
    final ink = danger ? colors.textError : colors.textBrand;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 22, color: ink),
      ),
      title: Text(
        title,
        style: text.titleMedium?.copyWith(color: danger ? ink : null),
      ),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: danger
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (badge > 0)
                  Badge(
                    label: Text('$badge'),
                    backgroundColor: colors.brand,
                    textColor: colors.onBrand,
                  ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, color: colors.textSecondary),
              ],
            ),
    );
  }
}

/// Shown when the server could not be reached: the list is the copy that
/// was saved on the phone at [savedAt].
class _OfflineNote extends StatelessWidget {
  const _OfflineNote({required this.savedAt, required this.onRetry});

  final DateTime? savedAt;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final when = savedAt;
    final message = when == null
        ? 'You are offline. Showing reports saved on this phone.'
        : 'You are offline. Showing reports saved '
            '${DateFormat('MMM d, h:mm a').format(when)}.';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: colors.accentSubtle,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off, size: 20, color: colors.textAccent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: colors.textAccent),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
