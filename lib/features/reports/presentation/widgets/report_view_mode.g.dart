// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'report_view_mode.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// الاختيارُ محفوظ: صيدليٌّ يفضّل الجدول لا يُعاد إلى البطاقات في كل شاشةٍ
/// يفتحها، ولا عند كلّ إقلاع.
///
/// وهو اختيارٌ واحد لكلّ التقارير لا لكلّ تقرير: «روحٌ واحدة» تعني أن يختار
/// المستخدمُ طريقةَ قراءته مرّةً، لا أن يُلاحق عشرَ شاشاتٍ ليضبط كلَّ واحدة.

@ProviderFor(ReportView)
final reportViewProvider = ReportViewProvider._();

/// الاختيارُ محفوظ: صيدليٌّ يفضّل الجدول لا يُعاد إلى البطاقات في كل شاشةٍ
/// يفتحها، ولا عند كلّ إقلاع.
///
/// وهو اختيارٌ واحد لكلّ التقارير لا لكلّ تقرير: «روحٌ واحدة» تعني أن يختار
/// المستخدمُ طريقةَ قراءته مرّةً، لا أن يُلاحق عشرَ شاشاتٍ ليضبط كلَّ واحدة.
final class ReportViewProvider
    extends $NotifierProvider<ReportView, ReportViewMode> {
  /// الاختيارُ محفوظ: صيدليٌّ يفضّل الجدول لا يُعاد إلى البطاقات في كل شاشةٍ
  /// يفتحها، ولا عند كلّ إقلاع.
  ///
  /// وهو اختيارٌ واحد لكلّ التقارير لا لكلّ تقرير: «روحٌ واحدة» تعني أن يختار
  /// المستخدمُ طريقةَ قراءته مرّةً، لا أن يُلاحق عشرَ شاشاتٍ ليضبط كلَّ واحدة.
  ReportViewProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reportViewProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reportViewHash();

  @$internal
  @override
  ReportView create() => ReportView();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReportViewMode value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReportViewMode>(value),
    );
  }
}

String _$reportViewHash() => r'273e17b1ba840d9b520b56b254f969b44d760971';

/// الاختيارُ محفوظ: صيدليٌّ يفضّل الجدول لا يُعاد إلى البطاقات في كل شاشةٍ
/// يفتحها، ولا عند كلّ إقلاع.
///
/// وهو اختيارٌ واحد لكلّ التقارير لا لكلّ تقرير: «روحٌ واحدة» تعني أن يختار
/// المستخدمُ طريقةَ قراءته مرّةً، لا أن يُلاحق عشرَ شاشاتٍ ليضبط كلَّ واحدة.

abstract class _$ReportView extends $Notifier<ReportViewMode> {
  ReportViewMode build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReportViewMode, ReportViewMode>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReportViewMode, ReportViewMode>,
              ReportViewMode,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
