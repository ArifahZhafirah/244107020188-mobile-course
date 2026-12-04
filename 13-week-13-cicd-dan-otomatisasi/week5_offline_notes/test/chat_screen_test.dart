import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:week5_offline_notes/ai/ai_service.dart';
import 'package:week5_offline_notes/data/local/note.dart';
import 'package:week5_offline_notes/features/chat_screen.dart';
import 'package:week5_offline_notes/pages/notes_page.dart';
import 'package:week5_offline_notes/pages/settings_page.dart';

class _FakeSecureStore implements SecureKeyStore {
  _FakeSecureStore([this.initialKey]);
  String? initialKey;

  @override
  Future<void> delete(String key) async => initialKey = null;

  @override
  Future<String?> read(String key) async => initialKey;

  @override
  Future<void> write(String key, String value) async => initialKey = value;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  final sampleNotes = [
    Note(
      id: 1,
      title: 'Tugas Pemrograman Mobile',
      body: 'Integrasi fitur AI pada week 10',
      updatedAt: DateTime(2026, 10, 26),
    ),
    Note(
      id: 2,
      title: 'Belanja Kebutuhan Kos',
      body: 'Beras, telur, kopi',
      updatedAt: DateTime(2026, 10, 25),
    ),
  ];

  testWidgets(
    'ChatScreen menampilkan empty state, menyaring PII, dan menggunakan cache lokal',
    (WidgetTester tester) async {
      var apiCalls = 0;
      final fakeStore = _FakeSecureStore('test-key');
      final mockClient = MockClient((request) async {
        apiCalls++;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': 'Fokus kerjakan Tugas Pemrograman Mobile terlebih dahulu.',
                    },
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesProvider.overrideWith((ref) => sampleNotes),
            dirtyCountProvider.overrideWith((ref) => 0),
            aiServiceProvider.overrideWithValue(
              AiService(keyStore: fakeStore, client: mockClient),
            ),
          ],
          child: const MaterialApp(home: ChatScreen()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Asisten Catatan AI'), findsOneWidget);
      expect(find.text('Kuota 20/20'), findsOneWidget);

      // Kirim prompt mengandung nomor HP untuk menguji penyamaran PII
      await tester.enterText(
        find.byType(TextField),
        'Prioritas tugas? Hubungi 081234567890',
      );
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();

      expect(
        find.text('Prioritas tugas? Hubungi [TELEPON_DISAMARKAN]'),
        findsOneWidget,
      );
      expect(
        find.text('Fokus kerjakan Tugas Pemrograman Mobile terlebih dahulu.'),
        findsOneWidget,
      );
      expect(apiCalls, 1);
      expect(find.text('Kuota 19/20'), findsOneWidget);

      // Kirim pertanyaan identik lagi -> harus mengambil dari cache lokal
      await tester.enterText(
        find.byType(TextField),
        'Prioritas tugas? Hubungi 081234567890',
      );
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();

      expect(apiCalls, 1);
      expect(find.text('Dari Cache Lokal'), findsOneWidget);
    },
  );

  testWidgets(
    'ChatScreen menampilkan dialog fallback Layanan AI Sibuk dan Mode Offline',
    (WidgetTester tester) async {
      final fakeStore = _FakeSecureStore('test-key');
      final failingClient = MockClient(
        (_) async => http.Response('Service Unavailable', 503),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notesProvider.overrideWith((ref) => sampleNotes),
            dirtyCountProvider.overrideWith((ref) => 0),
            aiServiceProvider.overrideWithValue(
              AiService(keyStore: fakeStore, client: failingClient),
            ),
          ],
          child: const MaterialApp(home: ChatScreen()),
        ),
      );

      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'tugas mobile');
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();

      // Dialog fallback sesuai jobsheet
      expect(find.text('Layanan AI Sibuk'), findsOneWidget);
      expect(find.text('Mode Offline'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      // Pilih Mode Offline untuk fallback ke catatan SQLite lokal
      await tester.tap(find.text('Mode Offline'));
      await tester.pumpAndSettle();

      expect(find.text('Fallback Mode Offline'), findsOneWidget);
      expect(find.textContaining('Tugas Pemrograman Mobile'), findsOneWidget);
    },
  );

  testWidgets(
    'SettingsPage menyimpan API key lewat dialog tanpa error animasi',
    (WidgetTester tester) async {
      final fakeStore = _FakeSecureStore();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            aiServiceProvider.overrideWithValue(AiService(keyStore: fakeStore)),
          ],
          child: const MaterialApp(home: SettingsPage()),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Belum diatur (ketuk untuk mengisi)'), findsOneWidget);

      await tester.tap(find.text('API Key Asisten AI'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'AIzaDummyTestKey123');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(fakeStore.initialKey, 'AIzaDummyTestKey123');
      expect(
        find.text('Tersimpan aman di flutter_secure_storage'),
        findsOneWidget,
      );
    },
  );
}
