// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(syncCursorStore)
final syncCursorStoreProvider = SyncCursorStoreProvider._();

final class SyncCursorStoreProvider
    extends
        $FunctionalProvider<SyncCursorStore, SyncCursorStore, SyncCursorStore>
    with $Provider<SyncCursorStore> {
  SyncCursorStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncCursorStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncCursorStoreHash();

  @$internal
  @override
  $ProviderElement<SyncCursorStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SyncCursorStore create(Ref ref) {
    return syncCursorStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncCursorStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncCursorStore>(value),
    );
  }
}

String _$syncCursorStoreHash() => r'17aec39778d06917261acb559f03df0f70f14af7';

/// كاشُ كلِّ نوع، مأخوذاً من مصدر بياناته المحلّي نفسِه — لا نسخةً ثانيةً
/// منه: أعمدةُ البحث تُملأ هناك، ونسخةٌ تنحرف عنها تكتب صفوفاً لا يجدها
/// البحث.
///
/// فيه ما يُسحب تفاضلياً ([SyncEntityTypes.all]) وما يُعاد تخزينه وحسب
/// (الحسابات) — والمزامنةُ التفاضلية لا تُسأل إلا عن الأولى.

@ProviderFor(cachesByType)
final cachesByTypeProvider = CachesByTypeProvider._();

/// كاشُ كلِّ نوع، مأخوذاً من مصدر بياناته المحلّي نفسِه — لا نسخةً ثانيةً
/// منه: أعمدةُ البحث تُملأ هناك، ونسخةٌ تنحرف عنها تكتب صفوفاً لا يجدها
/// البحث.
///
/// فيه ما يُسحب تفاضلياً ([SyncEntityTypes.all]) وما يُعاد تخزينه وحسب
/// (الحسابات) — والمزامنةُ التفاضلية لا تُسأل إلا عن الأولى.

final class CachesByTypeProvider
    extends
        $FunctionalProvider<
          Map<String, EntityCache<Map<String, dynamic>>>,
          Map<String, EntityCache<Map<String, dynamic>>>,
          Map<String, EntityCache<Map<String, dynamic>>>
        >
    with $Provider<Map<String, EntityCache<Map<String, dynamic>>>> {
  /// كاشُ كلِّ نوع، مأخوذاً من مصدر بياناته المحلّي نفسِه — لا نسخةً ثانيةً
  /// منه: أعمدةُ البحث تُملأ هناك، ونسخةٌ تنحرف عنها تكتب صفوفاً لا يجدها
  /// البحث.
  ///
  /// فيه ما يُسحب تفاضلياً ([SyncEntityTypes.all]) وما يُعاد تخزينه وحسب
  /// (الحسابات) — والمزامنةُ التفاضلية لا تُسأل إلا عن الأولى.
  CachesByTypeProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cachesByTypeProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cachesByTypeHash();

  @$internal
  @override
  $ProviderElement<Map<String, EntityCache<Map<String, dynamic>>>>
  $createElement($ProviderPointer pointer) => $ProviderElement(pointer);

  @override
  Map<String, EntityCache<Map<String, dynamic>>> create(Ref ref) {
    return cachesByType(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(
    Map<String, EntityCache<Map<String, dynamic>>> value,
  ) {
    return $ProviderOverride(
      origin: this,
      providerOverride:
          $SyncValueProvider<Map<String, EntityCache<Map<String, dynamic>>>>(
            value,
          ),
    );
  }
}

String _$cachesByTypeHash() => r'2c63056613c67587a8f0f7532d78907575ff6e21';

@ProviderFor(deltaSyncService)
final deltaSyncServiceProvider = DeltaSyncServiceProvider._();

final class DeltaSyncServiceProvider
    extends
        $FunctionalProvider<
          DeltaSyncService,
          DeltaSyncService,
          DeltaSyncService
        >
    with $Provider<DeltaSyncService> {
  DeltaSyncServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deltaSyncServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deltaSyncServiceHash();

  @$internal
  @override
  $ProviderElement<DeltaSyncService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DeltaSyncService create(Ref ref) {
    return deltaSyncService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DeltaSyncService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DeltaSyncService>(value),
    );
  }
}

String _$deltaSyncServiceHash() => r'99c519441c31ff1ce563b8053db204b9560e9643';

/// سحبُ كلِّ نوعٍ كاملاً من نقطته العادية — الطريقُ الذي لا يحتاج `/Sync`.
///
/// **موضعٌ واحدٌ لتعريفها.** يستعملها السحبُ الكامل القديم (حين يتعذّر الفرق)
/// وإعادةُ التخزين معاً؛ ونسختان منها كانتا ستنحرفان بصمت — حدُّ صفحةٍ
/// يُصحَّح في إحداهما دون الأخرى، فتختلف نتيجةُ البابين على البيانات نفسها.

@ProviderFor(fullPulls)
final fullPullsProvider = FullPullsProvider._();

/// سحبُ كلِّ نوعٍ كاملاً من نقطته العادية — الطريقُ الذي لا يحتاج `/Sync`.
///
/// **موضعٌ واحدٌ لتعريفها.** يستعملها السحبُ الكامل القديم (حين يتعذّر الفرق)
/// وإعادةُ التخزين معاً؛ ونسختان منها كانتا ستنحرفان بصمت — حدُّ صفحةٍ
/// يُصحَّح في إحداهما دون الأخرى، فتختلف نتيجةُ البابين على البيانات نفسها.

final class FullPullsProvider
    extends
        $FunctionalProvider<
          Map<String, FullPull>,
          Map<String, FullPull>,
          Map<String, FullPull>
        >
    with $Provider<Map<String, FullPull>> {
  /// سحبُ كلِّ نوعٍ كاملاً من نقطته العادية — الطريقُ الذي لا يحتاج `/Sync`.
  ///
  /// **موضعٌ واحدٌ لتعريفها.** يستعملها السحبُ الكامل القديم (حين يتعذّر الفرق)
  /// وإعادةُ التخزين معاً؛ ونسختان منها كانتا ستنحرفان بصمت — حدُّ صفحةٍ
  /// يُصحَّح في إحداهما دون الأخرى، فتختلف نتيجةُ البابين على البيانات نفسها.
  FullPullsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'fullPullsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$fullPullsHash();

  @$internal
  @override
  $ProviderElement<Map<String, FullPull>> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  Map<String, FullPull> create(Ref ref) {
    return fullPulls(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, FullPull> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, FullPull>>(value),
    );
  }
}

String _$fullPullsHash() => r'ef87adef595e6c3800b6c8833b8b05a738dea48e';

@ProviderFor(restoreStampStore)
final restoreStampStoreProvider = RestoreStampStoreProvider._();

final class RestoreStampStoreProvider
    extends
        $FunctionalProvider<
          RestoreStampStore,
          RestoreStampStore,
          RestoreStampStore
        >
    with $Provider<RestoreStampStore> {
  RestoreStampStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'restoreStampStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$restoreStampStoreHash();

  @$internal
  @override
  $ProviderElement<RestoreStampStore> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  RestoreStampStore create(Ref ref) {
    return restoreStampStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RestoreStampStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RestoreStampStore>(value),
    );
  }
}

String _$restoreStampStoreHash() => r'6f115eb540d14e4cde7bddfae8e1c86786048540';

@ProviderFor(restoreService)
final restoreServiceProvider = RestoreServiceProvider._();

final class RestoreServiceProvider
    extends $FunctionalProvider<RestoreService, RestoreService, RestoreService>
    with $Provider<RestoreService> {
  RestoreServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'restoreServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$restoreServiceHash();

  @$internal
  @override
  $ProviderElement<RestoreService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  RestoreService create(Ref ref) {
    return restoreService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RestoreService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RestoreService>(value),
    );
  }
}

String _$restoreServiceHash() => r'25c5ab8892efb8f628e01ed963ddbd6004cda9bc';
