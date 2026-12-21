import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/ui.dart';
import '../../services/api_service.dart';

Future<String?> deleteProfilAccount() async {
  try {
    final headers = <String, String>{'Accept': 'application/json'};
    final token = await ApiService.readAuthToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    final response = await http
        .delete(Uri.parse('${ApiConfig.baseUrl}/user'), headers: headers)
        .timeout(ApiConfig.timeout);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return null;
    }
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final message = decoded['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
    } catch (_) {}
    return response.statusCode >= 500
        ? 'Server sedang bermasalah. Coba lagi nanti.'
        : 'Gagal menutup akun. Coba lagi nanti.';
  } catch (_) {
    return 'Tidak dapat terhubung ke server. Periksa koneksi Anda.';
  }
}

/// Tombol aksi destruktif "Tutup akun" di bagian bawah halaman.
///
/// Memicu dialog konfirmasi ganda melalui [confirmDialog] sebelum aksi
/// dieksekusi. Tidak langsung menghapus akun tanpa persetujuan pengguna.
class ProfilDeleteButton extends StatelessWidget {
  const ProfilDeleteButton({
    super.key,
    required this.onConfirmDelete,
    this.errorMessage,
  });

  final Future<bool> Function() onConfirmDelete;
  final String? Function()? errorMessage;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.xl,
        AppSpacing.xxxl,
      ),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () async {
            final ok = await confirmDialog(
              context,
              title: 'Tutup akun?',
              message:
                  'Tindakan ini tidak dapat dibatalkan. Semua data pesanan dan riwayat Anda akan dihapus.',
              confirmLabel: 'Tutup Akun',
              cancelLabel: 'Batal',
              destructive: true,
            );
            if (!ok) return;
            final deleted = await onConfirmDelete();
            if (!deleted && context.mounted) {
              showAppSnack(
                context,
                errorMessage?.call() ?? 'Gagal menutup akun. Coba lagi nanti.',
                error: true,
              );
            }
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: p.danger,
            side: BorderSide(color: p.dangerSoft),
            backgroundColor: p.dangerSoft,
            minimumSize: const Size(0, 54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
          icon: const Icon(Icons.delete_forever_rounded, size: 20),
          label: Text(
            'Tutup Akun',
            style: text.labelLarge?.copyWith(
              color: p.danger,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
