import 'package:flutter/widgets.dart';

/// Spacing scale — use these instead of ad-hoc numbers so padding/gaps are
/// consistent everywhere. 4-pt based.
abstract final class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  // Ready-made gap widgets (vertical / horizontal).
  static const Widget gapXs = SizedBox(height: xs, width: xs);
  static const Widget gapSm = SizedBox(height: sm, width: sm);
  static const Widget gapMd = SizedBox(height: md, width: md);
  static const Widget gapLg = SizedBox(height: lg, width: lg);
  static const Widget gapXl = SizedBox(height: xl, width: xl);

  static const Widget vSm = SizedBox(height: sm);
  static const Widget vMd = SizedBox(height: md);
  static const Widget vLg = SizedBox(height: lg);
  static const Widget vXl = SizedBox(height: xl);

  static const Widget hSm = SizedBox(width: sm);
  static const Widget hMd = SizedBox(width: md);
  static const Widget hLg = SizedBox(width: lg);
}

/// Corner radii.
abstract final class AppRadius {
  const AppRadius._();

  /// استدارة خفيفة جداً — لعناصر شريط أدوات الفاتورة: تكسر حدّة الزاوية
  /// وتُبقي الحقل مستطيلاً واضح الإطار.
  static const double xs = 6;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double pill = 999;

  static const BorderRadius brXs = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius brSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius brMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius brLg = BorderRadius.all(Radius.circular(lg));
}

/// إيقاعُ الحركة العام — قيمةٌ واحدة لاستجابة العنصر لا رقمٌ في كل ودجة.
///
/// نظيرتُها في نقطة البيع [PosMotion] بالقيم نفسها: الشاشةُ هناك تُعرّف
/// إيقاعَها صراحةً لأنها تملك لوحتَها، والبقيةُ تقرأ من هنا.
abstract final class AppMotion {
  const AppMotion._();

  /// استجابةُ عنصرٍ للمسّ أو التمرير (خانةُ مبدّل، شريحة، صفّ).
  static const Duration control = Duration(milliseconds: 160);

  static const Curve curve = Curves.easeOutCubic;
}

/// Fixed component sizes (heights, icon sizes) for a consistent rhythm.
abstract final class AppSizes {
  const AppSizes._();

  static const double buttonHeight = 50;
  static const double buttonHeightSm = 40;
  static const double inputHeight = 54;

  /// ارتفاع عناصر شريط أدوات الفاتورة (تاريخ/عملة/عميل/حساب/طريقة دفع/وصفة).
  /// قيمة واحدة لكل العناصر حتى تتحاذى رأسياً على خط واحد بلا تفاوت.
  /// ارتفاع حقول شريط الفاتورة (التاريخ، العملة، طريقة الدفع، الحساب…).
  ///
  /// رُفع إلى ٥٦: الحقول تُقرأ وتُنقَر طول اليوم، وارتفاعٌ أوسع يُسهّل
  /// إصابتها بالفأرة ويُبعد نصّها عن حدّها فيصير أهدأ للعين.
  static const double toolbarFieldHeight = 50;

  /// مفتاح الوصفة الطبية — **أقصر من الحقول عن قصد**: هو خيارٌ ثنائي لا
  /// حقل إدخال، فتمييزه بالحجم يُقرأ قبل قراءة نصّه، ويخفّ ثقله البصري في
  /// شريطٍ مزدحم.
  static const double toolbarToggleHeight = 40;

  /// صفُّ الإعدادات — أقلُّ ارتفاعٍ له، ومربّعُ أيقونته.
  ///
  /// الارتفاعُ حدٌّ أدنى لا ثابت: الصفُّ ينمو بشرحه حين يطول، ويبقى هدفَ
  /// فأرةٍ مريحاً حين لا شرحَ فيه.
  static const double settingsRowMinHeight = 56;
  static const double settingsIconTile = 32;

  static const double iconXs = 16;
  static const double iconSm = 18;
  static const double iconMd = 22;
  static const double iconLg = 28;

  /// Max content width on large screens (keeps forms readable on tablet/desktop).
  static const double maxContentWidth = 560;
}

/// Desktop-specific layout dimensions.
abstract final class AppDesktopSizes {
  const AppDesktopSizes._();

  static const double titleBarHeight = 40;
  static const double sidebarExpanded = 240;
  static const double sidebarCollapsed = 64;
  static const double sidebarItemHeight = 40;
  static const double sidebarSectionHeaderHeight = 28;

  /// Minimum supported window width.
  static const double minWindowWidth = 1280;
}

/// أبعاد واجهة نقطة البيع (POS) — واجهة الإقلاع.
///
/// مُجمَّعة هنا لا داخل الودجات: الشاشة لوحتان متجاورتان يحكمهما إيقاع واحد
/// (ارتفاع السطر، ارتفاع رأس الجدول، عرض الحقل داخل السطر)، وتفاوتُ رقمٍ
/// واحد بينها يُرى فوراً. تغييرُ الإيقاع يحدث هنا مرّة لا في ستّة ملفات.
///
/// النِّسَب (لا الأعراض الثابتة) للوحة الفاتورة: الشاشات تتراوح بين 1366
/// و1920 عرضاً، والعرض الثابت يصلح لإحداها ويضيق أو يتبدّد في الأخرى.
abstract final class AppPosSizes {
  const AppPosSizes._();

  /// شريط الأدوات العلوي — العميل/العملة/البحث/حالة الاتصال.
  static const double toolbarHeight = 56;

  /// مقبض السحب بين اللوحتين: منطقة الالتقاط عريضة والخطّ المرسوم شعري،
  /// فالمقبض سهل الإصابة بالفأرة وخفيف على العين.
  static const double dividerHitWidth = 10;
  static const double dividerLineWidth = 1;

  /// لوحة الفاتورة — حدّ أدنى بالبكسل وحدود نسبية من العرض المتاح.
  ///
  /// الحدّ الأدنى ليس ذوقاً: مجموع الأعمدة الثابتة والحشوات ٣٣٢ بكسلاً في
  /// الوضع الكامل (٢٩٦ في المضغوط — انظر [invoiceCompactWidth])، ودونه يبقى
  /// لاسم الدواء أقلّ من ١١٠ فيُقصّ اسمُ كل دواء تقريباً. أي تعديل لعرض
  /// عمود يُراجَع معه هذان الرقمان.
  ///
  /// ضاقت اللوحة (٣٤٪ ← ٢٨٪) بعد أن نُزع رمزُ العملة من إجمالي السطر: عملةُ
  /// الفاتورة واحدة ومكتوبةٌ في الملخّص وشريط الأدوات، وتكرارُها في كل سطر
  /// كان يقتطع عرضاً ويُقصّ الرقم نفسه الذي جاء يُعرّفه («…S 414.88»).
  static const double invoiceMinWidth = 440;
  static const double invoiceDefaultFraction = 0.28;
  static const double invoiceMaxFraction = 0.55;

  /// حشوة أفقية داخل لوحة الفاتورة — رأس الجدول وسطوره وكتلة الملخّص على
  /// محور واحد، فتُقرأ الأعمدة عموداً لا سلسلةَ صفوفٍ متزحزحة.
  static const double invoicePadding = AppSpacing.md;

  /// جدول الفاتورة.
  static const double tableHeaderHeight = 38;
  static const double lineRowHeight = 56;
  static const double summaryRowHeight = 32;

  /// أعمدة ثابتة العرض في سطر الفاتورة.
  static const double totalColumnWidth = 60;

  /// زرّ قائمة السطر (⋮) — الدفعة وخصم السطر وحذفه. أوسع من أيقونةٍ عارية:
  /// هو هدفُ نقرٍ متكرّر، لا زينة في نهاية الصف.
  static const double lineMenuButton = 28;

  /// زرّ حذف السطر — **ظاهرٌ بذاته** لا مخبوءٌ في القائمة: الحذف أكثر ما
  /// يُفعَل بسطرٍ بعد تعديل كميّته، وإخفاؤه خلف «⋮» كان يكلّف نقرتين في كل
  /// مرّة. ويبقى في القائمة أيضاً، فلا يفقده مَن تعوّده هناك.
  static const double lineDeleteButton = 26;

  /// دون هذا العرض تنزوي لوحةُ الفاتورة إلى وضعٍ مضغوط: يُطوى زرُّ الحذف
  /// المستقلّ في قائمة «⋮» ويضيق عدّاد الكمية، فيبقى لاسم الدواء عرضٌ
  /// يُقرأ. القيمة = مجموع الأعمدة الثابتة في الوضع الكامل (٣٣٢) + أقلّ
  /// عرضٍ مقبولٍ للاسم (٨٨).
  static const double invoiceCompactWidth = 420;

  static const double columnGap = AppSpacing.xs + 2;

  /// عدّاد الكمية داخل السطر — مربّعان بحدٍّ أخضر حول الحقل.
  static const double stepperButton = 26;

  /// عدّادُ الوضع المضغوط: يسترجع أربعة بكسلات لصالح اسم الدواء.
  static const double stepperButtonCompact = 24;

  /// حقل التحرير داخل السطر.
  static const double inlineFieldHeight = 34;
  static const double inlineFieldWidth = 60;
  static const double qtyFieldWidth = 44;

  /// كروت الكتالوج — أقلّ عرض للكرت، والشبكة تملأ ما بقي بنفسها.
  ///
  /// الأبعاد مأخوذة من الكرت المرجعي: **254×168** (نسبة 1.51) — عريضٌ لا
  /// مربّع، لكن فيه من الارتفاع ما يسع ثلاثة أسطر (اسم · متاح · سعر) إلى
  /// جانب أيقونةٍ كبيرة. المربّع التامّ كان يقصّ الاسم، والعريض المفرط
  /// (2.1) كان يضغط الأسطر الثلاثة في سطرين.
  static const double productCardMinWidth = 254;

  /// **ارتفاعٌ ثابت لا نسبة أبعاد.** الشبكة تُضيّق الكرت ليقسم عرض الصفّ،
  /// والنسبةُ كانت تُقصّره معه: كرتٌ بعرض ٢٠٥ يصير ارتفاعه ١٣٦ فلا يسع
  /// الاسمَ والأيقونة، فيتجاوز محتواه حدوده. وتثبيتُ الارتفاع يجعل الكرت
  /// يضيق عرضاً فقط — وهو ما يحتمله الاسم المقصوص، لا ما يحتمله التخطيط.
  static const double productCardHeight = 168;

  /// حدّ الكرت — **عرضٌ واحد لحالاته الثلاث** (ساكن · تحت الفأرة · مختار)،
  /// واللونُ وحده يتبدّل. حدٌّ يغلُظ عند التمرير يُزحزح محتوى الكرت بكسلاً،
  /// فترتجف الشبكةُ كلّها كلّما مرّت الفأرة فوق كرت.
  static const double cardBorder = 1.4;

  /// مربّع أيقونة التصنيف في الكرت — **صغيرٌ في الزاوية** لا نصفُ الكرت.
  ///
  /// كان ٨٨: يصلح حين تحمل الأيقونة صورةَ منتج، ولا يصلح حين تحمل شكلاً
  /// صيدلانياً — فالشكل معلومةٌ واحدة لا تستحقّ ثلث الكرت، والعرضُ الذي
  /// يُفرَّغ يذهب إلى اسم الدواء وهو ما يُمسَح الكرت بحثاً عنه.
  static const double productIconBox = 40;

  /// شارةُ «على الفاتورة» في زاوية الكرت — تحمل كميّة الدواء عليها.
  static const double cardBadgeHeight = 20;

  /// سقفُ عرضها حين يتّسع الكرت. كميةٌ بستّ خانات (يكتبها مَن أخطأ في حقل
  /// الكمية) كانت تدفع اسمَ التصنيف إلى عرضٍ سالب.
  static const double cardBadgeMaxWidth = 64;

  /// شارةُ حالة المخزون أسفل الكرت.
  static const double stockBadgeHeight = 22;

  /// سقفُ عرضها في كرتٍ متّسع. تحتضن نصّها وتأخذ ما يحتاجه («نفد المخزون»
  /// أطولُ ما فيه)، والسقفُ يمنع وحدةً طويلة الاسم («علبة ٢٠ حبة مغلّفة») من
  /// ابتلاع السطر كلّه وترك السعر بلا موضع. وفي كرتٍ ضيّق يَنزل السقفُ معه
  /// إلى ٦٠٪ من عرض الصفّ — انظر `_badgeCap` في `pos_product_card.dart`.
  static const double stockBadgeMaxWidth = 112;

  /// مبدّل عملة الفاتورة — أقلّ عرضٍ لخانةٍ واحدة فيه.
  ///
  /// دونه لا يسع رمزُ العملة بثلاثة حروف، فينقلب المبدّل إلى زرٍّ واحد يفتح
  /// قائمة البحث بدل أن يعرض الخانات كلّها مقصوصة.
  ///
  /// ٤٢ لا ٤٦: «SYP» بخطّ الشريحة يشغل ٢٦ بكسلاً وحشوتُه ٨، فأربعون تكفيه
  /// بسعة. والفارقُ الأربعةُ ليس تجميلاً — عنده تنقلب صيدليةٌ بأربع عملات
  /// من مبدّلٍ بنقرةٍ واحدة إلى زرٍّ يفتح نافذةً في كل تبديل.
  static const double currencySegmentMinWidth = 42;

  /// ارتفاع المبدّل — مطابقٌ لحقول شريط الفاتورة فيتحاذى معها على خطّ واحد.
  static const double currencySwitchHeight = AppSizes.toolbarFieldHeight;

  /// شريط تصفية الشركات.
  static const double chipBarHeight = 46;
  static const double chipHeight = 34;
  static const double chipPaddingX = AppSpacing.md + 2;

  /// استدارة الشريحة — **ثمانية لا كبسولة**.
  ///
  /// الكبسولة الكاملة (`pill`) تقرأ الشريحةَ وسماً أو بطاقةَ حالة، وهذه
  /// أزرارُ تصفيةٍ تُنقر طول اليوم؛ والزاوية المعتدلة تُبقيها في عائلة بقية
  /// الشاشة (حقول الشريط 6، الكروت 12) بدل أن تشذّ عنها.
  static const BorderRadius chipRadius = AppRadius.brSm;
}
