import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/network/api_client.dart';
import 'package:saydaliati/core/network/api_endpoints.dart';
import 'package:saydaliati/core/providers/core_providers.dart';

/// نقصٌ مدوَّن — سطرٌ في دفتر «ما يلزم طلبُه».
class Shortage {
  const Shortage({
    required this.id,
    required this.medicineName,
    required this.quantity,
    required this.note,
    required this.createdOn,
    required this.createdBy,
    this.medicineId,
  });

  final String id;
  final String? medicineId;
  final String medicineName;
  final double quantity;
  final String note;
  final DateTime createdOn;
  final String createdBy;

  factory Shortage.fromJson(Map<String, dynamic> j) => Shortage(
    id: (j['id'] ?? '').toString(),
    medicineId: j['medicineId']?.toString(),
    medicineName: (j['medicineName'] ?? '').toString(),
    quantity: ((j['quantity'] ?? 0) as num).toDouble(),
    note: (j['note'] ?? '').toString(),
    createdOn: DateTime.tryParse('${j['createdOn']}') ?? DateTime(1970),
    createdBy: (j['createdBy'] ?? '').toString(),
  );
}

/// CRUD فوق `pharmacy-api/Shortage` — دفترُ النواقص على الخادم فتتشاركه
/// أجهزةُ الصيدلية كلُّها (مَن دوّنه على الصندوق يطبعه صاحبُ الطلبية).
class ShortageRemoteDataSource {
  const ShortageRemoteDataSource(this._api);

  final ApiClient _api;

  Future<List<Shortage>> list() async {
    final data = await _api.get(ApiEndpoints.shortages);
    final rows = (data as List?) ?? const [];
    return rows
        .whereType<Map<String, dynamic>>()
        .map(Shortage.fromJson)
        .toList();
  }

  Future<void> create({
    String? medicineId,
    required String medicineName,
    required double quantity,
    String note = '',
  }) => _api.post(
    ApiEndpoints.shortages,
    data: {
      'medicineId': medicineId,
      'medicineName': medicineName,
      'quantity': quantity,
      'note': note,
    },
  );

  Future<void> update(
    String id, {
    required double quantity,
    String note = '',
  }) => _api.put(
    ApiEndpoints.shortageById(id),
    data: {'quantity': quantity, 'note': note},
  );

  Future<void> delete(String id) => _api.delete(ApiEndpoints.shortageById(id));
}

final shortageRemoteDataSourceProvider = Provider<ShortageRemoteDataSource>(
  (ref) => ShortageRemoteDataSource(ref.watch(apiClientProvider)),
);

/// قائمة النواقص — الأحدثُ أولاً كما يعيدها الخادم.
final shortagesProvider = FutureProvider<List<Shortage>>(
  (ref) => ref.watch(shortageRemoteDataSourceProvider).list(),
);

/// وضعُ «طلب نواقص» في نقطة البيع: حين يعمل، نقرُ الكروت يحدّد الأصنافَ
/// (أكثر من مادة) بدل إضافتها للفاتورة — ثم تُحدَّد الكمياتُ دفعةً واحدة
/// في نافذةٍ منبثقة وتُحفظ في الدفتر.
class PosShortageMode extends Notifier<bool> {
  @override
  bool build() => false;

  void start() {
    ref.read(posShortageSelectionProvider.notifier).clear();
    state = true;
  }

  void stop() {
    ref.read(posShortageSelectionProvider.notifier).clear();
    state = false;
  }
}

final posShortageModeProvider = NotifierProvider<PosShortageMode, bool>(
  PosShortageMode.new,
);

/// معرّفاتُ الأدوية المحدَّدة في وضع النواقص.
class PosShortageSelection extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void toggle(String medicineId) {
    final next = {...state};
    if (!next.add(medicineId)) next.remove(medicineId);
    state = next;
  }

  void clear() => state = const {};
}

final posShortageSelectionProvider =
    NotifierProvider<PosShortageSelection, Set<String>>(
      PosShortageSelection.new,
    );
