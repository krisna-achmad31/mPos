import 'package:flutter/material.dart';

/// Dialog masuk toko: nomor HP + password, dengan loading dan pesan salah di dalam dialog.
class StoreLoginDialog extends StatefulWidget {
  const StoreLoginDialog({super.key, required this.distributorName, required this.onSubmit});

  final String distributorName;

  /// Mengembalikan pesan kesalahan, atau null bila berhasil (dialog ditutup).
  final Future<String?> Function(String phone, String password) onSubmit;

  static Future<bool?> show(
    BuildContext context, {
    required String distributorName,
    required Future<String?> Function(String phone, String password) onSubmit,
  }) =>
      showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => StoreLoginDialog(distributorName: distributorName, onSubmit: onSubmit),
      );

  @override
  State<StoreLoginDialog> createState() => _StoreLoginDialogState();
}

class _StoreLoginDialogState extends State<StoreLoginDialog> {
  final _phone = TextEditingController();
  final _password = TextEditingController();
  var _obscure = true;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_phone.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Isi nomor HP dan password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSubmit(_phone.text, _password.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Masuk sebagai toko'),
      content: SizedBox(
        width: 360,
        child: AutofillGroup(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text(
                'Pakai nomor HP dan password yang diberikan ${widget.distributorName}.',
                style: theme.textTheme.bodySmall,
              ),
              TextField(
                key: const Key('store-phone'),
                controller: _phone,
                enabled: !_busy,
                autofocus: true,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Nomor HP', hintText: '0812xxxxxxx'),
              ),
              TextField(
                key: const Key('store-password'),
                controller: _password,
                enabled: !_busy,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Tampilkan password' : 'Sembunyikan password',
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              if (_error != null) Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              Text(
                'Lupa password? Hubungi distributor untuk dibuatkan password baru.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('Batal')),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    Text('Memeriksa…'),
                  ],
                )
              : const Text('Masuk'),
        ),
      ],
    );
  }
}
