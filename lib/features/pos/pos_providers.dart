import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:saydaliati/features/reports/domain/report_period.dart';

part 'pos_providers.g.dart';

/// هل يظهر الشريط الجانبي فوق نقطة البيع؟
///
/// نقطة البيع هي شاشة الإقلاع وتعمل بملء الشاشة: الكاشير يقضي يومه فيها،
/// وعمودُ تنقّلٍ دائم بجانبه يقتطع من عرض الكتالوج بلا مقابل. لكن إخفاءه
/// نهائياً كان يحبس من يفتح التطبيق داخل شاشة واحدة بلا مخرج — فصار ظهوره
/// بقرار: زرّ «☰» في شريط أدوات البيع يفتحه ويغلقه.
///
/// الحالة هنا لا داخل أيّ من الشاشتين: الزرّ في `PosPage` والشريطُ يرسمه
/// `DesktopShell`، وليس لأحدهما سبيلٌ إلى حالة الآخر.
@Riverpod(keepAlive: true)
class PosSidebarVisible extends _$PosSidebarVisible {
  /// مُغلَق عند الإقلاع — أوّل ما يراه فاتحُ التطبيق هو البيع نفسه.
  @override
  bool build() => false;

  void toggle() => state = !state;

  void hide() => state = false;
}

/// هل تظهر أزرارُ التسوية على كروت الأدوية؟
///
/// **مخفيّةٌ افتراضاً.** التسويةُ فعلٌ نادر يُصدِر فاتورةً حقيقية، وزرٌّ لها
/// على كلّ كرتٍ يزاحم البيعَ على النظر ويُغري بنقرةٍ في غير محلّها. فتُطلب
/// حين يُجرَد الرفّ، وتُخفى بعده — بمفتاحٍ واحد في شريط الشاشة.
@riverpod
class PosAdjustVisible extends _$PosAdjustVisible {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

/// فلترةٌ تنتظر قائمةَ الفواتير — تُوضَع قبل الانتقال إليها، وتُستهلَك مرّة.
///
/// الصفحة تعيش في فرعٍ من `StatefulShellRoute` فتبقى **مُركَّبة** بعد أول
/// زيارة: تمريرُ الفلترة في مسار أو في مُنشئٍ لا يُجدي، لأن الانتقال الثاني
/// لا يُعيد بناء حالتها. فتُترَك هنا وتقرؤها الصفحةُ عند كل ظهور.
///
/// `null` = لا فلترة منتظرة. وتُمحى فور قراءتها حتى لا تُعاد على زيارةٍ
/// لاحقة لم يطلبها أحد.
@Riverpod(keepAlive: true)
class PendingSalesFilter extends _$PendingSalesFilter {
  @override
  ReportPeriod? build() => null;

  void request(ReportPeriod period) => state = period;

  /// يمحو الفلترة بعد تطبيقها.
  ///
  /// مفصولٌ عن القراءة عمداً: القارئ يقرأ في `build`، والمسحُ **تعديلُ
  /// مزوِّد** لا يجوز أثناء البناء. فتُقرأ هنا ويُمحى هناك — بعد الإطار.
  void clear() => state = null;
}
