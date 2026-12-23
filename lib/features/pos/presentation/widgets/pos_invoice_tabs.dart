import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';

/// وصفُ لسانٍ للعرض — ما يحتاجه الشريط ولا يملكه.
///
/// الشريط لا يرى حالة الفاتورة ولا أسطرها: يعرف عنوانها وأنّ فيها شيئاً،
/// وذلك كافٍ. وإعطاؤه الحالة كان سيربط رسمَ الشريط بإعادة بناء كل فاتورة.
class PosInvoiceTabInfo {
  const PosInvoiceTabInfo({
    required this.id,
    required this.title,
    required this.hasLines,
  });

  final String id;
  final String title;

  /// فيها أسطر — تأخذ نقطةً تُميّزها عن لسانٍ فارغ.
  final bool hasLines;
}

/// ألسنة الفواتير المفتوحة فوق لوحة الفاتورة.
///
/// الصيدلية تخدم زبونين في آنٍ واحد كثيراً: يأتي الثاني وأحدهما يبحث عن
/// نقوده، فيُفتَح لسانٌ ثانٍ ويُكمَل الأول حين يعود. وبلا ألسنة كان على
/// الكاشير أن يمسح فاتورةً نصف مكتملة أو يُطالب الزبون بالانتظار.
class PosInvoiceTabs extends StatelessWidget {
  const PosInvoiceTabs({
    required this.tabs,
    required this.activeId,
    required this.onSelect,
    required this.onClose,
    required this.onAdd,
    super.key,
  });

  final List<PosInvoiceTabInfo> tabs;
  final String activeId;
  final ValueChanged<String> onSelect;

  /// `null` حين يبقى لسانٌ واحد: شاشةُ بيعٍ بلا فاتورةٍ مفتوحة لا معنى لها.
  final ValueChanged<String>? onClose;

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;

    return Container(
      height: AppPosSizes.toolbarHeight,
      decoration: BoxDecoration(
        color: pos.invoiceMuted,
        border: Border(bottom: pos.hairlineSide),
      ),
      child: Row(
        children: [
          Expanded(
            child: ScrollConfiguration(
              // السحب بالفأرة — ويندوز يُعطّله افتراضياً.
              behavior: const _DragWithMouseBehavior(),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                itemCount: tabs.length,
                separatorBuilder: (_, _) => AppSpacing.gapXs,
                itemBuilder: (_, i) {
                  final tab = tabs[i];
                  return _Tab(
                    info: tab,
                    selected: tab.id == activeId,
                    onTap: () => onSelect(tab.id),
                    onClose: onClose == null ? null : () => onClose!(tab.id),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
            child: IconButton(
              icon: const Icon(Icons.add),
              iconSize: AppSizes.iconMd,
              // أخضرُ وحدَه في شريطٍ رماديّ: «افتح فاتورةً أخرى» هو الفعل
              // الوحيد فيه، وبقيّتُه ألسنةٌ تُنقَر لا أفعال.
              color: context.pos.primary,
              tooltip: 'فاتورة جديدة',
              onPressed: onAdd,
            ),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatefulWidget {
  const _Tab({
    required this.info,
    required this.selected,
    required this.onTap,
    required this.onClose,
  });

  final PosInvoiceTabInfo info;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onClose;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pos = context.pos;
    final primary = pos.primary;
    final selected = widget.selected;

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
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.md,
              end: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              // المفتوحة بيضاء كاللوحة تحتها، فتُقرأ امتداداً لها لا شريحةً
              // فوقها؛ وغيرُها تبقى على لون الأرضية.
              color: selected
                  ? pos.invoiceSurface
                  : (_hovered ? pos.primarySoft : Colors.transparent),
              borderRadius: AppPosSizes.chipRadius,
              border: Border.all(
                color: selected ? primary : pos.hairline,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.info.hasLines) ...[
                  // نقطةٌ لا رقم: «فيها شيء» كلّ ما يُحتاج معرفته من الخارج،
                  // وعددُ الأسطر يُقرأ داخلها.
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  AppSpacing.gapSm,
                ],
                Text(
                  widget.info.title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? pos.textPrimary : pos.textMuted,
                  ),
                ),
                AppSpacing.gapXs,
                SizedBox(
                  width: AppPosSizes.lineMenuButton,
                  height: AppPosSizes.lineMenuButton,
                  child: IconButton(
                    icon: const Icon(Icons.close),
                    iconSize: AppSizes.iconXs,
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'إغلاق الفاتورة',
                    color: pos.textMuted,
                    onPressed: widget.onClose,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
