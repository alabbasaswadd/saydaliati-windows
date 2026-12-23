import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:saydaliati/core/providers/core_providers.dart';
import 'package:saydaliati/features/reports/data/datasources/report_remote_data_source.dart';
import 'package:saydaliati/features/reports/data/repositories/report_repository_impl.dart';
import 'package:saydaliati/features/reports/domain/entities/expiry_report.dart';
import 'package:saydaliati/features/reports/domain/entities/inventory_report.dart';
import 'package:saydaliati/features/reports/domain/entities/medicine_report.dart';
import 'package:saydaliati/features/reports/domain/entities/profit_report.dart';
import 'package:saydaliati/features/reports/domain/entities/purchases_grid.dart';
import 'package:saydaliati/features/reports/domain/entities/purchases_summary.dart';
import 'package:saydaliati/features/reports/domain/entities/sales_grid.dart';
import 'package:saydaliati/features/reports/domain/entities/sales_summary.dart';
import 'package:saydaliati/features/reports/domain/entities/stocktake.dart';
import 'package:saydaliati/features/reports/domain/repositories/report_repository.dart';

part 'report_providers.g.dart';

/// يُبقي نتيجةَ تقريرٍ حيّةً بعد مغادرة شاشته — فالعودةُ إليها، أو التنقّلُ
/// بين الفترات ثمّ الرجوع، يُقرأ من الذاكرة لا من الشبكة.
///
/// **ومدّةٌ محدودة لا أبدية.** تقريرُ فترةٍ ماضية لا يتغيّر، لكنّ «اليوم»
/// يتغيّر مع كلّ فاتورة؛ فالإبقاءُ بلا مهلة يجعل الصيدليّ يرى أرقاماً قديمة
/// وهو لا يدري. دقيقتان تكفيان للتنقّل بين الشاشات، ولا تُعمّر خطأً.
///
/// وزرُّ التحديث يتجاوز هذا كلَّه (`ref.refresh`) فالعودةُ إلى الخادم تبقى
/// بيد المستخدم متى شاء.
void _cacheBriefly(Ref ref) {
  final link = ref.keepAlive();
  final timer = Timer(const Duration(minutes: 2), link.close);
  ref.onDispose(timer.cancel);
}

@riverpod
ReportRemoteDataSource reportRemoteDataSource(Ref ref) =>
    ReportRemoteDataSource(ref.watch(apiClientProvider));

@riverpod
ReportRepository reportRepository(Ref ref) =>
    ReportRepositoryImpl(ref.watch(reportRemoteDataSourceProvider));

/// The report for one medicine (keyed by id). Online.
@riverpod
Future<MedicineReport> medicineReport(Ref ref, String medicineId) async {
  final result =
      await ref.watch(reportRepositoryProvider).getMedicineReport(medicineId);
  return result.fold((report) => report, (failure) => throw failure);
}

/// Sales summary for a period (keyed by UTC ISO start/end). Online.
@riverpod
Future<SalesSummary> salesSummary(Ref ref, String startIso, String endIso) async {
  final result = await ref
      .watch(reportRepositoryProvider)
      .getSalesSummary(startIso, endIso);
  return result.fold((summary) => summary, (failure) => throw failure);
}

/// Sales tree-grid for a period (keyed by UTC ISO start/end). Online.
@riverpod
Future<List<SalesGridInvoice>> salesGrid(
    Ref ref, String startIso, String endIso) async {
  _cacheBriefly(ref);
  final result =
      await ref.watch(reportRepositoryProvider).getSalesGrid(startIso, endIso);
  return result.fold((rows) => rows, (failure) => throw failure);
}

/// Purchases tree-grid for a period (keyed by UTC ISO start/end). Online.
@riverpod
Future<List<PurchasesGridInvoice>> purchasesGrid(
    Ref ref, String startIso, String endIso) async {
  _cacheBriefly(ref);
  final result = await ref
      .watch(reportRepositoryProvider)
      .getPurchasesGrid(startIso, endIso);
  return result.fold((rows) => rows, (failure) => throw failure);
}

/// Profit report for a period + optional currency (keyed). Online.
@riverpod
Future<ProfitReport> profitReport(
    Ref ref, String startIso, String endIso, String? currencyId) async {
  _cacheBriefly(ref);
  final result = await ref
      .watch(reportRepositoryProvider)
      .getProfitReport(startIso, endIso, currencyId);
  return result.fold((report) => report, (failure) => throw failure);
}

/// Batch-level expiry report for a warning window (days). Online.
@riverpod
Future<ExpiryReport> expiryReport(Ref ref, int daysWindow) async {
  _cacheBriefly(ref);
  final result =
      await ref.watch(reportRepositoryProvider).getExpiryReport(daysWindow);
  return result.fold((report) => report, (failure) => throw failure);
}

/// Purchases summary for a period (keyed by UTC ISO start/end). Online.
@riverpod
Future<PurchasesSummary> purchasesSummary(
    Ref ref, String startIso, String endIso) async {
  final result = await ref
      .watch(reportRepositoryProvider)
      .getPurchasesSummary(startIso, endIso);
  return result.fold((summary) => summary, (failure) => throw failure);
}

/// Inventory report (stock value, quantities, low-stock). Online.
@riverpod
Future<InventoryReport> inventoryReport(Ref ref) async {
  _cacheBriefly(ref);
  final result = await ref.watch(reportRepositoryProvider).getInventoryReport();
  return result.fold((report) => report, (failure) => throw failure);
}

/// Stocktake: all medicines with per-unit cost/sale prices. Online.
@riverpod
Future<Stocktake> stocktake(Ref ref) async {
  _cacheBriefly(ref);
  final result = await ref.watch(reportRepositoryProvider).getStocktake();
  return result.fold((report) => report, (failure) => throw failure);
}
