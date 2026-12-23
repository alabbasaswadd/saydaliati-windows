// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pos_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// هل يظهر الشريط الجانبي فوق نقطة البيع؟
///
/// نقطة البيع هي شاشة الإقلاع وتعمل بملء الشاشة: الكاشير يقضي يومه فيها،
/// وعمودُ تنقّلٍ دائم بجانبه يقتطع من عرض الكتالوج بلا مقابل. لكن إخفاءه
/// نهائياً كان يحبس من يفتح التطبيق داخل شاشة واحدة بلا مخرج — فصار ظهوره
/// بقرار: زرّ «☰» في شريط أدوات البيع يفتحه ويغلقه.
///
/// الحالة هنا لا داخل أيّ من الشاشتين: الزرّ في `PosPage` والشريطُ يرسمه
/// `DesktopShell`، وليس لأحدهما سبيلٌ إلى حالة الآخر.

@ProviderFor(PosSidebarVisible)
final posSidebarVisibleProvider = PosSidebarVisibleProvider._();

/// هل يظهر الشريط الجانبي فوق نقطة البيع؟
///
/// نقطة البيع هي شاشة الإقلاع وتعمل بملء الشاشة: الكاشير يقضي يومه فيها،
/// وعمودُ تنقّلٍ دائم بجانبه يقتطع من عرض الكتالوج بلا مقابل. لكن إخفاءه
/// نهائياً كان يحبس من يفتح التطبيق داخل شاشة واحدة بلا مخرج — فصار ظهوره
/// بقرار: زرّ «☰» في شريط أدوات البيع يفتحه ويغلقه.
///
/// الحالة هنا لا داخل أيّ من الشاشتين: الزرّ في `PosPage` والشريطُ يرسمه
/// `DesktopShell`، وليس لأحدهما سبيلٌ إلى حالة الآخر.
final class PosSidebarVisibleProvider
    extends $NotifierProvider<PosSidebarVisible, bool> {
  /// هل يظهر الشريط الجانبي فوق نقطة البيع؟
  ///
  /// نقطة البيع هي شاشة الإقلاع وتعمل بملء الشاشة: الكاشير يقضي يومه فيها،
  /// وعمودُ تنقّلٍ دائم بجانبه يقتطع من عرض الكتالوج بلا مقابل. لكن إخفاءه
  /// نهائياً كان يحبس من يفتح التطبيق داخل شاشة واحدة بلا مخرج — فصار ظهوره
  /// بقرار: زرّ «☰» في شريط أدوات البيع يفتحه ويغلقه.
  ///
  /// الحالة هنا لا داخل أيّ من الشاشتين: الزرّ في `PosPage` والشريطُ يرسمه
  /// `DesktopShell`، وليس لأحدهما سبيلٌ إلى حالة الآخر.
  PosSidebarVisibleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'posSidebarVisibleProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$posSidebarVisibleHash();

  @$internal
  @override
  PosSidebarVisible create() => PosSidebarVisible();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$posSidebarVisibleHash() => r'c5aef45b2cd1ee3de4074062625fdbe301424268';

/// هل يظهر الشريط الجانبي فوق نقطة البيع؟
///
/// نقطة البيع هي شاشة الإقلاع وتعمل بملء الشاشة: الكاشير يقضي يومه فيها،
/// وعمودُ تنقّلٍ دائم بجانبه يقتطع من عرض الكتالوج بلا مقابل. لكن إخفاءه
/// نهائياً كان يحبس من يفتح التطبيق داخل شاشة واحدة بلا مخرج — فصار ظهوره
/// بقرار: زرّ «☰» في شريط أدوات البيع يفتحه ويغلقه.
///
/// الحالة هنا لا داخل أيّ من الشاشتين: الزرّ في `PosPage` والشريطُ يرسمه
/// `DesktopShell`، وليس لأحدهما سبيلٌ إلى حالة الآخر.

abstract class _$PosSidebarVisible extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// هل تظهر أزرارُ التسوية على كروت الأدوية؟
///
/// **مخفيّةٌ افتراضاً.** التسويةُ فعلٌ نادر يُصدِر فاتورةً حقيقية، وزرٌّ لها
/// على كلّ كرتٍ يزاحم البيعَ على النظر ويُغري بنقرةٍ في غير محلّها. فتُطلب
/// حين يُجرَد الرفّ، وتُخفى بعده — بمفتاحٍ واحد في شريط الشاشة.

@ProviderFor(PosAdjustVisible)
final posAdjustVisibleProvider = PosAdjustVisibleProvider._();

/// هل تظهر أزرارُ التسوية على كروت الأدوية؟
///
/// **مخفيّةٌ افتراضاً.** التسويةُ فعلٌ نادر يُصدِر فاتورةً حقيقية، وزرٌّ لها
/// على كلّ كرتٍ يزاحم البيعَ على النظر ويُغري بنقرةٍ في غير محلّها. فتُطلب
/// حين يُجرَد الرفّ، وتُخفى بعده — بمفتاحٍ واحد في شريط الشاشة.
final class PosAdjustVisibleProvider
    extends $NotifierProvider<PosAdjustVisible, bool> {
  /// هل تظهر أزرارُ التسوية على كروت الأدوية؟
  ///
  /// **مخفيّةٌ افتراضاً.** التسويةُ فعلٌ نادر يُصدِر فاتورةً حقيقية، وزرٌّ لها
  /// على كلّ كرتٍ يزاحم البيعَ على النظر ويُغري بنقرةٍ في غير محلّها. فتُطلب
  /// حين يُجرَد الرفّ، وتُخفى بعده — بمفتاحٍ واحد في شريط الشاشة.
  PosAdjustVisibleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'posAdjustVisibleProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$posAdjustVisibleHash();

  @$internal
  @override
  PosAdjustVisible create() => PosAdjustVisible();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$posAdjustVisibleHash() => r'cc56a860947289db6642a0435361de0dc238595e';

/// هل تظهر أزرارُ التسوية على كروت الأدوية؟
///
/// **مخفيّةٌ افتراضاً.** التسويةُ فعلٌ نادر يُصدِر فاتورةً حقيقية، وزرٌّ لها
/// على كلّ كرتٍ يزاحم البيعَ على النظر ويُغري بنقرةٍ في غير محلّها. فتُطلب
/// حين يُجرَد الرفّ، وتُخفى بعده — بمفتاحٍ واحد في شريط الشاشة.

abstract class _$PosAdjustVisible extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// فلترةٌ تنتظر قائمةَ الفواتير — تُوضَع قبل الانتقال إليها، وتُستهلَك مرّة.
///
/// الصفحة تعيش في فرعٍ من `StatefulShellRoute` فتبقى **مُركَّبة** بعد أول
/// زيارة: تمريرُ الفلترة في مسار أو في مُنشئٍ لا يُجدي، لأن الانتقال الثاني
/// لا يُعيد بناء حالتها. فتُترَك هنا وتقرؤها الصفحةُ عند كل ظهور.
///
/// `null` = لا فلترة منتظرة. وتُمحى فور قراءتها حتى لا تُعاد على زيارةٍ
/// لاحقة لم يطلبها أحد.

@ProviderFor(PendingSalesFilter)
final pendingSalesFilterProvider = PendingSalesFilterProvider._();

/// فلترةٌ تنتظر قائمةَ الفواتير — تُوضَع قبل الانتقال إليها، وتُستهلَك مرّة.
///
/// الصفحة تعيش في فرعٍ من `StatefulShellRoute` فتبقى **مُركَّبة** بعد أول
/// زيارة: تمريرُ الفلترة في مسار أو في مُنشئٍ لا يُجدي، لأن الانتقال الثاني
/// لا يُعيد بناء حالتها. فتُترَك هنا وتقرؤها الصفحةُ عند كل ظهور.
///
/// `null` = لا فلترة منتظرة. وتُمحى فور قراءتها حتى لا تُعاد على زيارةٍ
/// لاحقة لم يطلبها أحد.
final class PendingSalesFilterProvider
    extends $NotifierProvider<PendingSalesFilter, ReportPeriod?> {
  /// فلترةٌ تنتظر قائمةَ الفواتير — تُوضَع قبل الانتقال إليها، وتُستهلَك مرّة.
  ///
  /// الصفحة تعيش في فرعٍ من `StatefulShellRoute` فتبقى **مُركَّبة** بعد أول
  /// زيارة: تمريرُ الفلترة في مسار أو في مُنشئٍ لا يُجدي، لأن الانتقال الثاني
  /// لا يُعيد بناء حالتها. فتُترَك هنا وتقرؤها الصفحةُ عند كل ظهور.
  ///
  /// `null` = لا فلترة منتظرة. وتُمحى فور قراءتها حتى لا تُعاد على زيارةٍ
  /// لاحقة لم يطلبها أحد.
  PendingSalesFilterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'pendingSalesFilterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$pendingSalesFilterHash();

  @$internal
  @override
  PendingSalesFilter create() => PendingSalesFilter();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReportPeriod? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReportPeriod?>(value),
    );
  }
}

String _$pendingSalesFilterHash() =>
    r'865abf8ecfa8bd1895c9068596a58c0f761805aa';

/// فلترةٌ تنتظر قائمةَ الفواتير — تُوضَع قبل الانتقال إليها، وتُستهلَك مرّة.
///
/// الصفحة تعيش في فرعٍ من `StatefulShellRoute` فتبقى **مُركَّبة** بعد أول
/// زيارة: تمريرُ الفلترة في مسار أو في مُنشئٍ لا يُجدي، لأن الانتقال الثاني
/// لا يُعيد بناء حالتها. فتُترَك هنا وتقرؤها الصفحةُ عند كل ظهور.
///
/// `null` = لا فلترة منتظرة. وتُمحى فور قراءتها حتى لا تُعاد على زيارةٍ
/// لاحقة لم يطلبها أحد.

abstract class _$PendingSalesFilter extends $Notifier<ReportPeriod?> {
  ReportPeriod? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReportPeriod?, ReportPeriod?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReportPeriod?, ReportPeriod?>,
              ReportPeriod?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
