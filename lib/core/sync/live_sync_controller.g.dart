// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'live_sync_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// يُبقي كاشَ هذا الجهاز مطابقاً للخادم بأقلّ ما يمكن من الطلبات.
///
/// ثلاثةُ أبوابٍ للتحديث، لا رابع:
/// * **إعلانٌ على القناة** ما دام التطبيق مفتوحاً — فيصل تغييرُ الجهاز الآخر
///   في لحظته.
/// * **فحصٌ عند الفتح والاستئناف** — طلبٌ واحد صغير يقول أيُّ الأنواع تحرّك،
///   فإن لم يتحرّك شيءٌ انتهى الأمر عنده. وهو ما يُغطّي ما فات التطبيقَ وهو
///   مغلق.
/// * **عودةُ الاتصال** — ما جرى أثناء الانقطاع يُسحب دفعةً واحدة.
///
/// وليس فيها استطلاعٌ دوريّ: مئاتُ الصيدليات × جهازين تستطلع كلّ ربع دقيقة
/// تعني عشراتِ الطلبات في الثانية بلا انقطاع، أكثرُها يردّ «لا جديد».

@ProviderFor(LiveSyncController)
final liveSyncControllerProvider = LiveSyncControllerProvider._();

/// يُبقي كاشَ هذا الجهاز مطابقاً للخادم بأقلّ ما يمكن من الطلبات.
///
/// ثلاثةُ أبوابٍ للتحديث، لا رابع:
/// * **إعلانٌ على القناة** ما دام التطبيق مفتوحاً — فيصل تغييرُ الجهاز الآخر
///   في لحظته.
/// * **فحصٌ عند الفتح والاستئناف** — طلبٌ واحد صغير يقول أيُّ الأنواع تحرّك،
///   فإن لم يتحرّك شيءٌ انتهى الأمر عنده. وهو ما يُغطّي ما فات التطبيقَ وهو
///   مغلق.
/// * **عودةُ الاتصال** — ما جرى أثناء الانقطاع يُسحب دفعةً واحدة.
///
/// وليس فيها استطلاعٌ دوريّ: مئاتُ الصيدليات × جهازين تستطلع كلّ ربع دقيقة
/// تعني عشراتِ الطلبات في الثانية بلا انقطاع، أكثرُها يردّ «لا جديد».
final class LiveSyncControllerProvider
    extends $NotifierProvider<LiveSyncController, LiveSyncState> {
  /// يُبقي كاشَ هذا الجهاز مطابقاً للخادم بأقلّ ما يمكن من الطلبات.
  ///
  /// ثلاثةُ أبوابٍ للتحديث، لا رابع:
  /// * **إعلانٌ على القناة** ما دام التطبيق مفتوحاً — فيصل تغييرُ الجهاز الآخر
  ///   في لحظته.
  /// * **فحصٌ عند الفتح والاستئناف** — طلبٌ واحد صغير يقول أيُّ الأنواع تحرّك،
  ///   فإن لم يتحرّك شيءٌ انتهى الأمر عنده. وهو ما يُغطّي ما فات التطبيقَ وهو
  ///   مغلق.
  /// * **عودةُ الاتصال** — ما جرى أثناء الانقطاع يُسحب دفعةً واحدة.
  ///
  /// وليس فيها استطلاعٌ دوريّ: مئاتُ الصيدليات × جهازين تستطلع كلّ ربع دقيقة
  /// تعني عشراتِ الطلبات في الثانية بلا انقطاع، أكثرُها يردّ «لا جديد».
  LiveSyncControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'liveSyncControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$liveSyncControllerHash();

  @$internal
  @override
  LiveSyncController create() => LiveSyncController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LiveSyncState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LiveSyncState>(value),
    );
  }
}

String _$liveSyncControllerHash() =>
    r'afc64e1752ec718e02c7da626bdf42b4d4cd0c59';

/// يُبقي كاشَ هذا الجهاز مطابقاً للخادم بأقلّ ما يمكن من الطلبات.
///
/// ثلاثةُ أبوابٍ للتحديث، لا رابع:
/// * **إعلانٌ على القناة** ما دام التطبيق مفتوحاً — فيصل تغييرُ الجهاز الآخر
///   في لحظته.
/// * **فحصٌ عند الفتح والاستئناف** — طلبٌ واحد صغير يقول أيُّ الأنواع تحرّك،
///   فإن لم يتحرّك شيءٌ انتهى الأمر عنده. وهو ما يُغطّي ما فات التطبيقَ وهو
///   مغلق.
/// * **عودةُ الاتصال** — ما جرى أثناء الانقطاع يُسحب دفعةً واحدة.
///
/// وليس فيها استطلاعٌ دوريّ: مئاتُ الصيدليات × جهازين تستطلع كلّ ربع دقيقة
/// تعني عشراتِ الطلبات في الثانية بلا انقطاع، أكثرُها يردّ «لا جديد».

abstract class _$LiveSyncController extends $Notifier<LiveSyncState> {
  LiveSyncState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LiveSyncState, LiveSyncState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LiveSyncState, LiveSyncState>,
              LiveSyncState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
