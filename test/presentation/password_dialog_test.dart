import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpos/features/auth/presentation/widgets/password_dialog.dart';

void main() {
  Future<void> open(WidgetTester tester, Future<String?> Function(PasswordInput) onSubmit) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => PasswordDialog.show(context, title: 'Masuk sebagai Owner', onSubmit: onSubmit),
            child: const Text('buka'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'rahasia');
  }

  testWidgets('loading selama diproses, lalu dialog tertutup bila berhasil', (tester) async {
    final done = Completer<String?>();
    await open(tester, (_) => done.future);
    await tester.tap(find.text('Masuk'));
    await tester.pump();
    expect(find.text('Memeriksa…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    done.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Masuk sebagai Owner'), findsNothing);
  });

  testWidgets('password salah: dialog tetap terbuka dan menampilkan pesan', (tester) async {
    await open(tester, (_) async => 'Password salah.');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Password salah.'), findsOneWidget);
    expect(find.text('Masuk sebagai Owner'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });
}
