import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/order_status.dart';
import '../core/utils/ui.dart';
import '../models/notification.dart';
import '../providers/notification_provider.dart';
import '../widgets/motion/staggered_entrance.dart';
import '../widgets/status/state_views.dart';
import '../widgets/status/status_badge.dart';

/// Halaman daftar notifikasi in-app sesuai PRD Second Section 4.4.
///
/// - Tampilkan daftar notifikasi dengan kartu rounded dan StatusBadge jenis.
/// - Tandai sebagai dibaca saat ditekan; sinkronisasi ke server saat online.
/// - Sediakan loading, empty, error, retry, dan indikator offline.
class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key});

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<NotificationProvider>().loadIfStale();
    });
  }

  Future<void> _onRefresh() async {
    final error = await context.read<NotificationProvider>().loadNotifications();
    if (!mounted) return;
    if (error != null) showAppSnack(context, error, error: true);
  }

  Future<void> _markAsRead(NotificationItem item) async {
    if (item.isRead) return;
    final error = await context.read<NotificationProvider>().markAsRead(item.id);
    if (!mounted) return;
    if (error != null) showAppSnack(context, error, error: true);
  }

  Future<void> _markAllAsRead() async {
    final error = await context.read<NotificationProvider>().markAllAsRead();
    if (!mounted) return;
    if (error != null) showAppSnack(context, error, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final notif = context.watch<NotificationProvider>();
    final p = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        automaticallyImplyLeading: true,
        actions: [
          if (notif.hasLoaded && notif.unreadCount > 0)
            TextButton(
              onPressed: (notif.isLoading || notif.isMarkingAll)
                  ? null
                  : _markAllAsRead,
              child: const Text('Tandai Semua Dibaca'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        color: p.brand,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (notif.isLoading && !notif.hasLoaded)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: LoadingView(message: 'Memuat notifikasi...'),
                ),
              ),
            if (notif.hasLoaded && notif.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: EmptyView(
                    icon: Icons.notifications_none_rounded,
                    title: 'Belum ada notifikasi',
                    message: 'Notifikasi akan muncul di sini.',
                    scrollable: false,
                  ),
                ),
              ),
            if (notif.hasLoaded && notif.items.isNotEmpty)
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final item = notif.items[index];
                    return StaggeredEntrance(
                      index: index,
                      playKey: 'notif-${item.id}',
                      child: _NotificationCard(
                        item: item,
                        onTap: () => _markAsRead(item),
                      ),
                    );
                  },
                  childCount: notif.items.length,
                ),
              ),
            if (notif.errorMessage != null && notif.items.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: ErrorView(
                    message: notif.errorMessage!,
                    onRetry: _onRefresh,
                    scrollable: false,
                  ),
                ),
              ),
            if (notif.isOffline && notif.items.isNotEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: OfflineIndicator(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Indikator mode offline pada halaman notifikasi.
class OfflineIndicator extends StatelessWidget {
  const OfflineIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: p.warningSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_rounded, size: 16, color: p.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Mode offline — menampilkan notifikasi tersimpan terakhir',
              style: text.bodySmall?.copyWith(color: p.warning),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu satu notifikasi dengan StatusBadge jenis dan aksi tandai dibaca.
class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.item,
    required this.onTap,
  });

  final NotificationItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SpringPressCard(
      item: item,
      onTap: onTap,
    );
  }
}

/// Kartu notifikasi yang dapat ditekan untuk menandai sebagai dibaca.
class SpringPressCard extends StatelessWidget {
  const SpringPressCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  final NotificationItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Material(
        color: p.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Color(item.typeColor).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _iconForType(item.type),
                    size: 20,
                    color: Color(item.typeColor),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: item.isRead ? p.textSecondary : p.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          StatusBadge(
                            label: item.typeLabel,
                            tone: _toneForType(item.type),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        item.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium?.copyWith(
                          color: p.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Text(
                            item.timeAgo,
                            style: text.bodySmall?.copyWith(
                              color: p.textMuted,
                            ),
                          ),
                          if (!item.isRead) ...[
                            const Spacer(),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: p.brand,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (!item.isRead)
                  Icon(
                    Icons.circle,
                    size: 10,
                    color: p.brand,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'order':
        return Icons.receipt_long_rounded;
      case 'payment':
        return Icons.payment_rounded;
      case 'promo':
        return Icons.local_offer_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  StatusTone _toneForType(String type) {
    switch (type) {
      case 'order':
        return StatusTone.success;
      case 'payment':
        return StatusTone.warning;
      case 'promo':
        return StatusTone.info;
      default:
        return StatusTone.neutral;
    }
  }
}
