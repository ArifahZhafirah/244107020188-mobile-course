import '../data/local/note.dart';

/// Konfigurasi prompt dan batasan privasi/biaya untuk integrasi AI.
/// Layer domain murni: bebas dari Flutter, HTTP, dan SQLite.
class AiPromptConfig {
  static const int dailyRequestLimit = 20;

  static const String systemPrompt =
      'Kamu adalah asisten catatan dan kampus yang ramah. '
      'Jawab dalam Bahasa Indonesia yang jelas dan ringkas, maksimal 3 kalimat. '
      'Gunakan konteks daftar catatan lokal bila relevan. '
      'Jangan pernah meminta, menyimpan, atau mengulang data pribadi sensitif '
      'seperti NIK, nomor telepon, email, atau alamat.';
}

class PrivacyCheckResult {
  const PrivacyCheckResult({
    required this.sanitizedText,
    required this.detectedTypes,
  });

  final String sanitizedText;
  final List<String> detectedTypes;

  bool get hasSensitiveData => detectedTypes.isNotEmpty;
}

/// Menyaring data sensitif (NIK, nomor telepon, email, alamat)
/// sebelum prompt dikirim ke layanan AI eksternal.
PrivacyCheckResult sanitizeUserPrompt(String input) {
  var result = input.trim();
  final detected = <String>[];

  final nikRegex = RegExp(r'\b\d{16}\b');
  if (nikRegex.hasMatch(result)) {
    result = result.replaceAll(nikRegex, '[NIK_DISAMARKAN]');
    detected.add('NIK');
  }

  final phoneRegex = RegExp(r'(?:\+62|62|0)8\d{7,12}\b');
  if (phoneRegex.hasMatch(result)) {
    result = result.replaceAll(phoneRegex, '[TELEPON_DISAMARKAN]');
    detected.add('Nomor Telepon');
  }

  final emailRegex = RegExp(
    r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b',
  );
  if (emailRegex.hasMatch(result)) {
    result = result.replaceAll(emailRegex, '[EMAIL_DISAMARKAN]');
    detected.add('Email');
  }

  final addressRegex = RegExp(
    r'(?:alamat|domisili)\s*:\s*[^\n]+',
    caseSensitive: false,
  );
  if (addressRegex.hasMatch(result)) {
    result = result.replaceAll(addressRegex, '[ALAMAT_DISAMARKAN]');
    detected.add('Alamat');
  }

  return PrivacyCheckResult(sanitizedText: result, detectedTypes: detected);
}

/// Menyusun ringkasan konteks anonim dari catatan lokal untuk memperkaya prompt.
String buildSafeNotesContext(List<Note> notes, {int maxNotes = 5}) {
  if (notes.isEmpty) return '';

  final lines = notes
      .take(maxNotes)
      .map((note) {
        final safeTitle = sanitizeUserPrompt(note.title).sanitizedText;
        final cleanBody = note.body.trim().replaceAll(RegExp(r'\s+'), ' ');
        final snippet = cleanBody.length > 60
            ? '${cleanBody.substring(0, 60)}...'
            : cleanBody;
        final safeSnippet = sanitizeUserPrompt(snippet).sanitizedText;
        return safeSnippet.isEmpty
            ? '- $safeTitle'
            : '- $safeTitle: $safeSnippet';
      })
      .join('\n');

  return 'Konteks judul catatan pengguna (anonim):\n$lines';
}

String normalizeAiCacheKey(String prompt) {
  return prompt.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}

bool canMakeAiRequest(
  int usedToday, {
  int dailyLimit = AiPromptConfig.dailyRequestLimit,
}) {
  return usedToday < dailyLimit;
}
