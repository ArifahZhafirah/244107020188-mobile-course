import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/prefs.dart';
import '../data/sync.dart';
import '../features/chat_screen.dart';

final prefsRepositoryProvider = Provider((ref) => PrefsRepository());

final darkModeProvider =
    AsyncNotifierProvider<DarkModeNotifier, bool>(DarkModeNotifier.new);

class DarkModeNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => ref.watch(prefsRepositoryProvider).getDarkMode();

  Future<void> toggle() async {
    final next = !(state.value ?? false);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await ref.read(prefsRepositoryProvider).setDarkMode(next);
      return next;
    });
  }
}

final lastOpenedProvider = FutureProvider<String?>((ref) async {
  return ref.watch(prefsRepositoryProvider).getLastOpened();
});

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _hasApiKey = false;

  @override
  void initState() {
    super.initState();
    _refreshApiKeyStatus();
  }

  Future<void> _refreshApiKeyStatus() async {
    final hasKey = await ref.read(aiServiceProvider).hasApiKey();
    if (!mounted) return;
    setState(() => _hasApiKey = hasKey);
  }

  Future<void> _showApiKeyDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _ApiKeyDialog(
        hasApiKey: _hasApiKey,
        onSave: (value) => ref.read(aiServiceProvider).saveApiKey(value),
        onDelete: () => ref.read(aiServiceProvider).deleteApiKey(),
      ),
    );
    if (!mounted || saved == null) return;
    await _refreshApiKeyStatus();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved
              ? 'API Key berhasil disimpan di Secure Storage.'
              : 'API Key dihapus dari Secure Storage.',
        ),
      ),
    );
  }

  String _formatDateTime(String? isoString) {
    if (isoString == null) return 'Belum pernah dibuka';
    try {
      final dt = DateTime.parse(isoString);
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return isoString;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = ref.watch(darkModeProvider);
    final lastOpenedAsync = ref.watch(lastOpenedProvider);
    final isOffline = ref.watch(forceOfflineProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
      ),
      body: ListView(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.dark_mode),
            title: const Text('Tema gelap'),
            subtitle: const Text('Disimpan dengan SharedPreferences'),
            value: isDarkMode.value ?? false,
            onChanged: isDarkMode.isLoading
                ? null
                : (value) => ref.read(darkModeProvider.notifier).toggle(),
          ),
          const Divider(height: 1),
          SwitchListTile(
            secondary: const Icon(Icons.airplanemode_active),
            title: const Text('Mode offline'),
            subtitle: const Text('Nonaktifkan koneksi jaringan & AI cloud'),
            value: isOffline,
            onChanged: (value) =>
                ref.read(forceOfflineProvider.notifier).setOffline(value),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.vpn_key),
            title: const Text('API Key Asisten AI'),
            subtitle: Text(
              _hasApiKey
                  ? 'Tersimpan aman di flutter_secure_storage'
                  : 'Belum diatur (ketuk untuk mengisi)',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showApiKeyDialog,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.access_time),
            title: const Text('Terakhir dibuka'),
            subtitle: Text(
              lastOpenedAsync.when(
                data: (dateStr) => _formatDateTime(dateStr),
                loading: () => 'Memuat...',
                error: (e, st) => 'Error',
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              'Preferensi kecil (tema, waktu terakhir dibuka) disimpan sebagai key-value. Daftar catatan tidak pernah disimpan di sini karena koleksi butuh query dan update parsial.',
              style: TextStyle(height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _ApiKeyDialog extends StatefulWidget {
  const _ApiKeyDialog({
    required this.hasApiKey,
    required this.onSave,
    required this.onDelete,
  });

  final bool hasApiKey;
  final Future<void> Function(String value) onSave;
  final Future<void> Function() onDelete;

  @override
  State<_ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<_ApiKeyDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final value = _controller.text.trim();
    if (value.isEmpty || _isSaving) return;
    setState(() => _isSaving = true);
    FocusScope.of(context).unfocus();
    await widget.onSave(value);
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _handleDelete() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    FocusScope.of(context).unfocus();
    await widget.onDelete();
    if (mounted) Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Atur Gemini API Key'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Kunci disimpan terenkripsi menggunakan flutter_secure_storage dan tidak pernah ditulis di kode sumber.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            obscureText: true,
            enabled: !_isSaving,
            decoration: const InputDecoration(
              labelText: 'AI API Key',
              hintText: 'Masukkan Gemini API key...',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        if (widget.hasApiKey)
          TextButton(
            onPressed: _isSaving ? null : _handleDelete,
            child: const Text('Hapus'),
          ),
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _handleSave,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
