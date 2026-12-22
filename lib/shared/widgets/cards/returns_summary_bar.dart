import 'package:flutter/material.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/cards/stat_chips_bar.dart';

/// ملخّص سجلّ المرتجعات فوق جدوله — كما في سجلّ مرتجعات الموبايل: كم
/// مستنداً وبكم، وما يخصّ الشهر الجاري منها.
///
/// يعمل لمرتجع البيع والشراء معاً: يكفيه تاريخ كل مستند وقيمته.
class ReturnsSummaryBar extends StatelessWidget {
  const ReturnsSummaryBar({required this.rows, super.key});

  /// (تاريخ الإرجاع، القيمة) لكل مستند.
  final List<({DateTime date, double amount})> rows;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final month = rows
        .where((r) => r.date.year == now.year && r.date.month == now.month)
        .toList();
    double sum(Iterable<({DateTime date, double amount})> xs) =>
        xs.fold(0, (s, r) => s + r.amount);
    return StatChipsBar(
      chips: [
        StatChip(
          label: 'عدد المستندات',
          value: Formatters.integer(rows.length),
          icon: Icons.assignment_return_outlined,
        ),
        StatChip(
          label: 'إجمالي المرتجع',
          value: Formatters.money(sum(rows)),
          icon: Icons.payments_outlined,
          color: Colors.red.shade700,
        ),
        StatChip(
          label: 'هذا الشهر',
          value:
              '${Formatters.integer(month.length)} · '
              '${Formatters.money(sum(month))}',
          icon: Icons.calendar_month_outlined,
        ),
      ],
    );
  }
}
