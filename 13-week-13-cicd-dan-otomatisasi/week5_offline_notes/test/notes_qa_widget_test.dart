import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week5_offline_notes/pages/notes_page.dart';

import 'note_service_fake_repo_test.dart';

void main() {
  group('NotesPage QA Widget Tests', () {
    testWidgets('menampilkan pesan error saat repository gagal memuat data', (
      WidgetTester tester,
    ) async {
      final failingRepo = FakeNoteRepository(
        error: Exception('Database tidak tersedia'),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [noteRepositoryProvider.overrideWithValue(failingRepo)],
          child: const MaterialApp(home: NotesPage()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.textContaining('Database tidak tersedia'), findsOneWidget);
    });

    testWidgets(
      'menolak input judul kosong dan menyimpan catatan baru saat input valid',
      (WidgetTester tester) async {
        final fakeRepo = FakeNoteRepository();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [noteRepositoryProvider.overrideWithValue(fakeRepo)],
            child: const MaterialApp(home: NotesPage()),
          ),
        );

        await tester.pumpAndSettle();

        // Kondisi awal kosong
        expect(find.text('Belum ada catatan.'), findsOneWidget);

        // Buka dialog tambah catatan
        await tester.tap(find.byKey(const Key('add-note-fab')));
        await tester.pumpAndSettle();

        // Uji input tidak valid (hanya spasi)
        await tester.enterText(
          find.byKey(const Key('note-title-field')),
          '   ',
        );
        await tester.tap(find.byKey(const Key('save-note-button')));
        await tester.pumpAndSettle();

        expect(find.text('Judul catatan tidak boleh kosong'), findsOneWidget);
        expect(find.byKey(const Key('note-title-field')), findsOneWidget);

        // Uji input valid
        await tester.enterText(
          find.byKey(const Key('note-title-field')),
          'Baca materi Minggu 12',
        );
        await tester.enterText(
          find.byKey(const Key('note-body-field')),
          'Susun test suite unit, widget, dan integrasi',
        );
        await tester.tap(find.byKey(const Key('save-note-button')));
        await tester.pumpAndSettle();

        expect(find.text('Baca materi Minggu 12'), findsOneWidget);
        expect(find.text('1 catatan belum tersinkron'), findsOneWidget);
      },
    );
  });
}
