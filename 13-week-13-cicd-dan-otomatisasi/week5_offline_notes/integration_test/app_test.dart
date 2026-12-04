import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:week5_offline_notes/main.dart' as app;
import 'package:week5_offline_notes/widgets/note_tile.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('pengguna dapat menambah dan mencari catatan pada alur utama', (
    WidgetTester tester,
  ) async {
    app.main();
    await tester.pumpAndSettle();

    // 1. Buka dialog tambah catatan
    await tester.tap(find.byKey(const Key('add-note-fab')));
    await tester.pumpAndSettle();

    // 2. Uji validasi kosong dulu
    await tester.tap(find.byKey(const Key('save-note-button')));
    await tester.pumpAndSettle();
    expect(find.text('Judul catatan tidak boleh kosong'), findsOneWidget);

    // 3. Masukkan catatan valid unik dan simpan
    final uniqueTitle = 'Tugas QA ${DateTime.now().millisecondsSinceEpoch}';
    await tester.enterText(
      find.byKey(const Key('note-title-field')),
      uniqueTitle,
    );
    await tester.enterText(
      find.byKey(const Key('note-body-field')),
      'Integration test end-to-end',
    );
    await tester.tap(find.byKey(const Key('save-note-button')));
    await tester.pumpAndSettle();

    // 4. Pastikan catatan baru tampil di daftar
    expect(find.text(uniqueTitle), findsOneWidget);

    // 5. Cari catatan melalui kolom pencarian
    await tester.enterText(
      find.byKey(const Key('notes-search-field')),
      uniqueTitle,
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(NoteTile),
        matching: find.text(uniqueTitle),
      ),
      findsOneWidget,
    );
  });
}
