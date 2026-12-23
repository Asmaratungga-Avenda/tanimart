import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_route.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/formatters.dart';
import '../core/utils/order_status.dart';
import '../core/utils/ui.dart';
import '../helpers/product_asset_helper.dart';
import '../models/order.dart';
import '../models/order_documentation.dart';
import '../models/payment_transaction.dart';
import '../models/photo_upload.dart';
import '../models/product_rating.dart';
import '../providers/navigation_provider.dart';
import '../providers/order_provider.dart';
import '../providers/payment_provider.dart';
import '../providers/product_provider.dart';
import '../services/api_service.dart';
import '../services/photo_service.dart';
import '../widgets/app/app_button.dart';
import '../widgets/app/app_card.dart';
import '../widgets/delivery_tracking_panel.dart';
import '../widgets/motion/staggered_entrance.dart';
import '../widgets/order_documentation_image.dart';
import '../widgets/payment/payment_history_tile.dart';
import '../widgets/photo_feedback.dart';
import '../widgets/product/product_rating_sheet.dart';
import '../widgets/status/inline_banner.dart';
import '../widgets/status/state_views.dart';
import '../widgets/status/status_badge.dart';
import 'bank_selection_page.dart';
import 'payment_instruction_page.dart';
import 'order_tracking_page.dart';

typedef _CancellationSelection = ({String code, String? other});

/// Rincian pesanan: status, pengiriman, produk, dokumentasi, pembayaran, dan aksi pelanggan.
class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({
    super.key,
    required this.orderId,
    this.initialOrder,
    this.photoSelector,
    this.documentationLoader,
  });

  static const Duration statusRefreshInterval = Duration(seconds: 15);

  final int orderId;
  final OrderModel? initialOrder;
  final PhotoSelector? photoSelector;
  final DocumentationFileLoader? documentationLoader;

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  final Map<int, ProductRating> _myRatings = {};
  final Set<int> _loadedRatingProductIds = {};
  OrderProvider? _orders;
  Timer? _orderStatusTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      if (mounted) {
        context.read<PaymentProvider>().loadPayment(widget.orderId);
        if (widget.initialOrder != null) {
          _loadRatingsFor(widget.initialOrder!);
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.read<OrderProvider>();
    if (identical(provider, _orders)) return;
    _orders?.removeListener(_onOrderProviderChanged);
    _orders = provider;
    provider.addListener(_onOrderProviderChanged);
    _syncOrderStatusPolling();
  }

  @override
  void dispose() {
    _stopOrderStatusPolling();
    _orders?.removeListener(_onOrderProviderChanged);
    super.dispose();
  }

  void _onOrderProviderChanged() => _syncOrderStatusPolling();

  bool _shouldPollOrderStatus(String status) => const {
    OrderStatus.waitingPayment,
    OrderStatus.waitingConfirmation,
    OrderStatus.paid,
    OrderStatus.processing,
  }.contains(OrderStatus.normalize(status));

  void _syncOrderStatusPolling() {
    final order = _orders?.detail(widget.orderId) ?? widget.initialOrder;
    if (order == null || !_shouldPollOrderStatus(order.status)) {
      _stopOrderStatusPolling();
      return;
    }
    _orderStatusTimer ??= Timer.periodic(
      OrderDetailPage.statusRefreshInterval,
      (_) => _refreshOrderStatus(),
    );
  }

  void _refreshOrderStatus() {
    final orders = _orders;
    if (!mounted || orders == null) return;
    final order = orders.detail(widget.orderId) ?? widget.initialOrder;
    if (order == null || !_shouldPollOrderStatus(order.status)) {
      _stopOrderStatusPolling();
      return;
    }
    if (orders.isLoadingDetail(widget.orderId)) return;
    unawaited(orders.loadDetail(widget.orderId));
  }

  void _stopOrderStatusPolling() {
    _orderStatusTimer?.cancel();
    _orderStatusTimer = null;
  }

  Future<void> _load() async {
    final orders = context.read<OrderProvider>();
    await Future.wait([
      orders.loadDetail(widget.orderId),
      orders.loadDocumentations(widget.orderId),
    ]);
    if (!mounted) return;
    final order = orders.detail(widget.orderId) ?? widget.initialOrder;
    if (order != null) {
      await _loadRatingsFor(order, force: true);
    }
  }

  void _refreshOrderAfterTracking(String status) {
    final order =
        context.read<OrderProvider>().detail(widget.orderId) ??
        widget.initialOrder;
    if (order != null && OrderStatus.normalize(order.status) != status) {
      unawaited(context.read<OrderProvider>().loadDetail(widget.orderId));
    }
  }

  Future<void> _addDocumentation(OrderModel order) async {
    final provider = context.read<OrderProvider>();
    if (provider.isUploadingDocumentations(order.id) ||
        provider.isLoadingDocumentations(order.id)) {
      return;
    }
    final existing = provider.documentations(order.id);
    final remaining = OrderDocumentation.maxPerOrder - existing.length;
    if (remaining <= 0) {
      showAppSnack(
        context,
        'Batas maksimal ${OrderDocumentation.maxPerOrder} foto dokumentasi telah tercapai.',
      );
      return;
    }
    final selector = widget.photoSelector ?? context.read<PhotoSelector>();
    final source = await showPhotoSourceSheet(
      context,
      title: remaining == 1
          ? 'Tambah Foto Dokumentasi'
          : 'Tambah Foto Dokumentasi (maks. $remaining)',
    );
    if (!mounted || source == null) return;

    List<PhotoUpload> photos;
    try {
      photos = await selector.pickAndPrepare(source, limit: remaining);
    } on PhotoException catch (error) {
      if (mounted) await showPhotoException(context, error);
      return;
    } catch (_) {
      if (mounted) {
        await showPhotoException(
          context,
          const PhotoException(
            PhotoErrorKind.unknown,
            'Foto dokumentasi belum dapat dipilih. Silakan coba lagi.',
          ),
        );
      }
      return;
    }
    if (!mounted || photos.isEmpty) return;

    final selected = photos.length > remaining
        ? photos.sublist(0, remaining)
        : photos;
    final confirmed = await showPhotoPreviewDialog(
      context,
      photos: selected,
      title: selected.length == 1
          ? 'Pratinjau Dokumentasi'
          : 'Pratinjau ${selected.length} Foto',
      confirmLabel: selected.length == 1
          ? 'Unggah Foto'
          : 'Unggah ${selected.length} Foto',
    );
    if (!mounted || !confirmed) return;

    final error = await provider.uploadDocumentations(order.id, selected);
    if (!mounted) return;
    if (error != null) {
      showAppSnack(context, error, error: true);
    } else {
      showAppSnack(
        context,
        '${selected.length} foto dokumentasi berhasil diunggah.',
      );
    }
  }

  void _openDocumentationViewer(OrderDocumentation documentation) {
    Navigator.of(context).push(
      AppRoute<void>(
        builder: (_) => OrderDocumentationViewerPage(
          orderId: widget.orderId,
          documentation: documentation,
          loader: widget.documentationLoader,
        ),
      ),
    );
  }

  bool _canRateOrder(OrderModel order) => OrderStatus.canRate(order.status);

  Future<void> _loadRatingsFor(OrderModel order, {bool force = false}) async {
    if (!_canRateOrder(order)) return;
    final productIds = order.items
        .map((item) => item.productId)
        .where((id) => id > 0)
        .toSet()
        .where((id) => force || !_loadedRatingProductIds.contains(id))
        .toList();
    if (productIds.isEmpty) return;

    _loadedRatingProductIds.addAll(productIds);
    await Future.wait(
      productIds.map((productId) async {
        try {
          final summary = await ApiService.getProductRatings(productId);
          if (!mounted) return;
          final mine = summary.ratingSaya;
          if (mine != null) {
            setState(() => _myRatings[productId] = mine);
          }
        } catch (_) {
          // Gagal memuat status rating tidak menghalangi tampilan detail pesanan.
        }
      }),
    );
  }

  Future<void> _rateItem(OrderItemModel item) async {
    final existing = _myRatings[item.productId];
    final summary = await showProductRatingSheet(
      context,
      productId: item.productId,
      productName: item.namaProduk,
      productImageUrl: item.product?.foto ?? item.fotoProduk,
      initialRating: existing,
    );
    if (!mounted || summary == null) return;
    final mine = summary.ratingSaya;
    if (mine != null) {
      setState(() => _myRatings[item.productId] = mine);
    }
    final catalog = context.read<ProductProvider>();
    for (final product in catalog.all) {
      if (product.id == item.productId) {
        catalog.applyFresh(
          product.copyWith(
            ratingRataRata: summary.rataRata,
            jumlahRating: summary.jumlah,
          ),
        );
        break;
      }
    }
    showAppSnack(context, 'Terima kasih! Rating Anda sudah disimpan.');
  }

  Future<String?> _askReasonDialog({
    required String title,
    required String hint,
    required String confirmLabel,
  }) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            maxLines: 3,
            decoration: InputDecoration(hintText: hint),
            validator: (value) =>
                (value == null || value.trim().isEmpty) ? 'Wajib diisi' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(controller.text.trim());
              }
            },
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<_CancellationSelection?> _askCancellationReasonDialog() async {
    const options = <({String code, String label})>[
      (code: 'salah_pilih_produk', label: 'Saya salah memilih produk'),
      (code: 'ubah_jumlah', label: 'Saya ingin mengubah jumlah pesanan'),
      (code: 'ubah_alamat', label: 'Saya ingin mengubah alamat pengiriman'),
      (
        code: 'ubah_metode_pembayaran',
        label: 'Saya ingin mengubah metode pembayaran',
      ),
      (code: 'pesanan_lama', label: 'Pesanan terlalu lama diproses'),
      (
        code: 'harga_lebih_murah',
        label: 'Saya menemukan harga yang lebih murah',
      ),
      (code: 'tidak_jadi_beli', label: 'Saya tidak jadi membeli'),
      (code: 'lainnya', label: 'Alasan lainnya'),
    ];
    String? selected;
    final otherController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<_CancellationSelection>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Pilih Alasan Pembatalan'),
          content: SizedBox(
            width: double.maxFinite,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final option in options)
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        value: option.code,
                        groupValue: selected,
                        onChanged: (value) =>
                            setDialogState(() => selected = value),
                        title: Text(option.label),
                      ),
                    if (selected == 'lainnya') ...[
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: otherController,
                        maxLines: 3,
                        maxLength: 500,
                        decoration: const InputDecoration(
                          labelText: 'Jelaskan alasan',
                          hintText: 'Tuliskan alasan pembatalan...',
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Deskripsi alasan wajib diisi.'
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: selected == null
                  ? null
                  : () {
                      if (selected == 'lainnya' &&
                          !(formKey.currentState?.validate() ?? false)) {
                        return;
                      }
                      Navigator.of(dialogContext).pop((
                        code: selected!,
                        other: selected == 'lainnya'
                            ? otherController.text.trim()
                            : null,
                      ));
                    },
              child: const Text('Lanjutkan'),
            ),
          ],
        ),
      ),
    );
    otherController.dispose();
    return result;
  }

  Future<void> _requestCancellation(OrderModel order) async {
    final reason = await _askCancellationReasonDialog();
    if (reason == null || !mounted) return;
    final ok = await confirmDialog(
      context,
      title: 'Ajukan Pembatalan?',
      message:
          'Permintaan pembatalan akan dikirim kepada admin. Anda masih dapat menunggu persetujuan.',
      confirmLabel: 'Kirim Permintaan',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final error = await context.read<OrderProvider>().requestCancellation(
      order.id,
      reason.code,
      reason.other,
    );
    if (!mounted) return;
    showAppSnack(
      context,
      error ?? 'Permintaan pembatalan dikirim. Menunggu persetujuan admin.',
      error: error != null,
    );
  }

  Future<void> _confirmCancellation(OrderModel order) async {
    final ok = await confirmDialog(
      context,
      title: 'Konfirmasi Akhir Pembatalan?',
      message: 'Pesanan akan resmi dibatalkan dan stok akan dikembalikan.',
      confirmLabel: 'Ya, Batalkan',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final error = await context.read<OrderProvider>().confirmCancellation(
      order.id,
    );
    if (!mounted) return;
    showAppSnack(
      context,
      error ?? 'Pesanan resmi dibatalkan.',
      error: error != null,
    );
  }

  Future<void> _rejectCancellation(OrderModel order) async {
    final reason = await _askReasonDialog(
      title: 'Tolak Pembatalan',
      hint: 'Tuliskan alasan penolakan pembatalan...',
      confirmLabel: 'Tolak Pembatalan',
    );
    if (reason == null || !mounted) return;
    final error = await context.read<OrderProvider>().rejectCancellation(
      order.id,
      reason,
    );
    if (!mounted) return;
    showAppSnack(
      context,
      error ?? 'Pembatalan ditolak. Pesanan dilanjutkan.',
      error: error != null,
    );
  }

  Future<void> _deleteOrder(OrderModel order) async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus dari Riwayat?',
      message:
          'Pesanan ini akan disembunyikan dari riwayat Anda. Data transaksi tetap tersimpan.',
      confirmLabel: 'Hapus dari Riwayat',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final error = await context.read<OrderProvider>().deleteOrder(order.id);
    if (!mounted) return;
    if (error != null) {
      showAppSnack(context, error, error: true);
      return;
    }
    showAppSnack(context, 'Pesanan disembunyikan dari riwayat.');
    Navigator.of(context).pop();
  }

  bool _isMidtransOrder(OrderModel order) {
    final name = (order.paymentMethod?.nama ?? '').toLowerCase();
    return name.contains('transfer') ||
        name.contains('bank') ||
        name.contains('midtrans');
  }

  List<Widget> _paymentHistory(
    List<PaymentTransactionModel> history,
    OrderModel order,
    BuildContext context,
  ) {
    final sorted = List<PaymentTransactionModel>.of(history)
      ..sort((a, b) => b.id.compareTo(a.id));
    if (sorted.isEmpty) return const [];

    final latestId = sorted.first.id;
    final active = sorted.where((payment) => payment.isPending).toList();
    final previous = sorted.where((payment) => !payment.isPending).toList();

    var staggerIndex = 0;

    Widget tile(PaymentTransactionModel payment, {required bool isLatest}) {
      final index = staggerIndex++;
      return StaggeredEntrance(
        index: index,
        playKey: 'order-payment-${payment.id}',
        child: PaymentHistoryTile(
          payment: payment,
          isLatest: isLatest,
          isActive: payment.isPending,
          onOpenInstruction: () {
            Navigator.of(context).push(
              AppRoute<void>(
                builder: (_) => PaymentInstructionPage(
                  order: order,
                  initialPayment: payment,
                ),
              ),
            );
          },
        ),
      );
    }

    final widgets = <Widget>[];
    if (active.isNotEmpty) {
      widgets.add(const PaymentHistoryGroupLabel('Transaksi aktif'));
      for (var i = 0; i < active.length; i++) {
        if (i > 0) widgets.add(const Divider(height: 1, indent: 58));
        widgets.add(tile(active[i], isLatest: active[i].id == latestId));
      }
    }
    if (previous.isNotEmpty) {
      if (widgets.isNotEmpty) widgets.add(const SizedBox(height: 14));
      widgets.add(const PaymentHistoryGroupLabel('Riwayat sebelumnya'));
      for (var i = 0; i < previous.length; i++) {
        if (i > 0) widgets.add(const Divider(height: 1, indent: 58));
        widgets.add(tile(previous[i], isLatest: previous[i].id == latestId));
      }
    }
    return widgets;
  }

  Future<void> _pay(OrderModel order) async {
    final methodName = (order.paymentMethod?.nama ?? '').toLowerCase();
    final useMidtrans =
        methodName.contains('transfer') ||
        methodName.contains('bank') ||
        methodName.contains('midtrans');
    if (useMidtrans) {
      if (!mounted) return;
      await Navigator.of(
        context,
      ).push(AppRoute<void>(builder: (_) => BankSelectionPage(order: order)));
      return;
    }
    final provider = context.read<OrderProvider>();
    final error = await provider.confirmPayment(
      order.id,
      order.paymentMethodId,
    );
    if (!mounted) return;
    if (error != null) {
      showAppSnack(context, error, error: true);
    } else {
      showAppSnack(
        context,
        'Konfirmasi pembayaran terkirim. Menunggu verifikasi.',
      );
    }
  }

  Future<void> _complete(OrderModel order) async {
    final ok = await confirmDialog(
      context,
      title: 'Konfirmasi pesanan diterima',
      message:
          'Pastikan semua produk sudah Anda terima dengan baik. Status pesanan akan diubah menjadi Selesai.',
      confirmLabel: 'Ya, Pesanan Diterima',
    );
    if (!ok || !mounted) return;
    final error = await context.read<OrderProvider>().completeOrder(order.id);
    if (!mounted) return;
    if (error != null) {
      showAppSnack(context, error, error: true);
    } else {
      showAppSnack(context, 'Pesanan selesai. Terima kasih sudah berbelanja!');
      final updated = context.read<OrderProvider>().detail(order.id);
      if (updated != null) {
        await _loadRatingsFor(updated, force: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();
    final paymentProvider = context.watch<PaymentProvider>();
    final order = provider.detail(widget.orderId) ?? widget.initialOrder;
    final loadError = provider.detailError(widget.orderId);
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    if (order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail Pesanan')),
        body: provider.isLoadingDetail(widget.orderId)
            ? const LoadingView()
            : ErrorView(
                message: loadError ?? 'Pesanan tidak ditemukan.',
                onRetry: _load,
              ),
      );
    }

    final busy = provider.isBusy(order.id);
    final canPay = OrderStatus.canPay(order.status);
    final canComplete = OrderStatus.canComplete(order.status);
    final orderPayments = paymentProvider.history
        .where((payment) => payment.orderId == order.id)
        .toList();
    final currentPayment = paymentProvider.payment?.orderId == order.id
        ? paymentProvider.payment
        : null;
    final documentations = provider.documentations(order.id);
    final docsLoading = provider.isLoadingDocumentations(order.id);
    final docsUploading = provider.isUploadingDocumentations(order.id);
    final docsError = provider.documentationError(order.id);
    final canUploadDocs = OrderStatus.canUploadDocumentation(order.status);
    final remainingDocs =
        OrderDocumentation.maxPerOrder - documentations.length;

    return Scaffold(
      appBar: AppBar(title: Text('Pesanan #${order.id}')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
          children: [
            if (loadError != null) ...[
              InlineBanner(
                message: loadError,
                icon: Icons.info_outline_rounded,
                actionLabel: 'Muat ulang',
                onAction: _load,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (DeliveryTrackingPanel.shouldShowForOrderStatus(
              order.status,
            )) ...[
              DeliveryTrackingPanel(
                orderId: order.id,
                orderStatus: order.status,
                onOrderStatusChanged: _refreshOrderAfterTracking,
              ),
              const SizedBox(height: AppSpacing.md + 2),
            ],
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pesanan #${order.id}',
                          style: text.titleMedium,
                        ),
                      ),
                      StatusBadge.order(order.status),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatDateTime(order.createdAt),
                    style: text.bodySmall?.copyWith(color: p.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  _StatusStepper(status: order.status),
                  const SizedBox(height: 14),
                  Text(
                    _hint(order.status),
                    style: text.bodySmall?.copyWith(color: p.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md + 2),
            _Block(
              title: 'Pengiriman',
              icon: Icons.local_shipping_outlined,
              children: [
                _Line('Penerima', order.namaPenerima),
                _Line('Alamat', order.alamatPenerima),
                _Line('Kurir', order.courier?.nama ?? '-'),
                _Line('Tanggal antar', formatDate(order.tanggalAntar)),
              ],
            ),
            const SizedBox(height: AppSpacing.md + 2),
            _Block(
              title: 'Produk Pesanan',
              icon: Icons.shopping_basket_outlined,
              children: [
                if (order.items.isEmpty)
                  Text(
                    'Rincian produk belum tersedia.',
                    style: text.bodySmall?.copyWith(color: p.textSecondary),
                  ),
                for (var i = 0; i < order.items.length; i++) ...[
                  if (i > 0) Divider(height: 20, color: p.border),
                  _OrderItemRow(
                    item: order.items[i],
                    canRate:
                        _canRateOrder(order) && order.items[i].productId > 0,
                    myRating: _myRatings[order.items[i].productId],
                    onRate: () => _rateItem(order.items[i]),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.md + 2),
            _Block(
              title: 'Dokumentasi Pesanan',
              icon: Icons.photo_camera_back_outlined,
              children: [
                if (docsLoading && documentations.isEmpty)
                  Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: p.brand,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'Memuat dokumentasi...',
                        style: text.bodySmall?.copyWith(color: p.textSecondary),
                      ),
                    ],
                  )
                else ...[
                  if (docsError != null) ...[
                    InlineBanner(
                      title: 'Dokumentasi gagal dimuat',
                      message: docsError,
                      actionLabel: 'Coba Lagi',
                      onAction: () {
                        context.read<OrderProvider>().loadDocumentations(
                          order.id,
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (documentations.isNotEmpty) ...[
                    _DocumentationGrid(
                      orderId: order.id,
                      documentations: documentations,
                      loader: widget.documentationLoader,
                      onOpen: _openDocumentationViewer,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ] else if (docsError == null) ...[
                    Text(
                      'Belum ada foto dokumentasi untuk pesanan ini.',
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (!canUploadDocs)
                    InlineBanner(
                      tone: StatusTone.info,
                      icon: Icons.info_outline_rounded,
                      message:
                          'Dokumentasi dapat diunggah setelah pembayaran dikonfirmasi dan selama pesanan belum dibatalkan.',
                    )
                  else if (docsError != null)
                    Text(
                      'Muat ulang daftar dokumentasi sebelum mengunggah foto baru.',
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    )
                  else if (docsLoading)
                    Text(
                      'Memperbarui daftar dokumentasi...',
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    )
                  else if (remainingDocs <= 0)
                    Text(
                      'Batas maksimal ${OrderDocumentation.maxPerOrder} foto dokumentasi telah tercapai.',
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    )
                  else ...[
                    Text(
                      '${documentations.length}/${OrderDocumentation.maxPerOrder} foto · JPG, PNG, atau WebP, maks. 5 MB per foto.',
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    PrimaryButton(
                      label: 'Tambah Foto Dokumentasi',
                      icon: Icons.add_a_photo_outlined,
                      loading: docsUploading,
                      onPressed: docsUploading
                          ? null
                          : () => _addDocumentation(order),
                    ),
                  ],
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.md + 2),
            _Block(
              title: 'Ringkasan Pembayaran',
              icon: Icons.account_balance_wallet_outlined,
              children: [
                _Line('Metode', order.paymentMethod?.nama ?? '-'),
                _Line('Subtotal', formatRupiah(order.subtotal)),
                _Line('Ongkos kirim', formatRupiah(order.ongkir)),
                const Divider(height: 20),
                Row(
                  children: [
                    Expanded(child: Text('Total', style: text.titleSmall)),
                    Text(
                      formatRupiah(order.totalHarga),
                      style: text.titleMedium?.copyWith(color: p.brandText),
                    ),
                  ],
                ),
              ],
            ),
            if (_isMidtransOrder(order) ||
                currentPayment != null ||
                orderPayments.isNotEmpty) ...[
              const SizedBox(height: 12),
              _Block(
                title: 'Riwayat Pembayaran Midtrans',
                icon: Icons.receipt_long_outlined,
                children: [
                  if (orderPayments.isEmpty)
                    Text(
                      'Belum ada transaksi pembayaran.',
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    )
                  else
                    ..._paymentHistory(orderPayments, order, context),
                ],
              ),
            ],
            if (OrderStatus.canCancel(order.status) ||
                OrderStatus.isPendingCancellation(order.status) ||
                OrderStatus.canDeleteHistory(order.status) ||
                DeliveryTrackingPanel.shouldShowForOrderStatus(
                  order.status,
                )) ...[
              const SizedBox(height: 12),
              _Block(
                title: 'Kelola Pesanan',
                icon: Icons.manage_accounts_outlined,
                children: [
                  SecondaryButton(
                    label: 'Lacak Pesanan',
                    icon: Icons.local_shipping_outlined,
                    onPressed: () => Navigator.of(context).push(
                      AppRoute<void>(
                        builder: (_) => OrderTrackingPage(orderId: order.id),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (OrderStatus.isPendingCancellation(order.status)) ...[
                    InlineBanner(
                      message: order.cancellationAdminApprovedAt != null
                          ? 'Admin menyetujui pembatalan Anda. Silakan lakukan konfirmasi akhir.'
                          : 'Permintaan pembatalan sedang menunggu persetujuan admin.',
                      tone: StatusTone.warning,
                      icon: Icons.hourglass_top_rounded,
                    ),
                    if (order.cancellationAdminApprovedAt != null) ...[
                      const SizedBox(height: 10),
                      PrimaryButton(
                        label: 'Konfirmasi Akhir Pembatalan',
                        icon: Icons.check_circle_outline_rounded,
                        loading: busy,
                        onPressed: () => _confirmCancellation(order),
                      ),
                      const SizedBox(height: 8),
                      SecondaryButton(
                        label: 'Tolak Pembatalan',
                        icon: Icons.close_rounded,
                        onPressed: busy
                            ? null
                            : () => _rejectCancellation(order),
                      ),
                    ],
                  ] else if (OrderStatus.canCancel(order.status)) ...[
                    if (order.cancellationRejectedReason != null &&
                        order.cancellationRejectedReason!.isNotEmpty) ...[
                      InlineBanner(
                        message:
                            'Pembatalan ditolak (${order.cancellationRejectedBy ?? 'admin'}): ${order.cancellationRejectedReason}',
                        tone: StatusTone.danger,
                        icon: Icons.info_outline_rounded,
                      ),
                      const SizedBox(height: 10),
                    ],
                    SecondaryButton(
                      label: 'Ajukan Pembatalan',
                      icon: Icons.cancel_outlined,
                      onPressed: busy
                          ? null
                          : () => _requestCancellation(order),
                    ),
                  ],
                  if (OrderStatus.canDeleteHistory(order.status)) ...[
                    SecondaryButton(
                      label: 'Hapus dari Riwayat',
                      icon: Icons.delete_outline_rounded,
                      onPressed: busy ? null : () => _deleteOrder(order),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: (canPay || canComplete)
          ? Container(
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: canPay
                      ? PrimaryButton(
                          label:
                              (order.paymentMethod?.nama ?? '')
                                      .toLowerCase()
                                      .contains('bank') ||
                                  (order.paymentMethod?.nama ?? '')
                                      .toLowerCase()
                                      .contains('transfer') ||
                                  (order.paymentMethod?.nama ?? '')
                                      .toLowerCase()
                                      .contains('midtrans')
                              ? 'Bayar Sekarang'
                              : 'Konfirmasi Pembayaran',
                          icon: Icons.account_balance_outlined,
                          loading: busy,
                          onPressed: () => _pay(order),
                        )
                      : PrimaryButton(
                          label: 'Pesanan Diterima',
                          icon: Icons.check_circle_outline_rounded,
                          loading: busy,
                          onPressed: () => _complete(order),
                        ),
                ),
              ),
            )
          : OrderStatus.rank(order.status) == 6
          ? Container(
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: SecondaryButton(
                    label: 'Belanja Kebutuhan Lainnya',
                    icon: Icons.storefront_outlined,
                    onPressed: () {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                      context.read<NavigationProvider>().select(
                        AppTab.products,
                      );
                    },
                  ),
                ),
              ),
            )
          : null,
    );
  }

  String _hint(String status) {
    switch (OrderStatus.normalize(status)) {
      case OrderStatus.waitingPayment:
        return 'Lakukan pembayaran sesuai metode yang dipilih, lalu tekan Konfirmasi Pembayaran.';
      case OrderStatus.waitingConfirmation:
        return 'Pembayaran Anda sedang diverifikasi oleh toko.';
      case OrderStatus.pendingCancellation:
      case 'cancellation_requested':
        return 'Permintaan pembatalan sedang diproses bersama admin.';
      case OrderStatus.paid:
      case OrderStatus.processing:
        return 'Pesanan sedang disiapkan oleh penjual.';
      case OrderStatus.shipping:
        return 'Kurir sedang mengantar pesanan Anda. Jika pesanan sudah diterima, tekan Pesanan Diterima.';
      case OrderStatus.arrived:
        return 'Pesanan sudah tiba. Periksa produk, lalu tekan Pesanan Diterima.';
      case OrderStatus.completed:
        return 'Pesanan selesai. Terima kasih sudah berbelanja di TaniMart. Anda dapat memberi rating pada produk pesanan di bawah.';
      case OrderStatus.cancelled:
        return 'Pesanan ini dibatalkan.';
      default:
        return 'Status pesanan: ${OrderStatus.label(status)}.';
    }
  }
}

/// Stepper horizontal 4 tahap: Dibuat - Diproses - Dikirim - Selesai.
class _StatusStepper extends StatelessWidget {
  const _StatusStepper({required this.status});

  final String status;

  static const List<String> _labels = [
    'Pesanan\nDibuat',
    'Diproses',
    'Dikirim',
    'Selesai',
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final rank = OrderStatus.rank(status);

    if (OrderStatus.normalize(status) == OrderStatus.cancelled) {
      return Row(
        children: [
          Icon(Icons.cancel_rounded, color: p.danger),
          const SizedBox(width: 8),
          Text(
            'Pesanan dibatalkan',
            style: text.titleSmall?.copyWith(color: p.danger),
          ),
        ],
      );
    }

    // Tahap aktif: 0 dibuat/menunggu bayar, 1 diproses, 2 dikirim, 3 selesai.
    final current = rank <= 1
        ? 0
        : rank <= 3
        ? 1
        : rank <= 5
        ? 2
        : 3;
    final allDone = rank == 6;

    Widget node(int i) {
      final done = i < current || (allDone && i == 3);
      final active = i == current && !allDone;
      return Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? p.brand : p.card,
          border: Border.all(
            color: done || active ? p.brand : p.border,
            width: 2,
          ),
        ),
        child: done
            ? Icon(Icons.check_rounded, size: 16, color: p.onBrand)
            : active
            ? Center(
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: p.brand,
                    shape: BoxShape.circle,
                  ),
                ),
              )
            : null,
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              node(i),
              if (i < 3)
                Expanded(
                  child: Container(
                    height: 2,
                    color: i < current || allDone ? p.brand : p.border,
                  ),
                ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < 4; i++)
              SizedBox(
                width: 64,
                child: Text(
                  _labels[i],
                  textAlign: i == 0
                      ? TextAlign.left
                      : i == 3
                      ? TextAlign.right
                      : TextAlign.center,
                  style: text.labelSmall?.copyWith(
                    color: i <= current || allDone
                        ? p.textPrimary
                        : p.textSecondary,
                    fontWeight: i == current
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: p.brandSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm + 2),
                ),
                child: Icon(icon, size: AppIconSize.md, color: p.brandText),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ...children,
        ],
      ),
    );
  }
}

class _DocumentationGrid extends StatelessWidget {
  const _DocumentationGrid({
    required this.orderId,
    required this.documentations,
    required this.onOpen,
    this.loader,
  });

  final int orderId;
  final List<OrderDocumentation> documentations;
  final ValueChanged<OrderDocumentation> onOpen;
  final DocumentationFileLoader? loader;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const spacing = AppSpacing.sm;
    const columns = 3;
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileSize =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final documentation in documentations)
              Semantics(
                key: ValueKey('documentation-thumb-${documentation.id}'),
                button: true,
                label:
                    'Foto dokumentasi ${documentation.originalFilename}, ${formatFileSize(documentation.fileSize)}. Ketuk untuk memperbesar.',
                child: Tooltip(
                  message: documentation.originalFilename,
                  child: SizedBox(
                    width: tileSize,
                    height: tileSize,
                    child: Material(
                      color: p.sunken,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onOpen(documentation),
                        child: OrderDocumentationImage(
                          orderId: orderId,
                          documentationId: documentation.id,
                          loader: loader,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _OrderItemRow extends StatelessWidget {
  const _OrderItemRow({
    required this.item,
    required this.canRate,
    required this.onRate,
    this.myRating,
  });

  final OrderItemModel item;
  final bool canRate;
  final ProductRating? myRating;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final rating = myRating;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: ProductAssetHelper.buildImage(
                nama: item.namaProduk,
                kategori: item.product?.kategori,
                imagePath:
                    item.product?.imagePath ??
                    item.product?.foto ??
                    item.fotoProduk,
                cacheWidth: 400,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.namaProduk,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall,
                  ),
                  Text(
                    '${item.quantity} × ${formatRupiah(item.hargaSatuan)}',
                    style: text.bodySmall?.copyWith(color: p.textSecondary),
                  ),
                ],
              ),
            ),
            Text(formatRupiah(item.subtotal), style: text.titleSmall),
          ],
        ),
        if (canRate) ...[
          const SizedBox(height: 10),
          if (rating != null)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: p.sunken,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            RatingStars(
                              value: rating.rating.toDouble(),
                              size: 15,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${rating.rating}/5',
                              style: text.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        if ((rating.ulasan ?? '').trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            rating.ulasan!.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                        if ((rating.balasanAdmin ?? '').trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            key: ValueKey<String>(
                              'admin-reply-${item.productId}',
                            ),
                            width: double.infinity,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: p.card,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(color: p.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.storefront_outlined,
                                      size: 14,
                                      color: p.brand,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Balasan TaniMart',
                                      style: text.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: p.brand,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  rating.balasanAdmin!.trim(),
                                  style: text.bodySmall?.copyWith(
                                    color: p.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton.icon(
                    key: ValueKey<String>('rate-product-${item.productId}'),
                    onPressed: onRate,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.rate_review_outlined, size: 15),
                    label: const Text('Ubah Rating'),
                  ),
                ],
              ),
            )
          else
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                key: ValueKey<String>('rate-product-${item.productId}'),
                onPressed: onRate,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.star_outline_rounded, size: 16),
                label: const Text('Beri Rating'),
              ),
            ),
        ],
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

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
            width: 108,
            child: Text(
              label,
              style: text.bodySmall?.copyWith(color: p.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.end,
              style: text.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
