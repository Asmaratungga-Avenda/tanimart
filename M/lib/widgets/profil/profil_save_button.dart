import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/ui.dart';
import '../../services/api_service.dart';
import '../motion/spring_press.dart';

String profilApiErrorMessage(
  http.Response response, {
  required String fallback,
}) {
  try {
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      final message = decoded['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message.trim();
      }
      final errors = decoded['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) return '${first.first}';
        return first.toString();
      }
    }
  } catch (_) {}
  return response.statusCode >= 500
      ? 'Server sedang bermasalah. Coba lagi nanti.'
      : fallback;
}

Future<String?> submitProfilChanges({
  required Map<String, dynamic> payload,
}) async {
  try {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final token = await ApiService.readAuthToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    final response = await http
        .post(
          Uri.parse('${ApiConfig.baseUrl}/user/profile'),
          headers: headers,
          body: jsonEncode(payload),
        )
        .timeout(ApiConfig.timeout);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return null;
    }
    return profilApiErrorMessage(
      response,
      fallback: 'Gagal menyimpan profil. Periksa kembali data Anda.',
    );
  } catch (_) {
    return 'Tidak dapat terhubung ke server. Periksa koneksi Anda.';
  }
}

class ProfilSaveButton extends StatefulWidget {
  const ProfilSaveButton({
    super.key,
    required this.formKey,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final Future<String?> Function() onSubmit;

  @override
  State<ProfilSaveButton> createState() => _ProfilSaveButtonState();
}

class _ProfilSaveButtonState extends State<ProfilSaveButton> {
  bool _isSaving = false;

  Future<void> _save() async {
    final form = widget.formKey.currentState;
    if (form == null) return;
    if (!form.validate()) {
      showAppSnack(context, 'Periksa kembali data profil Anda.', error: true);
      return;
    }
    form.save();
    setState(() => _isSaving = true);
    final error = await widget.onSubmit();
    if (!mounted) return;
    setState(() => _isSaving = false);
    showAppSnack(
      context,
      error ?? 'Perubahan profil berhasil disimpan.',
      error: error != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SpringPress(
      scale: 0.985,
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _isSaving ? null : _save,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
          icon: _isSaving
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: p.onBrand,
                  ),
                )
              : const Icon(Icons.save_rounded, size: 18),
          label: Text(_isSaving ? 'Menyimpan...' : 'Simpan Perubahan'),
        ),
      ),
    );
  }
}
