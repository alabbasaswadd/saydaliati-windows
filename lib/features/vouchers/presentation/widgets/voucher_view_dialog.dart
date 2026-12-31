import 'package:flutter/material.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/vouchers/domain/entities/voucher.dart';
import 'package:saydaliati/shared/utils/formatters.dart';

/// عرضُ سندٍ بأسطره كلِّها — للقراءة فقط.
///
/// السندُ المولّد من فاتورة يقول هنا من أين جاء ولماذا لا يُعدَّل، وزرُّه
/// يفتح مصدره: هناك يُعدَّل أو يُحذف، فيتغيّر السند معه.
Future<void> showVoucherViewDialog(
  BuildContext context, {
  required Voucher voucher,
  String baseSymbol = '',
  VoidCallback? onOpenOrigin,
}) =>
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        final semantic = dialogContext.semantic;
        final v = voucher;
        final muted =
            theme.textTheme.bodySmall?.copyWith(color: semantic.textSecondary);

        Widget cell(String text, {bool head = false, bool number = false}) =>
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
              child: Text(
                text,
                textAlign: number ? TextAlign.center : TextAlign.start,
                textDirection: number ? TextDirection.ltr : null,
                style: head
                    ? theme.textTheme.bodySmall
                        ?.copyWith(fontWeight: FontWeight.w700)
                    : theme.textTheme.bodyMedium,
              ),
            );
        String amount(double n) => n == 0 ? '—' : Formatters.number(n);

        return AlertDialog(
          title: Text(v.description.isEmpty ? 'سند' : v.description),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${AppDate.ymd(v.date.toLocal())}  ${AppDate.hm(v.date.toLocal())}'
                    '${v.hasOrigin ? '  ·  ${v.originLabel}' : '  ·  سند يدوي'}',
                    style: muted,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Table(
                    border: TableBorder.all(color: semantic.border),
                    columnWidths: const {
                      0: FlexColumnWidth(2),
                      1: FlexColumnWidth(),
                      2: FlexColumnWidth(),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    children: [
                      TableRow(
                        decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest),
                        children: [
                          cell('الحساب', head: true),
                          cell('مدين', head: true, number: true),
                          cell('دائن', head: true, number: true),
                        ],
                      ),
                      for (final l in v.lines)
                        TableRow(children: [
                          cell(l.accountName),
                          cell(amount(l.debit), number: true),
                          cell(amount(l.credit), number: true),
                        ]),
                      TableRow(children: [
                        cell('المجموع', head: true),
                        cell(Formatters.money(v.totalDebit, baseSymbol),
                            head: true, number: true),
                        cell(Formatters.money(v.totalCredit, baseSymbol),
                            head: true, number: true),
                      ]),
                    ],
                  ),
                  if (v.hasOrigin) ...[
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.lock_outline,
                            size: 16, color: semantic.textSecondary),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: Text(v.lockedReason, style: muted)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            if (v.canOpenOrigin && onOpenOrigin != null)
              TextButton.icon(
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('فتح المصدر'),
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  onOpenOrigin();
                },
              ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(AppStrings.close),
            ),
          ],
        );
      },
    );
