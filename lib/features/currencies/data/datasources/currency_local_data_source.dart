import 'package:saydaliati/core/offline/cache/entity_cache.dart';
import 'package:saydaliati/core/offline/cache/json_entity_cache.dart';
import 'package:saydaliati/core/offline/db/app_database.dart';

/// On-device cache of currencies (raw wire maps), so the POS can price offline.
class CurrencyLocalDataSource {
  CurrencyLocalDataSource({required AppDatabase db, required String tenantId})
      : _cache = jsonEntityCache(
          db: db,
          tenantId: tenantId,
          entityType: 'currencies',
          nameOf: (m) => m['name'] as String?,
          codeOf: (m) => m['code'] as String?,
        );

  final EntityCache<Map<String, dynamic>> _cache;

  /// الكاش نفسه، لتكتب فيه المزامنة التفاضلية.
  ///
  /// تمرّ من هنا لا ببناء [EntityCache] جديد بالاسم نفسه: أعمدةُ البحث
  /// (`name`/`code`/`parentId`) تُملأ من دوالٍ معرَّفة في هذا الصفّ وحده،
  /// ونسخةٌ ثانية منها تنحرف عنها بصمت فيكتب الفرقُ صفوفاً لا يجدها البحث.
  EntityCache<Map<String, dynamic>> get cache => _cache;

  Future<List<Map<String, dynamic>>> getAll() => _cache.getAll();

  Future<void> replaceAll(List<Map<String, dynamic>> items) =>
      _cache.replaceAll(items);
}
