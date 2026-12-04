import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:week5_offline_notes/ai/ai_service.dart';
import 'package:week5_offline_notes/data/local/note.dart';
import 'package:week5_offline_notes/domain/ai_guardrails.dart';

class InMemorySecureKeyStore implements SecureKeyStore {
  final Map<String, String> _store = {};

  @override
  Future<void> delete(String key) async => _store.remove(key);

  @override
  Future<String?> read(String key) async => _store[key];

  @override
  Future<void> write(String key, String value) async => _store[key] = value;
}

void main() {
  group('AI Guardrails (Domain)', () {
    test('menyaring NIK, telepon, dan email dari prompt pengguna', () {
      final result = sanitizeUserPrompt(
        'Tolong cek NIK 3573012345678901, HP 081234567890, email mhs@polinema.ac.id',
      );

      expect(result.hasSensitiveData, isTrue);
      expect(
        result.detectedTypes,
        containsAll(['NIK', 'Nomor Telepon', 'Email']),
      );
      expect(result.sanitizedText, contains('[NIK_DISAMARKAN]'));
      expect(result.sanitizedText, contains('[TELEPON_DISAMARKAN]'));
      expect(result.sanitizedText, contains('[EMAIL_DISAMARKAN]'));
      expect(result.sanitizedText, isNot(contains('3573012345678901')));
      expect(result.sanitizedText, isNot(contains('081234567890')));
    });

    test(
      'buildSafeNotesContext menyusun konteks anonim tanpa data sensitif',
      () {
        final notes = [
          Note(
            id: 1,
            title: 'Jadwal Kuliah Senin',
            body: 'Hubungi 081298765432 untuk ruang lab',
            updatedAt: DateTime(2026, 10, 26),
          ),
        ];

        final context = buildSafeNotesContext(notes);
        expect(context, contains('Jadwal Kuliah Senin'));
        expect(context, contains('[TELEPON_DISAMARKAN]'));
        expect(context, isNot(contains('081298765432')));
      },
    );

    test('pembatasan kuota harian mengizinkan < 20 dan menolak >= 20', () {
      expect(canMakeAiRequest(0), isTrue);
      expect(canMakeAiRequest(19), isTrue);
      expect(canMakeAiRequest(20), isFalse);
    });
  });

  group('AiService', () {
    test('melempar AiServiceException bila API key belum tersedia', () async {
      final store = InMemorySecureKeyStore();
      final service = AiService(keyStore: store);

      await expectLater(
        service.ask('Halo AI'),
        throwsA(
          isA<AiServiceException>().having(
            (e) => e.message,
            'message',
            contains('API key tidak tersedia'),
          ),
        ),
      );
    });

    test(
      'mengembalikan jawaban teks pada respons 200 dan gagal pada 500',
      () async {
        final store = InMemorySecureKeyStore();
        await store.write(AiService.apiKeyStorageKey, 'dummy-key-123');

        final successClient = MockClient((request) async {
          expect(request.url.queryParameters['key'], 'dummy-key-123');
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text':
                            'Besok ada kuliah Pemrograman Mobile pukul 08.00.',
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final service = AiService(keyStore: store, client: successClient);
        final answer = await service.ask('Jadwal besok?');
        expect(answer, 'Besok ada kuliah Pemrograman Mobile pukul 08.00.');

        final failClient = MockClient((_) async => http.Response('error', 500));
        final failService = AiService(keyStore: store, client: failClient);
        await expectLater(
          failService.ask('Jadwal besok?'),
          throwsA(
            isA<AiServiceException>().having(
              (e) => e.statusCode,
              'statusCode',
              500,
            ),
          ),
        );
      },
    );

    test(
      'askStream memancarkan potongan teks bertahap hingga selesai',
      () async {
        final store = InMemorySecureKeyStore();
        await store.write(AiService.apiKeyStorageKey, 'dummy-key-123');

        final client = MockClient((_) async {
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'Halo mahasiswa Polinema'},
                    ],
                  },
                },
              ],
            }),
            200,
          );
        });

        final service = AiService(keyStore: store, client: client);
        final chunks = await service
            .askStream('Sapa saya', chunkDelay: Duration.zero)
            .toList();

        expect(chunks, ['Halo', 'Halo mahasiswa', 'Halo mahasiswa Polinema']);
      },
    );

    test(
      'otomatis mencari model aktif lewat ListModels saat mendapat 404',
      () async {
        final store = InMemorySecureKeyStore();
        await store.write(AiService.apiKeyStorageKey, 'dummy-key-123');

        final client = MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path.contains('gemini-2.5-flash')) {
            return http.Response('Model not found', 404);
          }
          if (request.method == 'GET' && request.url.path.endsWith('/models')) {
            return http.Response(
              jsonEncode({
                'models': [
                  {
                    'name': 'models/gemini-3.8-flash',
                    'supportedGenerationMethods': ['generateContent'],
                  },
                ],
              }),
              200,
            );
          }
          if (request.method == 'POST' &&
              request.url.path.contains('gemini-3.8-flash')) {
            return http.Response(
              jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': 'Berhasil dari model aktif!'},
                      ],
                    },
                  },
                ],
              }),
              200,
            );
          }
          return http.Response('Unexpected request', 400);
        });

        final service = AiService(keyStore: store, client: client);
        final answer = await service.ask('Halo');
        expect(answer, 'Berhasil dari model aktif!');
      },
    );

    test(
      'berpindah ke model cadangan lain bila model pertama membalas 503',
      () async {
        final store = InMemorySecureKeyStore();
        await store.write(AiService.apiKeyStorageKey, 'dummy-key-123');

        final client = MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path.contains('gemini-2.5-flash:')) {
            return http.Response('High demand', 503);
          }
          if (request.method == 'GET' && request.url.path.endsWith('/models')) {
            return http.Response(
              jsonEncode({
                'models': [
                  {
                    'name': 'models/gemini-2.5-flash',
                    'supportedGenerationMethods': ['generateContent'],
                  },
                  {
                    'name': 'models/gemini-2.5-flash-lite',
                    'supportedGenerationMethods': ['generateContent'],
                  },
                ],
              }),
              200,
            );
          }
          if (request.method == 'POST' &&
              request.url.path.contains('gemini-2.5-flash-lite')) {
            return http.Response(
              jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': 'Halo dari model cadangan!'},
                      ],
                    },
                  },
                ],
              }),
              200,
            );
          }
          return http.Response('Unexpected request', 400);
        });

        final service = AiService(keyStore: store, client: client);
        final answer = await service.ask('Halo');
        expect(answer, 'Halo dari model cadangan!');
      },
    );
  });
}
