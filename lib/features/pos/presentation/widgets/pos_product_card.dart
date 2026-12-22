import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/medicines/domain/entities/medicine.dart';
import 'package:saydaliati/features/pos/presentation/theme/pos_theme.dart';
import 'package:saydaliati/shared/utils/formatters.dart';

/// كرت دواء في كتالوج نقطة البيع.
///
/// ثلاث معلومات لا أكثر — الاسم، المتاح، السعر — لأنّ الكرت يُقرأ بلمحة لا
/// يُدرَس: الكاشير يمسح الشبكة بعينه بحثاً عن اسم، ثم ينقر. وكلّ سطرٍ رابع
/// كان يُبطئ المسح لا يُثريه.
///
/// الكرت كلّه هدفُ نقر: مساحة 254×168 تُصيبها الفأرة بلا تصويب، وهو ما
/// يُفرّق بين واجهة بيعٍ وواجهة عرض.
///
/// **الاسم يأخذ العرض كلّه في الأعلى، والأيقونة تحته لا بجانبه**: أسماء
/// الأدوية العربية طويلة، وأيقونةٌ بعرض ٨٨ تقتطع ثلث السطر فتُقصّ كلَّ اسم
/// تقريباً. فالصفّ العلويّ خالصٌ للاسم، والأيقونة تنزل إلى صفّ الأرقام حيث
/// الفراغ موجودٌ أصلاً.
///
/// [accent] لون الشركة المصنِّعة — يصبغ الكرت وحدَّه وأيقونته، فتُفرَّق
/// كروتُ شركةٍ عن أخرى بطرف العين.
class PosProductCard extends StatefulWidget {
  const PosProductCard({
    required this.medicine,
    required this.available,
    required this.currencyCode,
    required this.price,
    required this.accent,
    required this.onTap,
    super.key,
  });

  final Medicine medicine;

  /// المتاح في المستودع الافتراضي — مجموع دفعات الدواء.
  final double available;

  /// السعر بعملة الفاتورة المختارة (محوَّلاً، لا سعر الوحدة الخام).
  final double price;

  final String currencyCode;

  /// لون الشركة المصنِّعة — ثابتٌ لكل شركة عبر [PosPalette].
  final Color accent;

  final VoidCallback? onTap;

  @override
  State<PosProductCard> createState() => _PosProductCardState();
}

class _PosProductCardState extends State<PosProductCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final pos = context.pos;
    final enabled = widget.onTap != null;
    final level = PosStockLevel.of(widget.available);
    final unit =
        widget.medicine.units.where((u) => u.isDefault).firstOrNull ??
        widget.medicine.units.firstOrNull;

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: PosMotion.control,
        curve: PosMotion.curve,
        decoration: pos.cardDecoration(
          accent: widget.accent,
          hovered: _hovered && enabled,
          enabled: enabled,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: AppRadius.brMd,
            child: Opacity(
              opacity: enabled ? 1 : 0.55,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // الصفّ العلويّ للاسم وحده — بعرض الكرت كاملاً.
                    Text(
                      widget.medicine.displayName,
                      style: pos.cardTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _stockLabel(unit),
                                style: pos.cardStock(level),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              AppSpacing.gapXs,
                              Text(
                                unit == null
                                    ? 'بلا سعر'
                                    : Formatters.money(
                                        widget.price,
                                        widget.currencyCode,
                                      ),
                                style: unit == null
                                    ? pos.cardStock(PosStockLevel.out)
                                    : pos.cardPrice,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        AppSpacing.hMd,
                        Container(
                          width: AppPosSizes.productIconBox,
                          height: AppPosSizes.productIconBox,
                          decoration: pos.cardIconBox(widget.accent),
                          // دواء لا صندوق: الشاشة كلّها مخزون، فأيقونة
                          // الصندوق لا تُميّز شيئاً — والحبّة تُقرأ على
                          // أنها «مادة دوائية» قبل قراءة الاسم.
                          child: Icon(
                            Icons.medication_outlined,
                            size: AppSizes.iconLg,
                            color: widget.accent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _stockLabel(MedicineUnit? unit) {
    if (widget.available <= 0) return 'نفد المخزون';
    final unitName = unit?.unitName ?? '';
    final qty = Formatters.qty(widget.available);
    return unitName.isEmpty ? qty : '$qty $unitName';
  }
}
