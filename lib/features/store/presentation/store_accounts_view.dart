import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/widgets/app_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/status_badge.dart';
import '../../auth/auth_providers.dart';
import '../../auth/domain/entities/app_user.dart';
import '../../auth/presentation/viewmodels/auth_view_model.dart';
import '../../auth/presentation/widgets/password_dialog.dart';
import '../domain/store_account.dart';
import '../store_providers.dart';

/// Owner membuat dan mengelola akun toko (login nomor HP + password).
class StoreAccountsView extends ConsumerStatefulWidget {
  const StoreAccountsView({super.key});

  @override
  ConsumerState<StoreAccountsView> createState() => _StoreAccountsViewState();
}

class _StoreAccountsViewState extends ConsumerState<StoreAccountsView> {
  String _query = '';

  Future<void> _edit(AppUser? user) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _StoreFormDialog(user: user),
    );
    if (saved == true && mounted) showMessage(context, user == null ? 'Akun toko dibuat' : 'Data toko tersimpan');
  }

  Future<void> _password(AppUser user) async {
    final input = await PasswordDialog.show(
      context,
      title: 'Password ${user.displayName}',
      message: 'Login toko: ${user.phone}. Password lama tidak berlaku lagi setelah disimpan.',
      confirm: true,
      submitLabel: 'Simpan',
      onSubmit: (input) async {
        try {
          await ref.read(storeAccountRepositoryProvider).setPassword(user, input.password);
          return null;
        } on AppException catch (e) {
          return e.message;
        } catch (_) {
          return 'Password belum tersimpan. Cek koneksi internet lalu coba lagi.';
        }
      },
    );
    if (input != null && mounted) showMessage(context, 'Password ${user.displayName} tersimpan');
  }

  @override
  Widget build(BuildContext context) {
    final logins = ref.watch(storeLoginsProvider).value ?? const <String, String>{};
    ref.listen(userManagementViewModelProvider, (_, next) {
      if (next.hasError) showMessage(context, '${next.error}', isError: true);
    });

    return PageScaffold(
      title: 'Akun toko',
      subtitle: 'Buat akun untuk toko pelanggan. Toko masuk dengan nomor HP dan password dari sini.',
      actions: [
        FilledButton.icon(
          onPressed: () => _edit(null),
          icon: const Icon(Icons.add_business_outlined, size: 18),
          label: const Text('Tambah toko'),
        ),
      ],
      scrollable: false,
      child: AsyncValueView(
        value: ref.watch(customersProvider),
        data: (all) {
          final q = _query.trim().toLowerCase();
          final stores = [
            for (final u in all)
              if (q.isEmpty || u.displayName.toLowerCase().contains(q) || u.phone.contains(q)) u,
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Cari nama toko atau nomor HP',
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: stores.isEmpty
                    ? EmptyState(
                        icon: Icons.storefront_outlined,
                        title: all.isEmpty ? 'Belum ada akun toko' : 'Toko tidak ditemukan',
                        message: all.isEmpty ? 'Tekan "Tambah toko" untuk membuat akun pertama.' : 'Coba kata kunci lain.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                        itemCount: stores.length,
                        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) {
                          final u = stores[i];
                          final phone = normalizePhone(u.phone);
                          return _StoreTile(
                            user: u,
                            hasLogin: phone.isNotEmpty && logins[phone] == u.uid,
                            onEdit: () => _edit(u),
                            onPassword: phone.isEmpty ? null : () => _password(u),
                            onActive: (v) => ref.read(userManagementViewModelProvider.notifier).setActive(u, v),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StoreTile extends StatelessWidget {
  const _StoreTile({
    required this.user,
    required this.hasLogin,
    required this.onEdit,
    required this.onPassword,
    required this.onActive,
  });

  final AppUser user;
  final bool hasLogin;
  final VoidCallback onEdit;
  final VoidCallback? onPassword;
  final ValueChanged<bool> onActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.tokens;
    final phone = context.deviceClass == DeviceClass.phone;
    final actions = [
      OutlinedButton.icon(onPressed: onEdit, icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Ubah')),
      OutlinedButton.icon(
        onPressed: onPassword,
        icon: const Icon(Icons.key_outlined, size: 18),
        label: Text(hasLogin ? 'Ganti password' : 'Buat password'),
      ),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Aktif', style: theme.textTheme.bodySmall),
          Switch(value: user.active, onChanged: onActive),
        ],
      ),
    ];
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: tokens.line),
      ),
      child: Flex(
        direction: phone ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment: phone ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
        spacing: AppSpacing.md,
        children: [
          Flexible(
            fit: phone ? FlexFit.loose : FlexFit.tight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Row(
                  spacing: AppSpacing.sm,
                  children: [
                    Flexible(
                      child: Text(
                        user.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(color: tokens.ink),
                      ),
                    ),
                    hasLogin
                        ? const StatusBadge('Bisa login', tone: BadgeTone.success)
                        : const StatusBadge('Belum ada password', tone: BadgeTone.warning),
                    if (!user.active) const StatusBadge('Nonaktif', tone: BadgeTone.neutral),
                  ],
                ),
                Text(
                  [
                    if (user.phone.isNotEmpty) user.phone else 'Belum ada nomor HP',
                    if (user.name.isNotEmpty && user.name != user.storeName) user.name,
                    if (user.address.isNotEmpty) user.address,
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
        ],
      ),
    );
  }
}

/// Form tambah / ubah toko. Password hanya diminta saat membuat toko baru.
class _StoreFormDialog extends ConsumerStatefulWidget {
  const _StoreFormDialog({required this.user});

  final AppUser? user;

  @override
  ConsumerState<_StoreFormDialog> createState() => _StoreFormDialogState();
}

class _StoreFormDialogState extends ConsumerState<_StoreFormDialog> {
  late final _store = TextEditingController(text: widget.user?.storeName);
  late final _owner = TextEditingController(
    text: widget.user == null || widget.user!.name == widget.user!.storeName ? '' : widget.user!.name,
  );
  late final _phone = TextEditingController(text: widget.user?.phone);
  late final _address = TextEditingController(text: widget.user?.address);
  final _password = TextEditingController();
  var _busy = false;
  var _obscure = true;
  String? _error;

  bool get _creating => widget.user == null;

  @override
  void dispose() {
    for (final c in [_store, _owner, _phone, _address, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(storeAccountRepositoryProvider);
    try {
      final user = widget.user;
      if (user == null) {
        await repo.createAccount(
          distributorId: ref.read(currentUserProvider).distributorId,
          storeName: _store.text,
          ownerName: _owner.text,
          phone: _phone.text,
          address: _address.text,
          password: _password.text,
        );
      } else {
        await repo.updateAccount(user, storeName: _store.text, ownerName: _owner.text, phone: _phone.text, address: _address.text);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Belum tersimpan. Cek koneksi internet lalu coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    InputDecoration deco(String label, {String? hint, String? helper}) =>
        InputDecoration(labelText: label, hintText: hint, helperText: helper);
    return AlertDialog(
      title: Text(_creating ? 'Tambah toko' : 'Ubah ${widget.user!.displayName}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              TextField(controller: _store, enabled: !_busy, autofocus: true, decoration: deco('Nama toko *')),
              TextField(controller: _owner, enabled: !_busy, decoration: deco('Nama pemilik / PIC')),
              TextField(
                controller: _phone,
                enabled: !_busy,
                keyboardType: TextInputType.phone,
                decoration: deco('Nomor HP *', hint: '0812xxxxxxx', helper: 'Dipakai toko untuk masuk'),
              ),
              TextField(controller: _address, enabled: !_busy, maxLines: 2, decoration: deco('Alamat')),
              if (_creating)
                TextField(
                  controller: _password,
                  enabled: !_busy,
                  obscureText: _obscure,
                  decoration: deco('Password awal *', helper: 'Minimal 4 karakter. Berikan ke toko.').copyWith(
                    suffixIcon: IconButton(
                      tooltip: _obscure ? 'Tampilkan password' : 'Sembunyikan password',
                      icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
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
              : Text(_creating ? 'Buat akun' : 'Simpan'),
        ),
      ],
    );
  }
}
