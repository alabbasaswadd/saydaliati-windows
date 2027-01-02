import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/catalog/data/catalog_item_dto.dart';
import 'package:saydaliati/features/catalog/data/catalog_price_change_dto.dart';
import 'package:saydaliati/features/catalog/domain/catalog_item.dart';
import 'package:saydaliati/features/catalog/domain/catalog_price_change.dart';
import 'package:saydaliati/shared/models/paged_result.dart';

/// Top-level (isolate-safe) parser for the bulk catalog response. Runs inside
/// `compute`, so decoding the ~22.5k-item JSON happens OFF the UI isolate.
/// Accepts either the raw `ApiResult` envelope or a bare list.
List<Map<String, dynamic>> parseCatalogList(String body) {
  if (body.isEmpty) return const [];
  final decoded = jsonDecode(body);
  final data = decoded is Map<String, dynamic> ? decoded['data'] : decoded;
  final list = (data as List?) ?? const [];
  return list.whereType<Map<String, dynamic>>().toList();
}

/// Reads the global medicine catalog from the backend (`/pharmacy-api/MedicineCatalog`).
/// Read-only: search, group-by-company, lookup-by-barcode, detail, alternatives.
DateTime? _parseDate(Object? v) =>
    v == null ? null : DateTime.parse(v as String).toLocal();

/// حكمُ الخادم على `/MedicineCatalog/check-update`: هل تلزم المرآةَ المحلية
/// سحبة؟ بضعةُ بايتاتٍ تُغني عن سحب ٢٢٫٥ ألف صنف.
class CatalogUpdateCheck {
  const CatalogUpdateCheck({
    required this.needsUpdate,
    required this.count,
    required this.lastUpdatedOn,
  });

  final bool needsUpdate;
  final int count;
  final DateTime? lastUpdatedOn;
}

/// صفحةٌ من `/MedicineCatalog/sync`: ما تغيّر بعد (since, sinceId) حتى `take`
/// صنفاً. يُعاد الطلب بالمؤشّر الجديد حتى `hasMore == false`.
class CatalogSyncPage {
  const CatalogSyncPage({
    required this.items,
    required this.cursor,
    required this.cursorId,
    required this.hasMore,
  });

  final List<Map<String, dynamic>> items;
  final DateTime? cursor;
  final String? cursorId;
  final bool hasMore;
}

class CatalogRemoteDataSource {
  const CatalogRemoteDataSource(this._api);

  final ApiClient _api;

  Future<List<CatalogItem>> search({
    String? name,
    String? manufacturer,
    int limit = 50,
    int offset = 0,
  }) async {
    final data = await _api.get(ApiEndpoints.catalog, queryParameters: {
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (manufacturer != null && manufacturer.isNotEmpty) 'manufacturer': manufacturer,
      'limit': limit,
      'offset': offset,
    });
    return _list(data);
  }


  /// يسأل الخادمَ: هل تلزم المرآةَ سحبة؟ هو من يقرّر — يقارن [since] بآخر
  /// تغيّرٍ عنده، و[count] شبكةُ أمانٍ إضافية. وهذا ما حلّ محلّ مهلةِ الستّ
  /// ساعات على العميل: مهلةٌ ثابتة تُؤخّر تحديثاً وقع، وتسحب كلَّ شيءٍ حين
  /// تنقضي ولو لم يتغيّر حرف.
  Future<CatalogUpdateCheck> checkUpdate({DateTime? since, int? count}) async {
    final data = await _api.get(
      ApiEndpoints.catalogCheckUpdate,
      queryParameters: <String, dynamic>{
        'since': ?since?.toUtc().toIso8601String(),
        'count': ?count,
      },
    );
    final map = (data as Map).cast<String, dynamic>();
    return CatalogUpdateCheck(
      needsUpdate: map['needsUpdate'] as bool? ?? true,
      count: map['count'] as int? ?? 0,
      lastUpdatedOn: _parseDate(map['lastUpdatedOn']),
    );
  }

  /// صفحةٌ تفاضلية واحدة: ما تغيّر بعد ([since], [sinceId])، خاماً كما وصل.
  Future<CatalogSyncPage> syncPage({
    DateTime? since,
    String? sinceId,
    int take = 1000,
  }) async {
    final data = await _api.get(
      ApiEndpoints.catalogSync,
      queryParameters: <String, dynamic>{
        'since': ?since?.toUtc().toIso8601String(),
        'sinceId': ?sinceId,
        'take': take,
      },
    );
    final map = (data as Map).cast<String, dynamic>();
    return CatalogSyncPage(
      items: ((map['items'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList(),
      cursor: _parseDate(map['cursor']),
      cursorId: map['cursorId'] as String?,
      hasMore: map['hasMore'] as bool? ?? false,
    );
  }

  /// The WHOLE catalog in one request (for the offline mirror), decoded OFF the
  /// UI isolate via `compute`. Replaces the old 20+ sequential offset pages and
  /// the server-side OFFSET slowdown — one query, one parse on a background
  /// isolate.
  Future<List<Map<String, dynamic>>> fetchAllRaw() async {
    final body = await _api.getRaw(ApiEndpoints.catalogAll);
    if (body.isEmpty) return const [];
    return compute(parseCatalogList, body);
  }

  /// A raw page of catalog items (undecoded maps) for the offline mirror. Pages
  /// by offset (stable order) so a full pull can't stall on equal timestamps.
  Future<List<Map<String, dynamic>>> pageRaw({required int limit, required int offset}) async {
    final data = await _api.get(ApiEndpoints.catalog,
        queryParameters: {'limit': limit, 'offset': offset});
    final list = (data as List?) ?? const [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  Future<CatalogItem?> byId(String id) async {
    final data = await _api.get(ApiEndpoints.catalogById(id));
    return data is Map<String, dynamic> ? CatalogItemDto.fromJson(data) : null;
  }

  Future<CatalogItem?> byBarcode(String barcode) async {
    final data = await _api.get(ApiEndpoints.catalogByBarcode(barcode));
    return data is Map<String, dynamic> ? CatalogItemDto.fromJson(data) : null;
  }

  /// بلاغٌ يصل فريقَ التطبيق عن دواءٍ ناقص من الكاتلوغ — كما في تطبيق الهاتف.
  /// `missing` رمزُ الخادم لـ«غير موجود أصلاً».
  Future<void> reportMissing({
    required String medicineName,
    required String barcode,
    required String note,
    required String source,
  }) =>
      _api.post(ApiEndpoints.catalogReportIssue, data: {
        'issues': const ['missing'],
        'catalogItemId': null,
        'medicineName': medicineName.trim(),
        'barcode': barcode.trim(),
        'correctValue': '',
        'note': note.trim(),
        'source': source,
      });

  Future<List<CatalogItem>> alternatives(String id) async {
    final data = await _api.get(ApiEndpoints.catalogAlternatives(id));
    return _list(data);
  }

  /// سجلّ تغيّرات أسعار الكاتلوغ — صفحةً صفحة، الأحدث أولاً.
  ///
  /// على الخادم وحده عمداً: السجلّ نافذةٌ متدحرجة يقصّها الخادم يومياً،
  /// فنسخةٌ محلية تبقى تعرض ما حُذف. [changeType]: 1 = صنف جديد، 2 = تغيّر
  /// سعر، `null` = الاثنان. [fromUtcIso] شاملة و[toUtcIso] غير شاملة.
  Future<PagedResult<CatalogPriceChange>> priceChanges({
    int? changeType,
    String? search,
    String? fromUtcIso,
    String? toUtcIso,
    int limit = 100,
    int offset = 0,
  }) async {
    final data =
        await _api.get(ApiEndpoints.catalogPriceChanges, queryParameters: {
      'changeType': ?changeType,
      'from': ?fromUtcIso,
      'to': ?toUtcIso,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      'limit': limit,
      'offset': offset,
    });
    final map = (data as Map?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    return PagedResult.fromJson(map, CatalogPriceChangeDto.fromJson);
  }

  Future<List<CatalogManufacturer>> manufacturers() async {
    final data = await _api.get(ApiEndpoints.catalogManufacturers);
    final list = (data as List?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(CatalogItemDto.manufacturerFromJson)
        .toList();
  }

  /// Copies a catalog item into the pharmacy's own stock: creates (or reuses,
  /// no duplication) a pharmacy medicine from the catalog fields + an initial
  /// stock batch. Returns the created/updated medicine id.
  Future<String> addToStock({
    required String catalogId,
    required double quantity,
    required double purchasePrice,
    required double salePrice,
    DateTime? expiryDate,
    String? barcode,
    String? supplierId,
    double bonusQuantity = 0,
  }) async {
    final data = await _api.post(ApiEndpoints.medicineFromCatalog, data: {
      'catalogId': catalogId,
      'quantity': quantity,
      'purchasePrice': purchasePrice,
      'salePrice': salePrice,
      // يُحذَف الحقل لا يُرسَل فارغاً بتاريخٍ مخترَع: الخادم لا يشترط
      // تاريخاً لتسجيلٍ بكمية صفر (`createsBatch` في AddCatalogToStockHandler)،
      // وتاريخٌ بعيدٌ مُفتعَل كان يُنشئ دفعةً لا يُفرَّق تاريخها عن حقيقي.
      if (expiryDate != null)
        'expiryDate': AppDate.expiryToApi(expiryDate),
      if (barcode != null && barcode.trim().isNotEmpty) 'barcode': barcode.trim(),
      if (supplierId != null && supplierId.isNotEmpty) 'supplierId': supplierId,
      'bonusQuantity': bonusQuantity,
    });
    final map = (data as Map?)?.cast<String, dynamic>() ?? const {};
    return (map['medicineId'] ?? '').toString();
  }

  List<CatalogItem> _list(Object? data) {
    final list = (data as List?) ?? const [];
    return list.whereType<Map<String, dynamic>>().map(CatalogItemDto.fromJson).toList();
  }
}
