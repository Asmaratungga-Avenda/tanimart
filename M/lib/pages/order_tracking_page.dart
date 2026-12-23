import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/formatters.dart';
import '../services/api_service.dart';
import '../widgets/app/app_card.dart';
import '../widgets/status/state_views.dart';

class OrderTrackingPage extends StatefulWidget {
  const OrderTrackingPage({super.key, required this.orderId});

  final int orderId;

  @override
  State<OrderTrackingPage> createState() => _OrderTrackingPageState();
}

class _OrderTrackingPageState extends State<OrderTrackingPage> {
  Future<Map<String, dynamic>>? _future;

  @override
  void initState() {
    super.initState();
    _future = ApiService.getOrderTracking(widget.orderId);
  }

  Future<void> _reload() async {
    setState(() {
      _future = ApiService.getOrderTracking(widget.orderId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Lacak Pesanan')),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LoadingView();
            }
            if (snapshot.hasError) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  ErrorView(
                    message: snapshot.error.toString(),
                    onRetry: _reload,
                  ),
                ],
              );
            }

            final data = snapshot.data ?? const <String, dynamic>{};
            final tracking = data['tracking'] is Map
                ? Map<String, dynamic>.from(data['tracking'] as Map)
                : <String, dynamic>{};
            final steps = data['steps'] is List
                ? (data['steps'] as List)
                      .whereType<Map>()
                      .map((item) => Map<String, dynamic>.from(item))
                      .toList()
                : <Map<String, dynamic>>[];
            final trackingNumber =
                tracking['tracking_number']?.toString().trim() ?? '';

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${tracking['order_number'] ?? '#${widget.orderId}'}',
                        style: text.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tracking['latest_status_label']?.toString() ?? '-',
                        style: text.bodyMedium?.copyWith(
                          color: p.brandText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _TrackingLine(
                        'Kurir',
                        tracking['courier_name']?.toString() ?? '-',
                      ),
                      _TrackingLine(
                        'Alamat',
                        tracking['destination']?.toString() ?? '-',
                      ),
                      _TrackingLine(
                        'Tanggal pesanan',
                        formatDateTime(tracking['order_date']?.toString()),
                      ),
                      if (trackingNumber.isNotEmpty)
                        Row(
                          children: [
                            Expanded(
                              child: _TrackingLine(
                                'Nomor resi',
                                trackingNumber,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Salin nomor resi',
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                await Clipboard.setData(
                                  ClipboardData(text: trackingNumber),
                                );
                                if (!mounted) return;
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Nomor resi berhasil disalin.',
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.copy_rounded),
                            ),
                          ],
                        )
                      else
                        _TrackingLine('Nomor resi', 'Belum tersedia'),
                      if ((tracking['tracking_note']?.toString() ?? '')
                          .isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          tracking['tracking_note'].toString(),
                          style: text.bodySmall?.copyWith(color: p.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Perjalanan Pesanan', style: text.titleMedium),
                      const SizedBox(height: 16),
                      if (steps.isEmpty)
                        Padding(
                          key: const Key('tracking-empty-steps'),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.history_toggle_off_rounded,
                                size: 22,
                                color: p.textMuted,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Belum ada riwayat perjalanan untuk pesanan ini. Riwayat akan muncul setelah status pesanan diperbarui oleh penjual atau admin.',
                                  style: text.bodySmall?.copyWith(
                                    color: p.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        for (var i = 0; i < steps.length; i++)
                          _TrackingStep(
                            step: steps[i],
                            isLast: i == steps.length - 1,
                          ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TrackingLine extends StatelessWidget {
  const _TrackingLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: text.bodySmall?.copyWith(color: p.textMuted),
            ),
          ),
          Expanded(child: Text(value, style: text.bodySmall)),
        ],
      ),
    );
  }
}

class _TrackingStep extends StatelessWidget {
  const _TrackingStep({required this.step, required this.isLast});

  final Map<String, dynamic> step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final status = step['status']?.toString() ?? 'upcoming';
    final occurredAt = step['occurred_at']?.toString();
    final active = status == 'active';
    final done = status == 'done';
    final color = active
        ? p.brandText
        : done
        ? p.brandText
        : p.textMuted;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: active || done ? p.brandText : p.brandSoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: active || done ? p.brandText : p.border,
                    ),
                  ),
                  child: Icon(
                    done
                        ? Icons.check_rounded
                        : active
                        ? Icons.radio_button_checked_rounded
                        : Icons.circle_outlined,
                    size: 12,
                    color: active || done ? p.onBrand : p.textMuted,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: done ? p.brandText : p.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step['title']?.toString() ?? '-',
                    style: text.titleSmall?.copyWith(
                      color: color,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                  if ((step['description']?.toString() ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        step['description'].toString(),
                        style: text.bodySmall?.copyWith(color: p.textSecondary),
                      ),
                    ),
                  if (occurredAt != null && occurredAt.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        formatDateTime(occurredAt),
                        style: text.labelSmall?.copyWith(color: p.textMuted),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
