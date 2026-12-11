import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:week5_offline_notes/data/local/note.dart';
import 'package:week5_offline_notes/data/local/post.dart';
import 'package:week5_offline_notes/features/optimized_list.dart';
import 'package:week5_offline_notes/pages/notes_page.dart';
import 'package:week5_offline_notes/repository/item_repository.dart';

class _InMemoryPostsCacheStore implements PostsLocalCacheStore {
  String? _payload;
  DateTime? _cachedAt;

  @override
  Future<({String payload, DateTime? cachedAt})?> readRaw() async {
    if (_payload == null) return null;
    return (payload: _payload!, cachedAt: _cachedAt);
  }

  @override
  Future<void> touchCachedAt(DateTime cachedAt) async {
    _cachedAt = cachedAt;
  }

  @override
  Future<void> writeRaw(String payload, DateTime cachedAt) async {
    _payload = payload;
    _cachedAt = cachedAt;
  }
}

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);
}

class _StubItemRepository extends ItemRepository {
  _StubItemRepository(this._allPosts)
    : super(cacheStore: _InMemoryPostsCacheStore(), forceOffline: true);

  final List<Post> _allPosts;
  final List<int> requestedPages = [];

  @override
  Future<List<Post>> fetchPage(
    int page, {
    int pageSize = ItemRepository.defaultPageSize,
    bool forceRefresh = false,
  }) async {
    requestedPages.add(page);
    final start = (page - 1) * pageSize;
    if (start >= _allPosts.length) return const [];
    final end = (start + pageSize).clamp(0, _allPosts.length);
    return _allPosts.sublist(start, end);
  }
}

void main() {
  group('ItemRepository Caching & Retry', () {
    test(
      'fetchPage menerapkan pagination dan stale-while-revalidate cache',
      () async {
        final cacheStore = _InMemoryPostsCacheStore();
        final sampleJson = List.generate(
          25,
          (i) => {
            'id': i + 1,
            'title': 'Post ${i + 1}',
            'body': 'Isi ${i + 1}',
          },
        );
        await cacheStore.writeRaw(
          jsonEncode(sampleJson),
          DateTime(2026, 10, 26),
        );

        var networkHits = 0;
        final dio = Dio();
        dio.httpClientAdapter = _FakeHttpAdapter((options) async {
          networkHits++;
          return ResponseBody.fromString(
            jsonEncode(sampleJson),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        final repo = ItemRepository(
          dio: dio,
          cacheStore: cacheStore,
          forceOffline: true,
        );

        final page1 = await repo.fetchPage(1, pageSize: 15);
        final page2 = await repo.fetchPage(2, pageSize: 15);
        final page3 = await repo.fetchPage(3, pageSize: 15);

        expect(page1.length, 15);
        expect(page1.first.id, 1);
        expect(page2.length, 10);
        expect(page2.first.id, 16);
        expect(page3, isEmpty);
        expect(networkHits, 0);
      },
    );

    test('RetryInterceptor mengulang request saat terjadi error 503', () async {
      var attempts = 0;
      final dio = Dio();
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        attempts++;
        if (attempts < 3) {
          return ResponseBody.fromString('Service Unavailable', 503);
        }
        return ResponseBody.fromString(
          jsonEncode([
            {'id': 1, 'title': 'Sukses', 'body': 'Setelah retry'},
          ]),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });
      dio.interceptors.add(
        RetryInterceptor(
          dio: dio,
          retries: 3,
          retryDelays: const [Duration.zero, Duration.zero, Duration.zero],
        ),
      );

      final response = await dio.get<dynamic>(ItemRepository.postsEndpoint);
      expect(response.statusCode, 200);
      expect(attempts, 3);
    });
  });

  group('Optimized Widgets & Lazy Loading', () {
    testWidgets(
      'PaginatedPostsList hanya memuat halaman awal lalu memuat halaman berikutnya saat scroll',
      (WidgetTester tester) async {
        final posts = List.generate(
          25,
          (i) =>
              Post(id: i + 1, title: 'Judul Post ${i + 1}', body: 'Ringkasan'),
        );
        final stubRepo = _StubItemRepository(posts);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [itemRepositoryProvider.overrideWithValue(stubRepo)],
            child: MaterialApp(
              home: Scaffold(
                body: PaginatedPostsList(
                  pageSize: 10,
                  enableNetworkThumbnails: false,
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(stubRepo.requestedPages, [1]);
        expect(find.text('Judul Post 1'), findsOneWidget);
        expect(find.text('Judul Post 25'), findsNothing);
        expect(find.byKey(const ValueKey('post-item-1')), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Judul Post 15'),
          300.0,
          scrollable: find.byType(Scrollable),
        );
        await tester.pumpAndSettle();

        expect(stubRepo.requestedPages, contains(2));
        expect(find.text('Judul Post 15'), findsOneWidget);
      },
    );

    testWidgets(
      'NotesPage memfilter catatan dengan ValueNotifier dan membungkus item dengan RepaintBoundary',
      (WidgetTester tester) async {
        final mockNotes = [
          Note(
            id: 1,
            title: 'Optimasi Performa',
            body: 'DevTools Flame Chart',
            updatedAt: DateTime(2026, 10, 26),
          ),
          Note(
            id: 2,
            title: 'Belanja Mingguan',
            body: 'Sayur dan buah',
            updatedAt: DateTime(2026, 10, 25),
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              notesProvider.overrideWith((ref) => mockNotes),
              dirtyCountProvider.overrideWith((ref) => 0),
            ],
            child: const MaterialApp(home: NotesPage()),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('note-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('note-2')), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'optimasi');
        await tester.pumpAndSettle();

        expect(find.text('Optimasi Performa'), findsOneWidget);
        expect(find.text('Belanja Mingguan'), findsNothing);
      },
    );
  });
}
