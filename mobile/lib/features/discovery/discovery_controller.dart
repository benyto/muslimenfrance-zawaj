import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/network/app_failure.dart';
import '../profiles/profile_models.dart';

final discoveryFilterProvider =
    NotifierProvider<DiscoveryFilterController, DiscoveryFilter>(
      DiscoveryFilterController.new,
    );

class DiscoveryFilterController extends Notifier<DiscoveryFilter> {
  @override
  DiscoveryFilter build() {
    ref.watch(authStateProvider);
    return const DiscoveryFilter();
  }

  void update(DiscoveryFilter filter) => state = filter;
}

class DiscoveryPage {
  const DiscoveryPage(
    this.items, {
    required this.hasMore,
    this.loadingMore = false,
    this.moreError,
    this.nextOffset = 0,
  });
  final List<DiscoveryProfile> items;
  final bool hasMore, loadingMore;
  final AppFailure? moreError;
  final int nextOffset;
}

final discoveryProvider =
    AsyncNotifierProvider.autoDispose<DiscoveryController, DiscoveryPage>(
      DiscoveryController.new,
    );

class DiscoveryController extends AsyncNotifier<DiscoveryPage> {
  int _generation = 0;
  @override
  Future<DiscoveryPage> build() async {
    _generation++;
    ref.watch(authStateProvider);
    final filter = ref.watch(discoveryFilterProvider);
    final profile = await ref.watch(myProfileProvider.future);
    if (profile?.isApproved != true) {
      return const DiscoveryPage([], hasMore: false);
    }
    final items = await ref.read(memberRepositoryProvider).discover(filter);
    return DiscoveryPage(
      items,
      hasMore: items.length == 24,
      nextOffset: items.length,
    );
  }

  Future<void> loadMore() async {
    final page = state.asData?.value;
    if (page == null || page.loadingMore || !page.hasMore) return;
    final generation = _generation;
    final filter = ref.read(discoveryFilterProvider);
    state = AsyncData(
      DiscoveryPage(
        page.items,
        hasMore: true,
        loadingMore: true,
        nextOffset: page.nextOffset,
      ),
    );
    try {
      final extra = await ref
          .read(memberRepositoryProvider)
          .discover(filter, offset: page.nextOffset);
      if (!ref.mounted || generation != _generation) return;
      final unique = {
        for (final item in page.items) item.id: item,
        for (final item in extra) item.id: item,
      };
      state = AsyncData(
        DiscoveryPage(
          unique.values.toList(),
          hasMore: extra.length == 24,
          nextOffset: page.nextOffset + extra.length,
        ),
      );
    } catch (error) {
      if (ref.mounted && generation == _generation) {
        state = AsyncData(
          DiscoveryPage(
            page.items,
            hasMore: true,
            moreError: AppFailure.from(error),
            nextOffset: page.nextOffset,
          ),
        );
      }
    }
  }
}

class PhotoBatch {
  PhotoBatch(Iterable<String> keys, {this.variant = 'thumb'})
    : keys = keys.toSet().toList()..sort();
  final List<String> keys;
  final String variant;
  @override
  bool operator ==(Object other) =>
      other is PhotoBatch &&
      other.variant == variant &&
      other.keys.join('|') == keys.join('|');
  @override
  int get hashCode => Object.hash(variant, Object.hashAll(keys));
}

final photoUrlsProvider = FutureProvider.autoDispose
    .family<Map<String, String>, PhotoBatch>((ref, request) async {
      final identity = ref.watch(authStateProvider).asData?.value;
      if (identity == null || request.keys.isEmpty) return {};
      final timer = Timer(const Duration(minutes: 8), ref.invalidateSelf);
      ref.onDispose(timer.cancel);
      return ref
          .read(memberRepositoryProvider)
          .signPhotos(request.keys, variant: request.variant);
    });
