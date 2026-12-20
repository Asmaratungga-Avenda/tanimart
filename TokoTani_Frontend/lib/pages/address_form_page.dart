import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_route.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../models/delivery_location.dart';
import '../models/location_selection.dart';
import '../providers/address_provider.dart';
import '../services/address_store.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/inline_banner.dart';
import 'location_picker_page.dart';

/// Form tambah/ubah alamat pengiriman pelanggan.
class AddressFormPage extends StatefulWidget {
  const AddressFormPage({super.key, this.initial});

  final SavedAddress? initial;

  @override
  State<AddressFormPage> createState() => _AddressFormPageState();
}

class _AddressFormPageState extends State<AddressFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _labelController;
  late final TextEditingController _nameController;
  late final TextEditingController _addressController;
  DeliveryLocation? _location;
  bool _makeDefault = false;
  bool _locationError = false;
  bool _submitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _labelController = TextEditingController(text: initial?.label ?? '');
    _nameController = TextEditingController(text: initial?.name ?? '');
    _addressController = TextEditingController(text: initial?.address ?? '');
    _makeDefault = initial?.isDefault ?? false;
    final latitude = initial?.latitude;
    final longitude = initial?.longitude;
    if (initial != null && latitude != null && longitude != null) {
      _location = DeliveryLocation(
        address: initial.address,
        latitude: latitude,
        longitude: longitude,
        accuracy: initial.accuracy,
        village: initial.village,
        district: initial.district,
        city: initial.city,
        province: initial.province,
        postalCode: initial.postalCode,
      );
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    _nameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _pickLocation() async {
    FocusScope.of(context).unfocus();
    final selection = await Navigator.of(context).push<LocationSelection>(
      AppRoute<LocationSelection>(
        builder: (_) => LocationPickerPage(
          initialLocation: _location,
          initialAddress: _addressController.text.trim(),
        ),
      ),
    );
    if (!mounted || selection == null || !selection.location.isValid) return;
    final location = selection.location;
    setState(() {
      _location = location;
      _locationError = false;
      if (location.address.trim().isNotEmpty) {
        _addressController.text = location.address.trim();
      }
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final formValid = _formKey.currentState?.validate() ?? false;
    final location = _location;
    if (location == null) {
      setState(() => _locationError = true);
    }
    if (!formValid || location == null) return;

    final initial = widget.initial;
    final provider = context.read<AddressProvider>();
    final isExistingDefault = initial?.isDefault ?? false;
    final willBeFirst = initial == null && provider.addresses.isEmpty;
    final isDefault = isExistingDefault || willBeFirst || _makeDefault;
    final name = _nameController.text.trim();
    final address = SavedAddress(
      id: initial?.id,
      label: _labelController.text.trim().isEmpty
          ? null
          : _labelController.text.trim(),
      name: name,
      address: _addressController.text.trim(),
      latitude: location.latitude,
      longitude: location.longitude,
      accuracy: location.accuracy,
      village: location.village,
      district: location.district,
      city: location.city,
      province: location.province,
      postalCode: location.postalCode,
      isDefault: isDefault,
    );

    setState(() {
      _submitting = true;
      _submitError = null;
    });
    final error = initial?.id != null
        ? await provider.updateAddress(initial!.id!, address)
        : await provider.addAddress(address);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _submitting = false;
        _submitError = error;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final provider = context.watch<AddressProvider>();
    final initial = widget.initial;
    final isExistingDefault = initial?.isDefault ?? false;
    final willBeFirst = initial == null && provider.addresses.isEmpty;
    final lockDefault = isExistingDefault || willBeFirst;
    final defaultValue = lockDefault ? true : _makeDefault;
    final location = _location;

    return Scaffold(
      appBar: AppBar(
        title: Text(initial == null ? 'Tambah Alamat' : 'Ubah Alamat'),
        titleSpacing: 20,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Simpan alamat pengiriman agar checkout berikutnya terisi otomatis.',
                  style: text.bodySmall?.copyWith(color: p.textSecondary),
                ),
                const SizedBox(height: AppSpacing.lg),
                TextFormField(
                  controller: _labelController,
                  enabled: !_submitting,
                  maxLength: 50,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Label alamat (opsional)',
                    hintText: 'Contoh: Rumah, Kantor',
                    prefixIcon: Icon(Icons.bookmark_border_rounded),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _nameController,
                  enabled: !_submitting,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama penerima',
                    hintText: 'Nama lengkap penerima',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama penerima wajib diisi.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _addressController,
                  enabled: !_submitting,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Alamat lengkap',
                    hintText: 'Jalan, nomor rumah, RT/RW, patokan',
                    alignLabelWithHint: true,
                    prefixIcon: Icon(Icons.home_outlined),
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) return 'Alamat wajib diisi.';
                    if (trimmed.length < 10) {
                      return 'Alamat minimal 10 karakter.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Titik lokasi di peta', style: text.titleSmall),
                const SizedBox(height: 4),
                Text(
                  'Pilih titik lokasi agar alamat dapat langsung dipakai saat checkout.',
                  style: text.bodySmall?.copyWith(color: p.textSecondary),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (location != null) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 20,
                              color: p.brandText,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    location.address,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Lat ${location.latitude.toStringAsFixed(5)} · '
                                    'Lon ${location.longitude.toStringAsFixed(5)}',
                                    style: text.bodySmall?.copyWith(
                                      color: p.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          key: const ValueKey<String>('pick-location-button'),
                          onPressed: _submitting ? null : _pickLocation,
                          icon: const Icon(Icons.map_outlined, size: 18),
                          label: Text(
                            location == null
                                ? 'Pilih Lokasi di Peta'
                                : 'Ubah Lokasi di Peta',
                          ),
                        ),
                      ),
                      if (_locationError) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Lokasi peta wajib dipilih sebelum menyimpan alamat.',
                          style: text.bodySmall?.copyWith(color: p.danger),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 4,
                  ),
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Jadikan alamat utama'),
                    subtitle: Text(
                      willBeFirst
                          ? 'Alamat pertama otomatis menjadi alamat utama.'
                          : 'Alamat ini akan dipakai otomatis saat checkout.',
                      style: text.bodySmall?.copyWith(color: p.textMuted),
                    ),
                    value: defaultValue,
                    onChanged: lockDefault || _submitting
                        ? null
                        : (value) => setState(() => _makeDefault = value),
                  ),
                ),
                if (_submitError != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  InlineBanner(
                    message: _submitError!,
                    icon: Icons.error_outline_rounded,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: PrimaryButton(
            label: 'Simpan Alamat',
            icon: Icons.save_outlined,
            loading: _submitting,
            onPressed: _submitting ? null : _save,
          ),
        ),
      ),
    );
  }
}
