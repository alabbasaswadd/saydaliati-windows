// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'restore_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// يُدير إعادةَ التخزين: طابورٌ واحد، نوعٌ واحدٌ في كلّ وقت.
///
/// **لا توازي.** الكاشُ قاعدةُ بياناتٍ واحدة، و[RestoreService] يستبدل النوعَ
/// في معاملةٍ واحدة؛ فإعادتان متوازيتان تتزاحمان على القفل بلا فائدةٍ تُذكر،
/// وتُحمّلان خادماً واحداً سحبتين كاملتين معاً.
///
/// وهو `keepAlive` عمداً: نافذةٌ أُغلقت في منتصف السحب لا توقفه — إلغاءُ
/// استبدالٍ في منتصفه هو بالضبط ما يُنتج نسخةً نصفَ ممتلئة.

@ProviderFor(RestoreController)
final restoreControllerProvider = RestoreControllerProvider._();

/// يُدير إعادةَ التخزين: طابورٌ واحد، نوعٌ واحدٌ في كلّ وقت.
///
/// **لا توازي.** الكاشُ قاعدةُ بياناتٍ واحدة، و[RestoreService] يستبدل النوعَ
/// في معاملةٍ واحدة؛ فإعادتان متوازيتان تتزاحمان على القفل بلا فائدةٍ تُذكر،
/// وتُحمّلان خادماً واحداً سحبتين كاملتين معاً.
///
/// وهو `keepAlive` عمداً: نافذةٌ أُغلقت في منتصف السحب لا توقفه — إلغاءُ
/// استبدالٍ في منتصفه هو بالضبط ما يُنتج نسخةً نصفَ ممتلئة.
final class RestoreControllerProvider
    extends $NotifierProvider<RestoreController, RestoreProgress> {
  /// يُدير إعادةَ التخزين: طابورٌ واحد، نوعٌ واحدٌ في كلّ وقت.
  ///
  /// **لا توازي.** الكاشُ قاعدةُ بياناتٍ واحدة، و[RestoreService] يستبدل النوعَ
  /// في معاملةٍ واحدة؛ فإعادتان متوازيتان تتزاحمان على القفل بلا فائدةٍ تُذكر،
  /// وتُحمّلان خادماً واحداً سحبتين كاملتين معاً.
  ///
  /// وهو `keepAlive` عمداً: نافذةٌ أُغلقت في منتصف السحب لا توقفه — إلغاءُ
  /// استبدالٍ في منتصفه هو بالضبط ما يُنتج نسخةً نصفَ ممتلئة.
  RestoreControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'restoreControllerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$restoreControllerHash();

  @$internal
  @override
  RestoreController create() => RestoreController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RestoreProgress value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RestoreProgress>(value),
    );
  }
}

String _$restoreControllerHash() => r'023ab14817a00caaeb82a574d711652a044d1972';

/// يُدير إعادةَ التخزين: طابورٌ واحد، نوعٌ واحدٌ في كلّ وقت.
///
/// **لا توازي.** الكاشُ قاعدةُ بياناتٍ واحدة، و[RestoreService] يستبدل النوعَ
/// في معاملةٍ واحدة؛ فإعادتان متوازيتان تتزاحمان على القفل بلا فائدةٍ تُذكر،
/// وتُحمّلان خادماً واحداً سحبتين كاملتين معاً.
///
/// وهو `keepAlive` عمداً: نافذةٌ أُغلقت في منتصف السحب لا توقفه — إلغاءُ
/// استبدالٍ في منتصفه هو بالضبط ما يُنتج نسخةً نصفَ ممتلئة.

abstract class _$RestoreController extends $Notifier<RestoreProgress> {
  RestoreProgress build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RestoreProgress, RestoreProgress>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RestoreProgress, RestoreProgress>,
              RestoreProgress,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
