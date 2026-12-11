import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../data/local/db.dart';
import '../data/local/post.dart';
import '../data/sync.dart';

/// Abstraksi penyimpanan cache lokal agar ItemRepository mudah diuji.
abstract class PostsLocalCacheStore {
  Future<({String payload, DateTime? cachedAt})?> readRaw();
  Future<void> writeRaw(String payload, DateTime cachedAt);
  Future<void> touchCachedAt(DateTime cachedAt);
}

class SqlitePostsLocalCacheStore implements PostsLocalCacheStore {
  const SqlitePostsLocalCacheStore({Future<Database> Function()? openDb})
      : _openDb = openDb ?? openNotesDb;

  final Future<Database> Function() _openDb;

  @override
  Future<({String payload, DateTime? cachedAt})?> readRaw() async {
    final db = await _openDb();
    final rows = await db.query(
      'cached_posts',
      orderBy: 'cached_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final payload = rows.first['payload'] as String? ?? '';
    final cachedAtStr = rows.first['cached_at'] as String? ?? '';
    return (payload: payload, cachedAt: DateTime.tryParse(cachedAtStr));
  }

  @override
  Future<void> writeRaw(String payload, DateTime cachedAt) async {
    final db = await _openDb();
    await db.insert(
      'cached_posts',
      {
        'id': 1,
        'payload': payload,
        'cached_at': cachedAt.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> touchCachedAt(DateTime cachedAt) async {
    final db = await _openDb();
    await db.update(
      'cached_posts',
      {'cached_at': cachedAt.toIso8601String()},
      where: 'id = 1',
    );
  }
}

/// Interceptor retry dengan backoff bertahap untuk error jaringan sementara / 5xx.
class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required this.dio,
    this.retries = 3,
    this.retryDelays = const [
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 4),
    ],
  });

  final Dio dio;
  final int retries;
  final List<Duration> retryDelays;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final extra = err.requestOptions.extra;
    final attempt = (extra['_retryAttempt'] as int?) ?? 0;

    if (!_shouldRetry(err) || attempt >= retries) {
      handler.next(err);
      return;
    }

    final delay = attempt < retryDelays.length
        ? retryDelays[attempt]
        : retryDelays.last;
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }

    final nextOptions = err.requestOptions;
    nextOptions.extra['_retryAttempt'] = attempt + 1;

    try {
      final response = await dio.fetch<dynamic>(nextOptions);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  bool _shouldRetry(DioException err) {
    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.connectionError) {
      return true;
    }
    final status = err.response?.statusCode ?? 0;
    return status >= 500;
  }
}

class PostsSnapshot {
  const PostsSnapshot({
    required this.posts,
    required this.isFromNetwork,
    this.cachedAt,
    this.errorMessage,
  });

  final List<Post> posts;
  final bool isFromNetwork;
  final DateTime? cachedAt;
  final String? errorMessage;
}

class PostsRefreshTickNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void trigger() => state++;
}

final postsRefreshTickProvider =
    NotifierProvider<PostsRefreshTickNotifier, int>(
  PostsRefreshTickNotifier.new,
);

final itemRepositoryProvider = Provider<ItemRepository>((ref) {
  final isOffline = ref.watch(forceOfflineProvider);
  return ItemRepository(forceOffline: isOffline);
});

/// Repository jaringan & cache dengan strategi Stale-While-Revalidate + Pagination.
class ItemRepository {
  ItemRepository({
    Dio? dio,
    PostsLocalCacheStore? cacheStore,
    this.forceOffline = false,
  })  : _cacheStore = cacheStore ?? const SqlitePostsLocalCacheStore(),
        _dio = dio ?? _buildOptimizedDio();

  static const String postsEndpoint =
      'https://jsonplaceholder.typicode.com/posts';
  static const int defaultPageSize = 15;

  final Dio _dio;
  final PostsLocalCacheStore _cacheStore;
  final bool forceOffline;

  List<Post>? _memoryPosts;
  DateTime? _memoryCachedAt;

  static Dio _buildOptimizedDio() {
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        headers: const {'Accept-Encoding': 'gzip'},
      ),
    );
    dio.interceptors.add(RetryInterceptor(dio: dio));
    return dio;
  }

  /// Mengambil halaman item untuk infinite scroll (lazy loading / pagination).
  Future<List<Post>> fetchPage(
    int page, {
    int pageSize = defaultPageSize,
    bool forceRefresh = false,
  }) async {
    assert(page >= 1);
    final allPosts = await _getAllPostsStaleWhileRevalidate(
      forceRefresh: forceRefresh,
    );
    final start = (page - 1) * pageSize;
    if (start >= allPosts.length) return const [];
    final end = (start + pageSize).clamp(0, allPosts.length);
    return allPosts.sublist(start, end);
  }

  Future<PostsSnapshot> loadSnapshot({bool forceRefresh = false}) async {
    final cached = await _readCachedPosts();
    if (cached.posts.isNotEmpty && !forceRefresh) {
      _memoryPosts = cached.posts;
      _memoryCachedAt = cached.cachedAt;
      if (forceOffline) {
        return PostsSnapshot(
          posts: cached.posts,
          isFromNetwork: false,
          cachedAt: cached.cachedAt,
        );
      }
      // Stale-while-revalidate: kembalikan cache cepat, lalu perbarui di background.
      try {
        final fresh = await _fetchAndPersistFreshPosts(
          previousPayload: cached.rawPayload,
        );
        return PostsSnapshot(
          posts: fresh.posts,
          isFromNetwork: true,
          cachedAt: fresh.cachedAt,
        );
      } catch (_) {
        return PostsSnapshot(
          posts: cached.posts,
          isFromNetwork: false,
          cachedAt: cached.cachedAt,
          errorMessage: 'Gagal refresh jaringan. Menampilkan cache lokal.',
        );
      }
    }

    if (forceOffline) {
      return PostsSnapshot(
        posts: cached.posts,
        isFromNetwork: false,
        cachedAt: cached.cachedAt,
      );
    }

    try {
      final fresh = await _fetchAndPersistFreshPosts(
        previousPayload: cached.rawPayload,
      );
      return PostsSnapshot(
        posts: fresh.posts,
        isFromNetwork: true,
        cachedAt: fresh.cachedAt,
      );
    } catch (_) {
      if (cached.posts.isNotEmpty) {
        return PostsSnapshot(
          posts: cached.posts,
          isFromNetwork: false,
          cachedAt: cached.cachedAt,
          errorMessage: 'Gagal refresh jaringan. Menampilkan cache lokal.',
        );
      }
      rethrow;
    }
  }

  Future<List<Post>> _getAllPostsStaleWhileRevalidate({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _memoryPosts != null && _memoryPosts!.isNotEmpty) {
      return _memoryPosts!;
    }

    final cached = await _readCachedPosts();
    if (cached.posts.isNotEmpty && !forceRefresh) {
      _memoryPosts = cached.posts;
      _memoryCachedAt = cached.cachedAt;
      if (!forceOffline) {
        // Revalidasi di background tanpa memblokir render halaman pertama.
        _revalidateSilently(previousPayload: cached.rawPayload);
      }
      return cached.posts;
    }

    if (forceOffline) {
      _memoryPosts = cached.posts;
      _memoryCachedAt = cached.cachedAt;
      return cached.posts;
    }

    try {
      final fresh = await _fetchAndPersistFreshPosts(
        previousPayload: cached.rawPayload,
      );
      return fresh.posts;
    } catch (_) {
      if (cached.posts.isNotEmpty) {
        _memoryPosts = cached.posts;
        return cached.posts;
      }
      rethrow;
    }
  }

  Future<void> _revalidateSilently({String? previousPayload}) async {
    try {
      await _fetchAndPersistFreshPosts(previousPayload: previousPayload);
    } catch (e) {
      debugPrint('Background revalidate skipped: $e');
    }
  }

  Future<({List<Post> posts, DateTime cachedAt})> _fetchAndPersistFreshPosts({
    String? previousPayload,
  }) async {
    final response = await _dio.get<dynamic>(postsEndpoint);
    if (response.statusCode != 200 || response.data is! List) {
      throw DioException(
        requestOptions: response.requestOptions,
        response: response,
        message: 'Status tidak valid: ${response.statusCode}',
      );
    }

    final rawList = response.data as List<dynamic>;
    final newPayload = jsonEncode(rawList);
    final now = DateTime.now();

    if (newPayload != previousPayload) {
      await _cacheStore.writeRaw(newPayload, now);
    } else {
      await _cacheStore.touchCachedAt(now);
    }

    final posts = rawList
        .whereType<Map<String, dynamic>>()
        .map(Post.fromMap)
        .toList();
    _memoryPosts = posts;
    _memoryCachedAt = now;
    return (posts: posts, cachedAt: now);
  }

  Future<({List<Post> posts, String? rawPayload, DateTime? cachedAt})>
      _readCachedPosts() async {
    final raw = await _cacheStore.readRaw();
    if (raw == null || raw.payload.isEmpty) {
      return (posts: const <Post>[], rawPayload: null, cachedAt: null);
    }
    final decoded = jsonDecode(raw.payload) as List<dynamic>;
    final posts = decoded
        .whereType<Map<String, dynamic>>()
        .map(Post.fromMap)
        .toList();
    return (
      posts: posts,
      rawPayload: raw.payload,
      cachedAt: raw.cachedAt ?? _memoryCachedAt,
    );
  }

  void invalidateMemoryCache() {
    _memoryPosts = null;
  }
}
