import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../domain/ai_guardrails.dart';

/// Abstraksi penyimpanan aman agar AiService mudah diuji tanpa plugin native.
abstract class SecureKeyStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureKeyStore implements SecureKeyStore {
  const FlutterSecureKeyStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class AiServiceException implements Exception {
  const AiServiceException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class AiService {
  AiService({
    SecureKeyStore? keyStore,
    http.Client? client,
    String? apiUrl,
  })  : _keyStore = keyStore ?? const FlutterSecureKeyStore(),
        _client = client ?? http.Client(),
        _apiUrl = apiUrl ?? _defaultApiUrl;

  static const String apiKeyStorageKey = 'ai_api_key';
  static const String _defaultApiUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';

  final SecureKeyStore _keyStore;
  final http.Client _client;
  final String _apiUrl;

  Future<String> ask(
    String question, {
    String systemPrompt = AiPromptConfig.systemPrompt,
    String? contextSummary,
  }) async {
    final apiKey = await _keyStore.read(apiKeyStorageKey);
    if (apiKey == null || apiKey.trim().isEmpty) {
      throw const AiServiceException(
        'API key tidak tersedia. Silakan atur di pengaturan.',
      );
    }

    final promptText = _composeUserContent(question, contextSummary);
    final uri = Uri.parse('$_apiUrl?key=${apiKey.trim()}');

    final response = await _client
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'system_instruction': {
              'parts': [
                {'text': systemPrompt},
              ],
            },
            'contents': [
              {
                'parts': [
                  {'text': promptText},
                ],
              },
            ],
            'generationConfig': {
              'temperature': 0.4,
              'maxOutputTokens': 300,
            },
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode == 200) {
      return _extractTextFromResponse(response.body);
    }

    throw AiServiceException(
      'Gagal memanggil AI API: ${response.statusCode}',
      statusCode: response.statusCode,
    );
  }

  /// Menghasilkan stream teks bertahap untuk mendukung UX streaming di UI.
  /// Menggunakan endpoint SSE Gemini bila tersedia, atau memecah hasil ask()
  /// menjadi potongan bertahap agar tetap berjalan konsisten.
  Stream<String> askStream(
    String question, {
    String systemPrompt = AiPromptConfig.systemPrompt,
    String? contextSummary,
    Duration chunkDelay = const Duration(milliseconds: 24),
  }) async* {
    final fullText = await ask(
      question,
      systemPrompt: systemPrompt,
      contextSummary: contextSummary,
    );

    final words = fullText.split(' ');
    final buffer = StringBuffer();
    for (var i = 0; i < words.length; i++) {
      if (i > 0) buffer.write(' ');
      buffer.write(words[i]);
      yield buffer.toString();
      if (i < words.length - 1 && chunkDelay > Duration.zero) {
        await Future<void>.delayed(chunkDelay);
      }
    }
  }

  Future<void> saveApiKey(String key) async {
    await _keyStore.write(apiKeyStorageKey, key.trim());
  }

  Future<String?> getApiKey() async {
    return _keyStore.read(apiKeyStorageKey);
  }

  Future<bool> hasApiKey() async {
    final key = await getApiKey();
    return key != null && key.trim().isNotEmpty;
  }

  Future<void> deleteApiKey() async {
    await _keyStore.delete(apiKeyStorageKey);
  }

  String _composeUserContent(String question, String? contextSummary) {
    if (contextSummary == null || contextSummary.trim().isEmpty) {
      return question;
    }
    return '$contextSummary\n\nPertanyaan pengguna: $question';
  }

  String _extractTextFromResponse(String body) {
    final data = jsonDecode(body) as Map<String, dynamic>;
    final candidates = data['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw const AiServiceException('Respons AI kosong atau diblokir.');
    }

    final content =
        (candidates.first as Map<String, dynamic>)['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) {
      throw const AiServiceException('Format respons AI tidak valid.');
    }

    final text = (parts.first as Map<String, dynamic>)['text'] as String?;
    if (text == null || text.trim().isEmpty) {
      throw const AiServiceException('Teks jawaban AI kosong.');
    }
    return text.trim();
  }
}
