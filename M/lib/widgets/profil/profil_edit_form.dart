import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../app/app_card.dart';
import 'profil_avatar.dart';

class ProfilEditForm extends StatelessWidget {
  const ProfilEditForm({
    super.key,
    required this.formKey,
    required this.nameController,
    required this.emailController,
    required this.bioController,
    required this.emailEditable,
    required this.photoUrl,
    required this.onToggleEmail,
    required this.onUpdatePhoto,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController bioController;
  final bool emailEditable;
  final String? photoUrl;
  final VoidCallback onToggleEmail;
  final VoidCallback onUpdatePhoto;

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
    borderSide: BorderSide(color: color),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final name = nameController.text.trim();
    final initial = profilInitial(name);

    return Form(
      key: formKey,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ProfilAvatar(
                  initial: initial,
                  radius: 32,
                  imageUrl: photoUrl,
                  onEditPhoto: onUpdatePhoto,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? 'Profil pelanggan' : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        emailController.text.trim().isEmpty
                            ? 'Email belum diisi'
                            : emailController.text.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: p.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            TextFormField(
              controller: nameController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Nama lengkap',
                prefixIcon: const Icon(Icons.person_outline_rounded),
                border: _border(p.border),
                enabledBorder: _border(p.border),
                focusedBorder: _border(p.brand),
                errorBorder: _border(p.danger),
                focusedErrorBorder: _border(p.danger),
              ),
              validator: (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.isEmpty) return 'Nama wajib diisi.';
                if (trimmed.length < 2) return 'Nama terlalu pendek.';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: emailController,
              enabled: emailEditable,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Email',
                prefixIcon: const Icon(Icons.mail_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: emailEditable ? 'Batalkan ubah email' : 'Ubah email',
                  icon: Icon(
                    emailEditable ? Icons.close_rounded : Icons.edit_outlined,
                    size: AppIconSize.md,
                  ),
                  onPressed: onToggleEmail,
                ),
                border: _border(p.border),
                enabledBorder: _border(p.border),
                focusedBorder: _border(p.brand),
                errorBorder: _border(p.danger),
                focusedErrorBorder: _border(p.danger),
              ),
              validator: (value) {
                if (!emailEditable) return null;
                final trimmed = value?.trim() ?? '';
                if (trimmed.isEmpty) return 'Email wajib diisi.';
                final valid = RegExp(
                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                ).hasMatch(trimmed);
                return valid ? null : 'Format email tidak valid.';
              },
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: bioController,
              maxLines: 3,
              maxLength: 300,
              decoration: InputDecoration(
                labelText: 'Tentang saya',
                hintText: 'Ceritakan sedikit tentang Anda',
                alignLabelWithHint: true,
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.sm),
                  child: Icon(Icons.notes_rounded),
                ),
                border: _border(p.border),
                enabledBorder: _border(p.border),
                focusedBorder: _border(p.brand),
                errorBorder: _border(p.danger),
                focusedErrorBorder: _border(p.danger),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onUpdatePhoto,
                icon: const Icon(Icons.image_outlined, size: 18),
                label: const Text('Perbarui foto profil'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
