import 'package:flutter/material.dart';

import '../../domain/services/role_password.dart';

/// Isian dialog password. [current] kosong bila tidak diminta.
typedef PasswordInput = ({String current, String password});

/// Dialog password: masuk (satu isian), buat baru (password + konfirmasi),
/// atau ganti (password lama + baru + konfirmasi).
class PasswordDialog extends StatefulWidget {
  const PasswordDialog({
    super.key,
    required this.title,
    this.message,
    this.askCurrent = false,
    this.confirm = false,
    this.submitLabel = 'Masuk',
  });

  final String title;
  final String? message;
  final bool askCurrent;

  /// true = password baru: minta konfirmasi dan cek panjang minimal.
  final bool confirm;
  final String submitLabel;

  static Future<PasswordInput?> show(
    BuildContext context, {
    required String title,
    String? message,
    bool askCurrent = false,
    bool confirm = false,
    String submitLabel = 'Masuk',
  }) =>
      showDialog<PasswordInput>(
        context: context,
        builder: (_) => PasswordDialog(
          title: title,
          message: message,
          askCurrent: askCurrent,
          confirm: confirm,
          submitLabel: submitLabel,
        ),
      );

  @override
  State<PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<PasswordDialog> {
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _obscure = true;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    final error = widget.confirm
        ? RolePassword.validate(_password.text, confirm: _confirm.text)
        : (_password.text.isEmpty ? 'Password wajib diisi.' : null);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop((current: _current.text, password: _password.text));
  }

  Widget _field(TextEditingController c, String label, {bool autofocus = false, bool last = false}) => TextField(
        controller: c,
        autofocus: autofocus,
        obscureText: _obscure,
        autofillHints: const [AutofillHints.password],
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onSubmitted: last ? (_) => _submit() : null,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: IconButton(
            tooltip: _obscure ? 'Tampilkan password' : 'Sembunyikan password',
            icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (widget.message != null) Text(widget.message!, style: theme.textTheme.bodySmall),
            if (widget.askCurrent) _field(_current, 'Password saat ini', autofocus: true),
            _field(
              _password,
              widget.confirm ? 'Password baru' : 'Password',
              autofocus: !widget.askCurrent,
              last: !widget.confirm,
            ),
            if (widget.confirm) _field(_confirm, 'Ulangi password baru', last: true),
            if (_error != null) Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Batal')),
        FilledButton(onPressed: _submit, child: Text(widget.submitLabel)),
      ],
    );
  }
}
