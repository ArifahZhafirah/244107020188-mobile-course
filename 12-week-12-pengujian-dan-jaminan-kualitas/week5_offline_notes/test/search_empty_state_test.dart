import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week5_offline_notes/data/local/note.dart';
import 'package:week5_offline_notes/pages/notes_page.dart';

void main() {
  testWidgets('Menampilkan empty state saat pencarian tidak menemukan hasil',
      (WidgetTester tester) async {
    final mockNotes = [
      Note(
        id: 1,
        title: 'Praktikum Flutter',
        body: 'Belajar Riverpod dan Clean Architecture',
        updatedAt: DateTime.now(),
      ),
      Note(
        id: 2,
        title: 'Belanja Mingguan',
        body: 'Sayur, buah, dan susu',
        updatedAt: DateTime.now(),
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notesProvider.overrideWith((ref) => mockNotes),
          dirtyCountProvider.overrideWith((ref) => 0),
        ],
        child: const MaterialApp(
          home: NotesPage(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // 1. Kondisi Awal: Catatan ditampilkan dan icon search_off belum ada
    expect(find.text('Praktikum Flutter'), findsOneWidget);
    expect(find.text('Belanja Mingguan'), findsOneWidget);
    expect(find.byIcon(Icons.search_off), findsNothing);

    // 2. Ketik kata kunci yang tidak ada pada judul catatan
    final searchField = find.byType(TextField);
    expect(searchField, findsOneWidget);
    await tester.enterText(searchField, 'flutter-tak-ada');
    await tester.pumpAndSettle();

    // 3. Verifikasi Empty State: List hilang, icon search_off dan pesan muncul
    expect(find.text('Praktikum Flutter'), findsNothing);
    expect(find.text('Belanja Mingguan'), findsNothing);
    expect(find.byIcon(Icons.search_off), findsOneWidget);
    expect(
      find.text('Tidak ada catatan dengan judul "flutter-tak-ada"'),
      findsOneWidget,
    );

    // 4. Tekan tombol clear (Icons.clear) pada suffix icon
    final clearButton = find.byIcon(Icons.clear);
    expect(clearButton, findsOneWidget);
    await tester.tap(clearButton);
    await tester.pumpAndSettle();

    // 5. Verifikasi Catatan Kembali: Semua catatan muncul kembali
    expect(find.text('Praktikum Flutter'), findsOneWidget);
    expect(find.text('Belanja Mingguan'), findsOneWidget);
    expect(find.byIcon(Icons.search_off), findsNothing);
  });
}
