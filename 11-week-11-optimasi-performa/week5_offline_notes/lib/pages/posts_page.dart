import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/sync.dart';
import '../features/optimized_list.dart';
import '../repository/item_repository.dart';

class PostsPage extends ConsumerWidget {
  const PostsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOffline = ref.watch(forceOfflineProvider);
    final error = ref.watch(refreshErrorProvider);
    final isFromNetwork = ref.watch(isFromNetworkProvider);
    final lastCacheTime = ref.watch(lastCacheTimeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Data API (cache-first)',
          style: TextStyle(fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
            onPressed: () {
              ref.read(postsRefreshTickProvider.notifier).trigger();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          _OfflineToggleTile(isOffline: isOffline),
          if (error != null) _PostsErrorBanner(error: error),
          _PostsStatusBar(
            isFromNetwork: isFromNetwork,
            lastCacheTime: lastCacheTime,
          ),
          const Divider(height: 1),
          const Expanded(
            child: PaginatedPostsList(),
          ),
        ],
      ),
    );
  }
}

class _OfflineToggleTile extends ConsumerWidget {
  const _OfflineToggleTile({required this.isOffline});

  final bool isOffline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      color: Theme.of(context).colorScheme.surface,
      child: Row(
        children: [
          const Icon(Icons.airplanemode_active, color: Colors.grey),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Simulasikan offline',
                  style: TextStyle(fontWeight: FontWeight.w500),
                ),
                Text(
                  'Cache lokal tetap tampil tanpa jaringan',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          Switch(
            value: isOffline,
            onChanged: (val) {
              ref.read(forceOfflineProvider.notifier).setOffline(val);
            },
          ),
        ],
      ),
    );
  }
}

class _PostsErrorBanner extends StatelessWidget {
  const _PostsErrorBanner({required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      color: Colors.red.shade50,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              error,
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _PostsStatusBar extends StatelessWidget {
  const _PostsStatusBar({
    required this.isFromNetwork,
    required this.lastCacheTime,
  });

  final bool isFromNetwork;
  final DateTime? lastCacheTime;

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return '';
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      color: Colors.grey.shade100,
      child: Row(
        children: [
          Icon(
            isFromNetwork
                ? Icons.cloud_download_outlined
                : Icons.sd_storage_outlined,
            size: 16,
            color: isFromNetwork ? Colors.green : Colors.grey.shade700,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isFromNetwork
                  ? 'Dari jaringan (tersimpan ke cache)'
                  : 'Dari cache lokal',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isFromNetwork ? Colors.green : Colors.grey.shade700,
              ),
            ),
          ),
          Text(
            _formatDateTime(lastCacheTime),
            style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }
}
