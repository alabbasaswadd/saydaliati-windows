import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/manufacturers/domain/entities/manufacturer.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';

/// شريط تصفية الشركات — شريحةٌ لكل شركة بلونها الثابت.
///
/// اللون هو ما يُصفَّى به فعلاً: الكاشير يتعلّم بعد يومٍ أن «الزرقاء شركة
/// كذا»، فيقصد الشريحةَ بلونها قبل أن يقرأ اسمها، وكروتُ تلك الشركة في
/// الشبكة تحمل اللون نفسه فيتأكّد من إصابته بلا قراءةٍ ثانية.
///
/// شرائح مبنيّة يدوياً لا [FilterChip]: الأخير يأخذ ألوانه من `chipTheme`
/// العام، ولا سبيل إلى إعطاء كل شريحةٍ لونها دون تجاوز الثيم بـ`copyWith`
/// عند كل عنصر — وهو ما يُفرّق المظهر عن مصدره.
///
/// الشريط **يلاحق المختارة**: الاختيار قد يأتي من البحث لا من نقرةٍ عليها،
/// فتصير شركةٌ خارج مجال الرؤية مختارةً بلا أن يُرى ذلك.
///
/// ويُسحَب بالفأرة وبعجلتها. فلاتر على ويندوز تُعطّل سحبَ المؤشّر افتراضياً
/// (`dragDevices` تستثني الفأرة لأن السحب فيها يعني التحديد عادةً)، وعجلةُ
/// الفأرة تُمرّر عمودياً فقط — فشريطٌ أفقي بلا هذين يبدو عالقاً لمن لا
/// يملك شاشة لمس: الشركات بعد العاشرة لا سبيل إليها.
class PosManufacturerBar extends StatefulWidget {
  const PosManufacturerBar({
    required this.manufacturers,
    required this.accents,
    required this.selectedId,
    required this.onSelected,
    super.key,
  });

  final List<Manufacturer> manufacturers;

  /// معرّف الشركة ← لونها. يُحسَب مرّةً في الأب ويُمرَّر إلى الشريط والكروت
  /// معاً — فلا يختلف لونُ الشريحة عن لون كروتها بحال.
  final Map<String, Color> accents;

  /// `null` = «الكل».
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  @override
  State<PosManufacturerBar> createState() => _PosManufacturerBarState();
}

class _PosManufacturerBarState extends State<PosManufacturerBar> {
  static const _allKey = '*';

  final _scrollController = ScrollController();
  final _chipKeys = <String, GlobalKey>{};

  @override
  void didUpdateWidget(PosManufacturerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId) _revealSelected();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// يُمرّر الشريط حتى تتوسّط الشريحةُ المختارة مجالَ الرؤية.
  ///
  /// بعد الإطار: الشريحة قد تكون بُنيت للتوّ في هذا الإطار نفسه، فلا سياق
  /// لها بعد ولا موضع يُمرَّر إليه.
  void _revealSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final context = _chipKeys[widget.selectedId ?? _allKey]?.currentContext;
      if (context == null) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: PosMotion.panelSwitch,
        curve: PosMotion.curve,
      );
    });
  }

  GlobalKey _keyFor(String id) => _chipKeys.putIfAbsent(id, GlobalKey.new);

  @override
  Widget build(BuildContext context) {
    if (widget.manufacturers.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: AppPosSizes.chipBarHeight,
      child: Listener(
        // عجلة الفأرة عموديةٌ والشريط أفقي: بلا هذا التحويل لا تفعل العجلة
        // شيئاً فوقه. تُحوَّل الحركة الرأسية فقط — والأفقية (لوحة اللمس)
        // يتولّاها Scrollable نفسه، فلا تُعالَج مرّتين.
        onPointerSignal: _onPointerSignal,
        child: ScrollConfiguration(
          behavior: const _DragWithMouseBehavior(),
          child: ListView.separated(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            itemCount: widget.manufacturers.length + 1,
            separatorBuilder: (_, _) => AppSpacing.gapSm,
            itemBuilder: (_, i) {
              if (i == 0) {
                return _Chip(
                  key: _keyFor(_allKey),
                  label: AppStrings.all,
                  accent: PosPalette.neutral(context),
                  selected: widget.selectedId == null,
                  onTap: () => widget.onSelected(null),
                );
              }
              final m = widget.manufacturers[i - 1];
              return _Chip(
                key: _keyFor(m.id),
                label: m.name,
                accent: widget.accents[m.id] ?? PosPalette.neutral(context),
                selected: widget.selectedId == m.id,
                onTap: () =>
                    widget.onSelected(widget.selectedId == m.id ? null : m.id),
              );
            },
          ),
        ),
      ),
    );
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (!_scrollController.hasClients) return;
    // حركةٌ أفقية أصلاً: يتولّاها Scrollable.
    if (event.scrollDelta.dx != 0) return;

    final position = _scrollController.position;
    final target = (_scrollController.offset + event.scrollDelta.dy).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _scrollController.jumpTo(target);
  }
}

/// يسمح بسحب الشريط **بالفأرة**، لا باللمس وحده.
///
/// السلوك الافتراضي يستثني الفأرة لأن سحبها في قائمةٍ عمودية يعني التحديد؛
/// وهنا لا نصّ يُحدَّد ولا بديل عن السحب على جهاز سطح مكتب.
class _DragWithMouseBehavior extends MaterialScrollBehavior {
  const _DragWithMouseBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

class _Chip extends StatefulWidget {
  const _Chip({
    required this.label,
    required this.accent,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_Chip> createState() => _ChipState();
}

class _ChipState extends State<_Chip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    // التمرير يُعامَل كاختيارٍ مؤقّت: الشريحة تمتلئ بلونها تحت الفأرة، فيرى
    // المستخدم أثر النقرة قبل أن ينقر.
    final active = widget.selected || _hovered;

    return Center(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: PosMotion.control,
            curve: PosMotion.curve,
            height: AppPosSizes.chipHeight,
            padding: const EdgeInsets.symmetric(
              horizontal: AppPosSizes.chipPaddingX,
            ),
            alignment: Alignment.center,
            decoration: pos.manufacturerChip(
              accent: widget.accent,
              selected: active,
            ),
            child: AnimatedDefaultTextStyle(
              duration: PosMotion.control,
              curve: PosMotion.curve,
              style:
                  pos.chipLabel(accent: widget.accent, selected: active) ??
                  const TextStyle(),
              child: Text(widget.label, maxLines: 1),
            ),
          ),
        ),
      ),
    );
  }
}
