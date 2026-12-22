import 'package:pdf/widgets.dart' as pw;

/// `pw.Table` draws its columns left to right whatever the page's text
/// direction says — `textDirection: rtl` only flips the text *inside* a cell.
/// So an Arabic table written in reading order comes out mirrored: the first
/// thing in the row (a name, a label) lands in the far-LEFT column.
///
/// These two reverse the columns at the last moment, so every PDF table in
/// the app can still be written the way it reads. Shared across every feature
/// that builds an Arabic `pw.Table`/`TableHelper` (catalog cards, price-change
/// reports, …) rather than copied per file.
List<T> rtlRow<T>(List<T> cells) => cells.reversed.toList();

Map<int, pw.TableColumnWidth> rtlWidths(Map<int, pw.TableColumnWidth> widths) {
  final last = widths.length - 1;
  return {for (final e in widths.entries) last - e.key: e.value};
}
