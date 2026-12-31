import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/features/sales/presentation/utils/invoice_pdf.dart';

/// طباعةُ فاتورة المبيعات — مزوّدٌ كي تُستبدَل الطابعةُ في الاختبار.
final saleInvoicePrinterProvider =
    Provider<Future<void> Function(SaleInvoiceDoc, {required String pharmacyName})>(
  (ref) => printSaleInvoiceDoc,
);
