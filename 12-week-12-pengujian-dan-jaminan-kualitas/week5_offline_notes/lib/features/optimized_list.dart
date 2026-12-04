import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local/post.dart';
import '../repository/item_repository.dart';

/// Daftar post teroptimasi dengan:
/// - Pagination / infinite scroll (lazy loading per halaman)
/// - RepaintBoundary per item agar scroll tidak memicu repaint massal
/// - CachedNetworkImage dengan memCacheWidth/memCacheHeight
class PaginatedPostsList extends ConsumerStatefulWidget {
  const PaginatedPostsList({
    super.key,
    this.pageSize = ItemRepository.defaultPageSize,
    this.enableNetworkThumbnails = true,
  });

  final int pageSize;
  final bool enableNetworkThumbnails;

  @override
  ConsumerState<PaginatedPostsList> createState() => _PaginatedPostsListState();
}

class _PaginatedPostsListState extends ConsumerState<PaginatedPostsList> {
  final ScrollController _scrollController = ScrollController();
  final List<Post> _items = [];

  int _page = 1;
  bool _isLoading = false;
  bool _hasMore = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadPage();
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadPage();
    }
  }

  Future<void> _loadPage({bool reset = false}) async {
    if (_isLoading || (!_hasMore && !reset)) return;
    if (reset) {
      ref.read(itemRepositoryProvider).invalidateMemoryCache();
    }
    setState(() {
      _isLoading = true;
      _error = null;
      if (reset) {
        _page = 1;
        _hasMore = true;
        _items.clear();
      }
    });

    try {
      final newItems = await ref.read(itemRepositoryProvider).fetchPage(
            _page,
            pageSize: widget.pageSize,
            forceRefresh: reset,
          );
      if (!mounted) return;
      setState(() {
        if (newItems.isEmpty || newItems.length < widget.pageSize) {
          _hasMore = false;
        }
        _items.addAll(newItems);
        _page++;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Gagal memuat data: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(postsRefreshTickProvider, (previous, next) {
      if (previous != next) {
        _loadPage(reset: true);
      }
    });

    if (_items.isEmpty && _isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_items.isEmpty && _error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
              const SizedBox(height: 8),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => _loadPage(reset: true),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return const Center(child: Text('Tidak ada post di cache.'));
    }

    return RefreshIndicator(
      onRefresh: () => _loadPage(reset: true),
      child: ListView.separated(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        itemCount: _items.length + (_hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16.0),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final post = _items[index];
          return RepaintBoundary(
            key: ValueKey('post-item-${post.id}'),
            child: PostListItem(
              post: post,
              enableNetworkThumbnail: widget.enableNetworkThumbnails,
            ),
          );
        },
      ),
    );
  }
}

class PostListItem extends StatelessWidget {
  const PostListItem({
    super.key,
    required this.post,
    this.enableNetworkThumbnail = true,
  });

  final Post post;
  final bool enableNetworkThumbnail;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        leading: _PostAvatar(
          postId: post.id,
          enableNetworkThumbnail: enableNetworkThumbnail,
        ),
        title: Text(
          post.title,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          post.body,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ),
    );
  }
}

class _PostAvatar extends StatelessWidget {
  const _PostAvatar({
    required this.postId,
    required this.enableNetworkThumbnail,
  });

  final int postId;
  final bool enableNetworkThumbnail;

  @override
  Widget build(BuildContext context) {
    final fallbackBadge = CircleAvatar(
      backgroundColor: Colors.blue.shade50,
      child: Text(
        postId.toString(),
        style: TextStyle(
          color: Colors.blue.shade700,
          fontWeight: FontWeight.bold,
        ),
      ),
    );

    if (!enableNetworkThumbnail) {
      return fallbackBadge;
    }

    return ClipOval(
      child: SizedBox(
        width: 40,
        height: 40,
        child: CachedNetworkImage(
          imageUrl: 'https://picsum.photos/seed/post-$postId/120/120',
          memCacheWidth: 120,
          memCacheHeight: 120,
          fadeInDuration: const Duration(milliseconds: 200),
          fit: BoxFit.cover,
          placeholder: (_, _) => fallbackBadge,
          errorWidget: (_, _, _) => fallbackBadge,
        ),
      ),
    );
  }
}
