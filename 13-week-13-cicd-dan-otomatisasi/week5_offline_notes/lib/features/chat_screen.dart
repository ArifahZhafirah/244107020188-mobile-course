import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../ai/ai_cache_and_quota.dart';
import '../ai/ai_service.dart';
import '../data/local/note.dart';
import '../data/sync.dart';
import '../domain/ai_guardrails.dart';
import '../domain/search_notes.dart';
import '../pages/notes_page.dart';

final aiServiceProvider = Provider<AiService>((ref) => AiService());

final aiCacheAndQuotaProvider = Provider<AiCacheAndQuotaStore>(
  (ref) => AiCacheAndQuotaStore(),
);

enum ChatSender { user, ai }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.sender,
    required this.text,
    this.isFromCache = false,
    this.isOfflineFallback = false,
    this.isStreaming = false,
    this.sourcePrompt,
  });

  final String id;
  final ChatSender sender;
  final String text;
  final bool isFromCache;
  final bool isOfflineFallback;
  final bool isStreaming;
  final String? sourcePrompt;

  ChatMessage copyWith({
    String? text,
    bool? isFromCache,
    bool? isOfflineFallback,
    bool? isStreaming,
  }) {
    return ChatMessage(
      id: id,
      sender: sender,
      text: text ?? this.text,
      isFromCache: isFromCache ?? this.isFromCache,
      isOfflineFallback: isOfflineFallback ?? this.isOfflineFallback,
      isStreaming: isStreaming ?? this.isStreaming,
      sourcePrompt: sourcePrompt,
    );
  }
}

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<ChatMessage> _messages = [];
  StreamSubscription<String>? _streamSub;
  bool _isGenerating = false;
  bool _hasApiKey = false;
  int _usedToday = 0;

  static const List<String> _quickPrompts = [
    'Ringkas catatan saya saat ini',
    'Rekomendasi prioritas belajar hari ini',
    'Tips mencatat materi kuliah yang efektif',
  ];

  @override
  void initState() {
    super.initState();
    _loadInitialStatus();
  }

  @override
  void dispose() {
    _streamSub?.cancel();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialStatus() async {
    final aiService = ref.read(aiServiceProvider);
    final cacheStore = ref.read(aiCacheAndQuotaProvider);

    final hasKey = await aiService.hasApiKey();
    final used = await cacheStore.getUsedToday();
    if (!mounted) return;
    setState(() {
      _hasApiKey = hasKey;
      _usedToday = used;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendMessage([String? presetPrompt]) async {
    if (_isGenerating) return;

    final rawText = presetPrompt ?? _inputController.text;
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return;

    final privacy = sanitizeUserPrompt(trimmed);
    if (privacy.hasSensitiveData && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 76),
            duration: const Duration(seconds: 2),
            content: Text(
              'Data sensitif (${privacy.detectedTypes.join(', ')}) disamarkan demi privasi.',
            ),
          ),
        );
    }

    final safePrompt = privacy.sanitizedText;
    if (presetPrompt == null) {
      _inputController.clear();
    }

    setState(() {
      _messages.add(
        ChatMessage(
          id: 'u-${DateTime.now().microsecondsSinceEpoch}',
          sender: ChatSender.user,
          text: safePrompt,
        ),
      );
    });
    _scrollToBottom();

    await _requestAiAnswer(safePrompt);
  }

  Future<void> _requestAiAnswer(
    String safePrompt, {
    bool bypassCache = false,
  }) async {
    final isOffline = ref.read(forceOfflineProvider);
    if (isOffline) {
      await _showFallbackDialog(
        safePrompt,
        reason: 'Mode offline sedang aktif.',
      );
      return;
    }

    final cacheStore = ref.read(aiCacheAndQuotaProvider);
    if (!bypassCache) {
      final cached = await cacheStore.getCachedAnswer(safePrompt);
      if (cached != null) {
        if (!mounted) return;
        setState(() {
          _messages.add(
            ChatMessage(
              id: 'ai-${DateTime.now().microsecondsSinceEpoch}',
              sender: ChatSender.ai,
              text: cached,
              isFromCache: true,
              sourcePrompt: safePrompt,
            ),
          );
        });
        _scrollToBottom();
        return;
      }
    }

    final used = await cacheStore.getUsedToday();
    if (!canMakeAiRequest(used)) {
      if (!mounted) return;
      setState(() => _usedToday = used);
      await _showFallbackDialog(
        safePrompt,
        reason:
            'Batas harian ${AiPromptConfig.dailyRequestLimit} permintaan tercapai untuk menghemat biaya.',
      );
      return;
    }

    final aiService = ref.read(aiServiceProvider);
    final notes = ref.read(notesProvider).value ?? const <Note>[];
    final contextSummary = buildSafeNotesContext(notes);

    final aiMessageId = 'ai-${DateTime.now().microsecondsSinceEpoch}';
    setState(() {
      _isGenerating = true;
      _messages.add(
        ChatMessage(
          id: aiMessageId,
          sender: ChatSender.ai,
          text: '',
          isStreaming: true,
          sourcePrompt: safePrompt,
        ),
      );
    });
    _scrollToBottom();

    final completer = Completer<void>();
    var latestText = '';

    await _streamSub?.cancel();
    _streamSub = aiService
        .askStream(safePrompt, contextSummary: contextSummary)
        .listen(
          (partial) {
            latestText = partial;
            if (!mounted) return;
            setState(() {
              final index = _messages.indexWhere((m) => m.id == aiMessageId);
              if (index != -1) {
                _messages[index] = _messages[index].copyWith(text: partial);
              }
            });
            _scrollToBottom();
          },
          onError: (Object error) async {
            if (!mounted) return;
            setState(() {
              _isGenerating = false;
              _messages.removeWhere((m) => m.id == aiMessageId);
            });
            await _showFallbackDialog(safePrompt, reason: error.toString());
            if (!completer.isCompleted) completer.complete();
          },
          onDone: () async {
            if (latestText.isNotEmpty) {
              await cacheStore.saveCachedAnswer(safePrompt, latestText);
              final nextUsed = await cacheStore.incrementUsage();
              final hasKey = await aiService.hasApiKey();
              if (mounted) {
                setState(() {
                  _usedToday = nextUsed;
                  _hasApiKey = hasKey;
                  _isGenerating = false;
                  final index = _messages.indexWhere(
                    (m) => m.id == aiMessageId,
                  );
                  if (index != -1) {
                    _messages[index] = _messages[index].copyWith(
                      isStreaming: false,
                    );
                  }
                });
              }
            } else if (mounted) {
              setState(() => _isGenerating = false);
            }
            if (!completer.isCompleted) completer.complete();
          },
          cancelOnError: true,
        );

    return completer.future;
  }

  Future<void> _showFallbackDialog(
    String prompt, {
    required String reason,
  }) async {
    if (!mounted) return;
    final sanitizedReason = reason.replaceAll(
      RegExp(r'key=[^&\s,)]+'),
      'key=[DISAMARKAN]',
    );
    final missingKey = sanitizedReason.toLowerCase().contains(
      'api key tidak tersedia',
    );

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Layanan AI Sibuk'),
        content: Text(
          'Coba lagi nanti atau gunakan mode offline.\n\nKeterangan: $sanitizedReason',
        ),
        actions: [
          if (missingKey)
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                await context.push('/settings');
                await _loadInitialStatus();
              },
              child: const Text('Atur API Key'),
            ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _applyOfflineLocalFallback(prompt);
            },
            child: const Text('Mode Offline'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _requestAiAnswer(prompt, bypassCache: true);
            },
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  void _applyOfflineLocalFallback(String prompt) {
    final notes = ref.read(notesProvider).value ?? const <Note>[];
    final tokens = prompt
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 3)
        .toList();

    final matched = <Note>[];
    for (final token in tokens) {
      for (final note in filterNotes(notes, token)) {
        if (!matched.any((m) => m.id == note.id && m.title == note.title)) {
          matched.add(note);
        }
      }
    }

    final previewNotes = matched.isNotEmpty ? matched : notes.take(3).toList();
    final buffer = StringBuffer()
      ..writeln('Mode Offline aktif. Menampilkan rujukan catatan lokal:');
    if (previewNotes.isEmpty) {
      buffer.write('Belum ada catatan tersimpan di SQLite lokal.');
    } else {
      for (final note in previewNotes.take(5)) {
        buffer.writeln('• ${note.title}');
      }
    }

    setState(() {
      _messages.add(
        ChatMessage(
          id: 'offline-${DateTime.now().microsecondsSinceEpoch}',
          sender: ChatSender.ai,
          text: buffer.toString().trim(),
          isOfflineFallback: true,
          sourcePrompt: prompt,
        ),
      );
    });
    _scrollToBottom();
  }

  Future<void> _copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Jawaban AI disalin ke clipboard.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOffline = ref.watch(forceOfflineProvider);
    final remaining = (AiPromptConfig.dailyRequestLimit - _usedToday).clamp(
      0,
      AiPromptConfig.dailyRequestLimit,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten AI'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14.0),
            child: Chip(
              label: Text(
                'Kuota $remaining/${AiPromptConfig.dailyRequestLimit}',
                style: const TextStyle(fontSize: 12),
              ),
              visualDensity: VisualDensity.compact,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.key),
            tooltip: 'Pengaturan API Key',
            onPressed: () async {
              await context.push('/settings');
              await _loadInitialStatus();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (isOffline)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 10.0,
              ),
              color: Colors.deepOrange.shade50,
              child: const Row(
                children: [
                  Icon(
                    Icons.airplanemode_active,
                    color: Colors.deepOrange,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mode offline aktif — AI cloud dinonaktifkan, gunakan fallback lokal.',
                      style: TextStyle(color: Colors.deepOrange, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          if (!_hasApiKey && !isOffline)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              color: Colors.amber.shade50,
              child: Row(
                children: [
                  const Icon(
                    Icons.vpn_key_outlined,
                    color: Colors.amber,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'API Key AI belum diatur di Pengaturan.',
                      style: TextStyle(fontSize: 12, color: Colors.black87),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await context.push('/settings');
                      await _loadInitialStatus();
                    },
                    child: const Text('Atur'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _messages.isEmpty ? _buildEmptyState() : _buildMessageList(),
          ),
          if (_isGenerating)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
              child: Row(
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'AI sedang mengetik...',
                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      hintText: 'Tanya asisten tentang catatanmu...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _isGenerating ? null : () => _sendMessage(),
                  icon: const Icon(Icons.send),
                  tooltip: 'Kirim',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.auto_awesome,
              size: 56,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            const Text(
              'Asisten Catatan AI',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Ajukan pertanyaan seputar catatanmu. Jangan kirim NIK, nomor telepon, email, atau alamat pribadi.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: _quickPrompts
                  .map(
                    (prompt) => ActionChip(
                      label: Text(prompt),
                      onPressed: _isGenerating
                          ? null
                          : () => _sendMessage(prompt),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageList() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(12.0),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final msg = _messages[index];
        final isUser = msg.sender == ChatSender.user;
        final colorScheme = Theme.of(context).colorScheme;

        return RepaintBoundary(
          key: ValueKey(msg.id),
          child: Align(
            alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.8,
              ),
              margin: const EdgeInsets.symmetric(vertical: 6.0),
              padding: const EdgeInsets.all(12.0),
              decoration: BoxDecoration(
                color: isUser
                    ? colorScheme.primaryContainer
                    : colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isUser && (msg.isFromCache || msg.isOfflineFallback))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4.0),
                      child: Text(
                        msg.isOfflineFallback
                            ? 'Fallback Mode Offline'
                            : 'Dari Cache Lokal',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: msg.isOfflineFallback
                              ? Colors.deepOrange
                              : Colors.green.shade700,
                        ),
                      ),
                    ),
                  Text(
                    msg.text.isEmpty && msg.isStreaming ? '...' : msg.text,
                    style: const TextStyle(fontSize: 14, height: 1.4),
                  ),
                  if (!isUser && !msg.isStreaming && msg.text.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.copy, size: 16),
                          tooltip: 'Salin',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _copyText(msg.text),
                        ),
                        if (msg.sourcePrompt != null)
                          IconButton(
                            icon: const Icon(Icons.refresh, size: 16),
                            tooltip: 'Ulangi',
                            visualDensity: VisualDensity.compact,
                            onPressed: _isGenerating
                                ? null
                                : () => _requestAiAnswer(
                                    msg.sourcePrompt!,
                                    bypassCache: true,
                                  ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
