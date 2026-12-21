import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/utils/product_image.dart';
import '../../../core/widgets/app_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/status_badge.dart';
import '../../products/domain/entities/product.dart';
import '../../products/product_providers.dart';
import '../domain/store_entities.dart';
import '../store_providers.dart';
import 'banner_carousel.dart';

/// Owner mengelola banner promo / produk segera hadir di beranda toko.
class BannersView extends ConsumerWidget {
  const BannersView({super.key});

  Future<void> _edit(BuildContext context, StoreBanner? banner, int nextOrder) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _BannerFormDialog(banner: banner, nextOrder: nextOrder),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm = ref.read(storeActionViewModelProvider.notifier);
    ref.listen(storeActionViewModelProvider, (_, next) {
      if (next.hasError) showMessage(context, '${next.error}', isError: true);
    });
    final banners = ref.watch(bannersProvider);
    final nextOrder = (banners.value ?? const []).fold(0, (m, b) => b.sortOrder >= m ? b.sortOrder + 1 : m);

    Future<void> swap(StoreBanner a, StoreBanner b) => vm.act((repo) async {
          await repo.saveBanner(a.copyWith(sortOrder: b.sortOrder));
          await repo.saveBanner(b.copyWith(sortOrder: a.sortOrder));
        });

    return PageScaffold(
      title: 'Banner toko',
      subtitle: 'Promo dan produk segera hadir yang tampil di beranda toko pelanggan.',
      actions: [
        FilledButton.icon(
          onPressed: () => _edit(context, null, nextOrder),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Tambah banner'),
        ),
      ],
      scrollable: false,
      child: AsyncValueView(
        value: banners,
        data: (list) {
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.campaign_outlined,
              title: 'Belum ada banner',
              message: 'Tambahkan promo atau info produk yang akan datang untuk ditampilkan ke toko.',
            );
          }
          // Urutan tampil: nomor urut kecil di depan; samakan dulu bila ada yang kembar.
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, i) {
              final b = list[i].sortOrder == i ? list[i] : list[i].copyWith(sortOrder: i);
              return SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.md,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: SizedBox(height: 150, child: BannerCard(banner: b)),
                      ),
                    ),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusBadge(b.active ? 'Tampil' : 'Disembunyikan', tone: b.active ? BadgeTone.success : BadgeTone.neutral),
                        Switch(value: b.active, onChanged: (v) => vm.act((repo) => repo.saveBanner(b.copyWith(active: v)))),
                        IconButton(
                          tooltip: 'Geser ke depan',
                          onPressed: i == 0 ? null : () => swap(b, list[i - 1].copyWith(sortOrder: i - 1)),
                          icon: const Icon(Icons.arrow_upward),
                        ),
                        IconButton(
                          tooltip: 'Geser ke belakang',
                          onPressed: i == list.length - 1 ? null : () => swap(b, list[i + 1].copyWith(sortOrder: i + 1)),
                          icon: const Icon(Icons.arrow_downward),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _edit(context, b, nextOrder),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Ubah'),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final ok = await confirm(
                              context,
                              title: 'Hapus banner?',
                              message: '"${b.title}" tidak tampil lagi di beranda toko.',
                            );
                            if (ok) await vm.act((repo) => repo.deleteBanner(b.id));
                          },
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Hapus'),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _BannerFormDialog extends ConsumerStatefulWidget {
  const _BannerFormDialog({required this.banner, required this.nextOrder});

  final StoreBanner? banner;
  final int nextOrder;

  @override
  ConsumerState<_BannerFormDialog> createState() => _BannerFormDialogState();
}

class _BannerFormDialogState extends ConsumerState<_BannerFormDialog> {
  late final _title = TextEditingController(text: widget.banner?.title);
  late final _subtitle = TextEditingController(text: widget.banner?.subtitle);
  late var _kind = widget.banner?.kind ?? BannerKind.promo;
  late var _image = widget.banner?.imageBase64 ?? '';
  late String? _productId = widget.banner?.productId;
  late var _active = widget.banner?.active ?? true;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    super.dispose();
  }

  StoreBanner get _draft => StoreBanner(
        id: widget.banner?.id ?? '',
        title: _title.text,
        subtitle: _subtitle.text,
        kind: _kind,
        imageBase64: _image,
        productId: _productId,
        active: _active,
        sortOrder: widget.banner?.sortOrder ?? widget.nextOrder,
      );

  Future<void> _pickImage() async {
    final file = await FilePicker.pickFile(type: FileType.image);
    if (file == null) return;
    setState(() => _busy = true);
    try {
      final encoded = await compute(encodeProductImage, await file.xFile.readAsBytes());
      if (mounted) setState(() => _image = encoded);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Judul banner wajib diisi.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(storeRepositoryProvider).saveBanner(_draft).timeout(const Duration(seconds: 20));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is AppException ? e.message : 'Belum tersimpan. Cek koneksi internet lalu coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final products = ref.watch(activeProductsProvider).value ?? const <Product>[];
    return AlertDialog(
      title: Text(widget.banner == null ? 'Tambah banner' : 'Ubah banner'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              SizedBox(height: 140, child: BannerCard(banner: _draft)),
              SegmentedButton<BannerKind>(
                segments: [for (final k in BannerKind.values) ButtonSegment(value: k, label: Text(k.label))],
                selected: {_kind},
                onSelectionChanged: _busy ? null : (s) => setState(() => _kind = s.first),
              ),
              TextField(
                controller: _title,
                enabled: !_busy,
                autofocus: widget.banner == null,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Judul *', hintText: 'Diskon 10% Kopi Arabika'),
              ),
              TextField(
                controller: _subtitle,
                enabled: !_busy,
                maxLines: 2,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Keterangan', hintText: 'Berlaku sampai akhir bulan'),
              ),
              DropdownButtonFormField<String?>(
                initialValue: products.any((p) => p.id == _productId) ? _productId : null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Produk terkait (opsional)',
                  helperText: 'Diketuk toko → katalog langsung menampilkan produk ini',
                ),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Tidak ada')),
                  for (final p in products) DropdownMenuItem<String?>(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: _busy ? null : (v) => setState(() => _productId = v),
              ),
              Row(
                spacing: AppSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pickImage,
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: Text(_image.isEmpty ? 'Pilih gambar' : 'Ganti gambar'),
                  ),
                  if (_image.isNotEmpty)
                    TextButton(onPressed: _busy ? null : () => setState(() => _image = ''), child: const Text('Hapus gambar')),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tampilkan di beranda toko'),
                value: _active,
                onChanged: _busy ? null : (v) => setState(() => _active = v),
              ),
              if (_error != null) Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('Batal')),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Simpan'),
        ),
      ],
    );
  }
}
