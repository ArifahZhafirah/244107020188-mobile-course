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
  AiService({SecureKeyStore? keyStore, http.Client? client, String? apiUrl})
    : _keyStore = keyStore ?? const FlutterSecureKeyStore(),
      _client = client ?? http.Client(),
      _apiUrl = apiUrl ?? _defaultApiUrl;

  static const String apiKeyStorageKey = 'ai_api_key';
  static const String _defaultApiUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';
  static const String _modelsListUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';

  final SecureKeyStore _keyStore;
  final http.Client _client;
  final String _apiUrl;
  String? _resolvedApiUrl;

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

    final cleanKey = apiKey.trim();
    final promptText = _composeUserContent(question, contextSummary);
    final payload = jsonEncode({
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
      'generationConfig': {'temperature': 0.4, 'maxOutputTokens': 1024},
    });

    final targetUrl = _resolvedApiUrl ?? _apiUrl;
    var response = await _postGenerateContent(targetUrl, cleanKey, payload);

    // Jika model default tidak ditemukan (404) atau sedang padat (503/429),
    // coba model aktif lain dari ListModels agar user tetap mendapat jawaban.
    if (response.statusCode == 404 ||
        response.statusCode == 503 ||
        response.statusCode == 429) {
      final candidateUrls = await _discoverGenerateContentUrls(cleanKey);
      for (final candidateUrl in candidateUrls) {
        if (candidateUrl == targetUrl) continue;
        final retryResponse = await _postGenerateContent(
          candidateUrl,
          cleanKey,
          payload,
        );
        response = retryResponse;
        if (retryResponse.statusCode == 200) {
          _resolvedApiUrl = candidateUrl;
          break;
        }
        if (retryResponse.statusCode != 404 &&
            retryResponse.statusCode != 503 &&
            retryResponse.statusCode != 429) {
          break;
        }
      }
    }

    if (response.statusCode == 200) {
      return _extractTextFromResponse(response.body);
    }

    final detail = _extractApiErrorMessage(response.body);
    throw AiServiceException(
      detail == null
          ? 'Gagal memanggil AI API: ${response.statusCode}'
          : 'Gagal memanggil AI API: ${response.statusCode} ($detail)',
      statusCode: response.statusCode,
    );
  }

  Future<http.Response> _postGenerateContent(
    String baseUrl,
    String apiKey,
    String payload,
  ) {
    final uri = Uri.parse('$baseUrl?key=$apiKey');
    return _client
        .post(uri, headers: {'Content-Type': 'application/json'}, body: payload)
        .timeout(const Duration(seconds: 20));
  }

  Future<List<String>> _discoverGenerateContentUrls(String apiKey) async {
    try {
      final uri = Uri.parse('$_modelsListUrl?key=$apiKey');
      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return const [];

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final models = data['models'] as List<dynamic>? ?? const [];

      final candidates = <String>[];
      for (final item in models) {
        if (item is! Map<String, dynamic>) continue;
        final name = item['name'] as String?;
        final methods =
            (item['supportedGenerationMethods'] as List<dynamic>?)
                ?.cast<String>() ??
            const <String>[];
        if (name == null || !methods.contains('generateContent')) continue;

        final lower = name.toLowerCase();
        if (!lower.contains('gemini') ||
            lower.contains('embedding') ||
            lower.contains('tts') ||
            lower.contains('image') ||
            lower.contains('robotics') ||
            lower.contains('computer-use')) {
          continue;
        }
        candidates.add(name);
      }

      if (candidates.isEmpty) return const [];

      candidates.sort((a, b) => _modelPriority(b).compareTo(_modelPriority(a)));
      return candidates
          .take(4)
          .map(
            (name) =>
                'https://generativelanguage.googleapis.com/v1beta/$name:generateContent',
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  int _modelPriority(String modelName) {
    final lower = modelName.toLowerCase();
    var score = 0;
    if (lower.contains('flash')) score += 40;
    if (!lower.contains('preview') && !lower.contains('exp')) score += 20;
    if (lower.contains('lite')) score += 10;
    if (lower.contains('pro')) score += 5;
    return score;
  }

  /// Menghasilkan stream teks bertahap untuk mendukung UX streaming di UI.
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
    _resolvedApiUrl = null;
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
    _resolvedApiUrl = null;
    await _keyStore.delete(apiKeyStorageKey);
  }

  String _composeUserContent(String question, String? contextSummary) {
    if (contextSummary == null || contextSummary.trim().isEmpty) {
      return question;
    }
    return '$contextSummary\n\nPertanyaan pengguna: $question';
  }

  String? _extractApiErrorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is Map<String, dynamic>) {
          final msg = error['message'] as String?;
          if (msg != null && msg.trim().isNotEmpty) return msg.trim();
        }
      }
    } catch (_) {}
    return null;
  }

  String _extractTextFromResponse(String body) {
    final data = jsonDecode(body) as Map<String, dynamic>;
    final candidates = data['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw const AiServiceException('Respons AI kosong atau diblokir.');
    }

    final content =
        (candidates.first as Map<String, dynamic>)['content']
            as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) {
      throw const AiServiceException('Format respons AI tidak valid.');
    }

    final buffer = StringBuffer();
    for (final part in parts) {
      if (part is! Map<String, dynamic>) continue;
      if (part['thought'] == true) continue;
      final text = part['text'] as String?;
      if (text != null && text.trim().isNotEmpty) {
        if (buffer.isNotEmpty) buffer.write('\n');
        buffer.write(text.trim());
      }
    }

    if (buffer.isEmpty) {
      throw const AiServiceException('Teks jawaban AI kosong.');
    }
    return buffer.toString();
  }
}
