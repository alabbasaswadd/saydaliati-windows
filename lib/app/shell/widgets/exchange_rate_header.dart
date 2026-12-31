import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/permissions/permission_codes.dart';
import 'package:saydaliati/core/permissions/permission_providers.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/features/currencies/domain/entities/currency.dart';
import 'package:saydaliati/features/currencies/presentation/providers/currencies_provider.dart';
import 'package:saydaliati/features/currencies/presentation/widgets/exchange_rate_dialog.dart';

/// أسعار صرف العملات الرئيسية (غير الأساسية) — مثبّتة بأعلى يمين الشاشة
/// دوماً (بشريط العنوان، يظهر على كل الصفحات)، مع إمكانية تعديلها بالنقر
/// وتأكيد قبل الحفظ الفعلي (يؤثر مباشرة بتسعير المبيعات/المشتريات الجديدة).
class ExchangeRateHeader extends ConsumerWidget {
  const ExchangeRateHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currencies = ref.watch(currenciesProvider).value ?? const <Currency>[];
    final base = ref.watch(baseCurrencyProvider);
    final canManage = ref.hasPermission(PermissionCodes.accountingManage);
    final foreign = currencies
        .where((c) =>
            !c.isBaseCurrency &&
            c.isActive &&
            // بلا سعر: تذكيرٌ لمن يستطيع تحديده وحده.
            (c.exchangeRate > 0 || canManage))
        .toList();
    if (base == null || foreign.isEmpty) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final c in foreign)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
            child: _RateChip(currency: c, base: base),
          ),
      ],
    );
  }
}

class _RateChip extends StatelessWidget {
  const _RateChip({required this.currency, required this.base});

  final Currency currency;
  final Currency base;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rated = currency.exchangeRate > 0;
    final tone = rated ? theme.colorScheme.primary : context.semantic.warning;
    return InkWell(
      borderRadius: AppRadius.brSm,
      onTap: () => showExchangeRateDialog(context, currency, base),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.08),
          // استدارة خفيفة كحقول شريط الفاتورة: الشريحة هنا قيمةٌ تُقرأ
          // وتُنقَر للتعديل، لا وسمٌ يُزيَّن — فتبقى في عائلة بقية الشريط.
          borderRadius: AppRadius.brXs,
          border: Border.all(color: tone.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.currency_exchange, size: 13, color: tone),
            const SizedBox(width: 4),
            Text(
              rated
                  ? '1 ${currency.code} = ${humanRateText(currency.exchangeRate)} ${base.code}'
                  : 'حدّد سعر ${currency.name}',
              style: theme.textTheme.labelSmall?.copyWith(
                  color: tone, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
