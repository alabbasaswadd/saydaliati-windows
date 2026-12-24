/// صيدليتي — Design Tokens (Desktop Edition)
///
/// Single source of truth for the brand's visual identity.
/// The actual runtime values live in app_colors.dart, app_typography.dart, and
/// app_spacing.dart. This file is a human-readable catalog used as a reference
/// when building new screens or components.
///
/// Rule: Every new element must use a token from this catalog. If a value does
/// not exist here, add the token here first, then implement it.
library design_tokens;

// ─── COLOR TOKENS ──────────────────────────────────────────────────────────
//
// Brand — Emerald pharmacy green
//   primary:       #0FA06A  (main interactive elements, sidebar active state)
//   primaryDark:   #0B7A50  (pressed states, dark mode primary)
//   primaryLight:  #45C295  (light accents, dark mode primary)
//   secondary:     #2F80ED  (medical blue, secondary actions)
//   secondaryContainer:   #E4EEFC / onSecondaryContainer:   #123F7D  (light)
//   secondaryContainer:   #152A41 / onSecondaryContainer:   #A8CBF7  (dark)
//     تُملأ صراحةً: الخانة المتروكة في ColorScheme تسقط إلى `secondary`،
//     فيصير كل ما يقرأها (الخانة المفتوحة في SegmentedButton، دائرة أيقونة
//     في حوار) أزرقَ مملوءاً في تطبيقٍ أخضر.
//
// Semantic
//   success:  #16A34A
//   warning:  #E0A400
//   error:    #DC2626
//   info:     #2563EB
//
// Light surface
//   background: #F4F8F6  (mint-tinted scaffold, sidebar bg)
//   surface:    #FFFFFF  (cards, title bar, dialog backgrounds)
//   card:       #FFFFFF
//   textPrimary:    #12261E
//   textSecondary:  #5E7469
//   border:     #E1EAE5
//   divider:    #EDF3EF
//   disabled:   #BAC7C0
//
// Dark surface
//   backgroundDark: #0E1613
//   surfaceDark:    #14201B
//   cardDark:       #192720
//   textPrimaryDark:    #E6F0EB
//   textSecondaryDark:  #93A89F
//   borderDark:     #263831
//   dividerDark:    #21322B

// ─── TYPOGRAPHY TOKENS ─────────────────────────────────────────────────────
//
// Family: Cairo (Arabic-first variable weight, loaded from assets/fonts/Cairo-Variable.ttf)
//
// Scale (size / weight / line-height):
//   displaySmall:    30 / 700 / 1.25
//   headlineMedium:  24 / 700 / 1.30
//   headlineSmall:   20 / 700 / 1.30
//   titleLarge:      18 / 600 / 1.35
//   titleMedium:     16 / 600 / 1.40
//   titleSmall:      14 / 600 / 1.40  (textSecondary color)
//   bodyLarge:       16 / 400 / 1.50
//   bodyMedium:      14 / 400 / 1.50
//   bodySmall:       12 / 400 / 1.45  (textSecondary color)
//   labelLarge:      14 / 600 / 1.20
//   labelMedium:     12 / 500 / 1.20  (textSecondary color)
//   labelSmall:      11 / 500 / 1.20  (textSecondary color)

// ─── SPACING TOKENS ────────────────────────────────────────────────────────
//
// 4-pt base scale:
//   xs:  4
//   sm:  8
//   md:  12
//   lg:  16
//   xl:  24
//   xxl: 32
//
// Border radius:
//   xs:   6
//   sm:   8
//   md:   12
//   lg:   16
//   pill: 999

// ─── DESKTOP LAYOUT TOKENS ─────────────────────────────────────────────────
//
// Title bar:    height 40px
// Sidebar:      expanded 240px / collapsed 64px
// Sidebar item: height 40px
// Section header: height 28px
// Min window:   1280px wide
// Target:       1366px wide (laptop) / 1920px wide (desktop)

// ─── COMPONENT TOKENS ──────────────────────────────────────────────────────
//
// Button:       height 50px (normal), 40px (small)
// Input:        height 54px
// Toolbar field: height 48px  (invoice top bar: date / currency / customer /
//               account / payment method / prescription — one shared height so
//               every control sits on the same baseline)
//               radius=xs(6), border=1px neutral (textSecondary@40% on surface), label=labelMedium,
//               value=bodyMedium in black, leading/trailing icon=16 muted
//               hover: border=primary@45%, leading icon=primary
//               focus: border=primary 1.4px, label=primary
// Icon:         16 (xs) / 18 (sm) / 22 (md) / 28 (lg)
// Card:         bg=surface, elevation=0, border=1px border-color, radius=lg(16)
// Dialog:       bg=card, radius=lg(16), title=titleLarge
// Sidebar item active:  bg=primary@12%, icon+text=primary
// Settings row (SettingsRow — صفُّ الإعدادات على سطح المكتب):
//               أقلّ ارتفاع 56 · حشوة lg/md · أيقونة في مربّع 32 بـprimary@12%
//               العنوان bodyMedium/600 · الشرح bodySmall بـtextSecondary
//               تحت الفأرة (القابل للنقر فقط): bg=primary@5%
//               صفٌّ يفتح صفحة: سهم north_east مكتوم — لا chevron الموبايل
//               المجموعة: رأسٌ titleSmall/700 بأيقونة primary فوق بطاقةٍ
//               صفوفُها يفصلها خطٌّ شعريّ، وحاشيةٌ اختيارية بأيقونة info
// Segmented pill (AppSegmentedPill — مبدّل الخيارات في كل الشاشات):
//               المسار: surface + حدّ border + radius md(12) + حشوة xs(4)
//               الخانة: radius sm(8) · حشوة md/sm (الكثيف: sm+2 / xs)
//               مفتوحة:     bg=primary@12% · نصّ primary · 700
//               تحت الفأرة: bg=primary@6%  · نصّ primary
//               ساكنة:      شفّافة · نصّ onSurface · 500
//               النصّ labelMedium (الكثيف labelSmall) · الأيقونة sm(18)/xs(16)
//               النبرة الممتلئة (نقطة البيع وحدها): مفتوحة = primary مملوء
//               ونصّ onPrimary — PosTheme.segmentedColors
// Switch:       مفتوح: مسار=primary · إبهام=onPrimary · بلا حدّ
//               مطفأ:  مسار=surfaceContainerHighest · حدّ border · إبهام=muted
//               معطّل: مسار=disabled@24% · إبهام=disabled
// Sidebar item hover:   bg=primary@6%, icon+text=onSurface
// Window controls hover (close): bg=#C42B1C, icon=white
// Window controls hover (other): bg=onSurface@8%

// ─── ELEVATION / SHADOW ────────────────────────────────────────────────────
//
// Cards:        0 elevation (border-only)
// Sidebar:      right border 1px border-color
// Title bar:    bottom border 1px border-color
// Dialogs:      standard Material shadow (elevation 3)

// ─── POS (نقطة البيع) ──────────────────────────────────────────────────────
//
// واجهة الإقلاع. لوحتان: كتالوج الأدوية (بداية RTL = يمين) ولوحة الفاتورة
// (نهاية RTL = يسار)، يفصلهما مقبض سحب. اللغة البصرية «بسيطة نظيفة»: أرضيةٌ
// رمادية فاتحة جداً، كروتٌ بيضاء موحّدة، حدودٌ شعرية، وظلالٌ تكاد لا تُرى —
// واللونُ محجوزٌ لثلاثة معانٍ لا غير: الأخضرُ للهوية والأسعار، والبرتقاليُّ
// للتحذير، والأحمرُ للخطأ ونفاد المخزون.
//
// القيم الحيّة: AppPosSizes (app_spacing.dart) + PosBrand/PosTheme/PosCategory
// (features/pos/presentation/theme/pos_theme.dart). أي قيمة جديدة تُسجَّل هنا
// أولاً ثم تُنفَّذ هناك — لا أرقام ولا ألوان مباشرة في ودجات POS.
//
// Brand (PosBrand — صريحةٌ في السمة الفاتحة، ومشتقّةٌ من الثيم في الداكنة)
//   primary:        #119B70   أخضر الصيدلية — وهو لون الأسعار نفسه
//   primaryDeep:    #0C7554   نصٌّ أخضر فوق الأسطح النعناعية (تباين كافٍ)
//   primarySoft:    #E8F4F0   أرضية «مُختار» و«تحت الفأرة»
//   background:     #F5F7F8   أرضية الكتالوج وكتلة الملخّص ورأس الجدول
//   surface:        #FFFFFF   الكرت ولوحة الفاتورة
//   text:           #263238   النصّ الأساسي
//   textMuted:      #6B7D86   رأس عمود · وحدة · تسمية ملخّص
//   border:         #E5EAEC   كلّ الحدود الشعرية
//   warning:        #E08700   مخزونٌ منخفض · صلاحيةٌ توشك
//   danger:         #E02B20   نفاد المخزون · الخصم · حذف السطر
//
// Layout
//   toolbar height:        56
//   panel divider:         10 (مقبض السحب) / خط 1px
//   invoice panel:         min 440px · افتراضي 28% · أقصى 55% من العرض
//   invoice compact:       < 420px → يُطوى زرّ الحذف في «⋮» ويضيق العدّاد
//   invoice padding:       12 أفقياً (رأس + سطور + ملخّص على محور واحد)
//   table header height:   38
//   line row height:       56
//   summary row height:    32
//   column gap:            6
//   total column:          60 · line menu (⋮): 28 · delete: 26
//   product card:          254 عرضاً (أقصى) × 168 ارتفاعاً **ثابتاً**
//                          (mainAxisExtent لا childAspectRatio — النسبة
//                           تُقصّر الكرت مع ضيق الصفّ فيتجاوز محتواه)
//   card border:           1.4 — **عرضٌ واحد للحالات الثلاث**، اللون وحده
//                          يتبدّل (حدٌّ يغلُظ عند التمرير يُرجّ الشبكة)
//   product icon box:      40 × 40 (زاويةُ الكرت، لا نصفُه)
//   card badge / stock:    20 / 22 ارتفاعاً
//   stepper button:        26 × 26 (24 في الوضع المضغوط)
//   inline field:          34 ارتفاعاً · 60 (إفرادي) / 44 (كمية)
//   chip bar:              46 · الشريحة 34 · حشوة أفقية 14 · radius sm(8)
//
// Surfaces — الأرضية والكرت متبادلا الدور عن بقية التطبيق:
//   catalog bg:    background  (#F5F7F8 — الأرضية هي المستوى الهادئ)
//   invoice bg:    surface     (#FFFFFF — سطح العمل يرتفع عن الأرضية)
//   card:          surface     (#FFFFFF **موحَّد**) + حدّ 1.4 + radius md(12)
//                  + ظلّ ساكن black@3% (0 1 4) يفصله عن الأرضية
//   card hover:    حدّ primary@55% + ظلّ primary@12% (0 4 12) — بلا تكبير
//   card selected: أرضية primarySoft + حدّ primary + ظلّ primary@16%
//                  («مُختار» = على الفاتورة المفتوحة الآن، مع شارة الكمية)
//   card icon box: accent@12% (18% إن كان مختاراً) + radius sm(8)
//   table header:  background  (شريط تمييز خافت لا خطّ ثقيل)
//   summary block: background + حدّ علويّ شعري — الملخّص وزرّ الحفظ كتلةٌ
//                  واحدة مثبَّتة أسفل اللوحة خارج قائمة الأسطر
//   net total box: primarySoft + حدّ primary@22% + radius sm(8)
//   row hover:     primary@5%
//   tabs bar:      background · اللسان المفتوح surface + حدّ primary 1.4
//
// Accents
//   الإجمالي:        text · bodyMedium · 700 · tabularFigures
//   المبلغ الصافي:   primaryDeep · titleMedium · 800 في صندوقه الأخضر
//   سعر الكرت:       primary · labelLarge · 800 (الأخضر = السعر)
//   خصم (سطر/فاتورة): danger  (نقصانٌ يُقرأ على أنه نقصان)
//   مخزون منخفض:     warning · نفد: danger — كلاهما في شارةٍ بنقطةٍ ملوّنة
//   زر الحفظ:        primary filled · ارتفاع buttonHeight(50) · بعرض اللوحة
//
// Typography — Cairo، وأرقامٌ أحاديةُ العرض (tabularFigures) في كل مبلغ
//   رأس العمود:    labelSmall · 700 · textMuted
//   اسم المادة:    bodyMedium · 700 · text  (عريض — هدف المسح البصري)
//   وحدة/تفصيل:    labelSmall · textMuted
//   اسم الكرت:     bodyMedium · 700 · height 1.35 · سطران
//   تصنيف الكرت:   labelSmall · 700 · بلون التصنيف
//
// Iconography — **لا صور للأدوية، ولا تُضاف**: صورةُ علبةٍ لا تُفرّق دواءً
// عن دواء، والشكلُ الصيدلاني يفعل ما كانت الصورة تَعِد به.
//   الأيقونة والـaccent من PosCategory.iconOf/colorOf حسب DosageForm:
//     أقراص   medication_outlined        #119B70
//     كبسولات local_pharmacy_outlined    #0E7490
//     شراب    medication_liquid_outlined #C2410C
//     حقن     vaccines_outlined          #2563EB
//     كريم    soap_outlined              #DB2777
//     مرهم    healing_outlined           #9333EA
//     جل      bubble_chart_outlined      #0891B2
//     قطرة    water_drop_outlined        #0284C7
//     بخّاخ   air_outlined               #4F46E5
//     تحاميل  medical_services_outlined  #65A30D
//     مسحوق   grain_outlined             #CA8A04
//     غسول    sanitizer_outlined         #BE185D
//     محلول   science_outlined           #0F766E
//   موضعها: زاويةُ الكرت العليا ومعها اسمُ الشكل — والصفُّ تحتها للاسم وحده
//
// Filter chips (شريط الشركات) — **هويّةٌ واحدة لا لونٌ لكل شركة**:
//   مختارة: معبّأة primary + نصّ onPrimary
//   تحت الفأرة: primarySoft + حدّ primary@45% + نصّ primaryDeep
//   ساكنة: surface + حدّ border + نصّ text
//   (اللوحة الثمانية السابقة انتقلت إلى تصنيف الكرت حيث تُفيد عند البيع)
//
// Motion (AppMotion — العام، وPosMotion بالقيم نفسها في شاشة الإقلاع)
//   استجابة عنصر (خانة مبدّل/شريحة/صفّ): 160ms · easeOutCubic
//
// Motion (PosMotion)
//   تبدّل الشبكة بين الشركات: 240ms · easeOutCubic · fade + scale(0.98→1)
//   استجابة عنصر (شريحة/كرت/سطر): 160ms · easeOutCubic

// ─── DIRECTION ─────────────────────────────────────────────────────────────
//
// App locale: ar (Arabic) — full RTL layout via flutter_localizations
// Title bar: always LTR (logo left, window controls right = Windows convention)
// Sidebar: RTL-start (right side of screen in RTL layout)
// Content area: RTL-end (left side of screen in RTL layout)
