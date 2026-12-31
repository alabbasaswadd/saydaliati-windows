/// شاشةُ «باقتي» كما يرسلها الخادم. الأسماءُ والقيمُ نصوصٌ جاهزة منه، فباقةٌ أو
/// ميزةٌ تُضاف من لوحة الإدارة تظهر هنا بلا تحديثٍ للتطبيق.
class MySubscription {
  const MySubscription({
    required this.current,
    required this.usage,
    required this.plans,
  });

  factory MySubscription.fromJson(Map<String, dynamic> json) => MySubscription(
        current: CurrentPlan.fromJson(_map(json['current'])),
        usage: _list(json['usage'], PlanUsage.fromJson),
        plans: _list(json['plans'], Plan.fromJson),
      );

  final CurrentPlan current;
  final List<PlanUsage> usage;
  final List<Plan> plans;

  int get currentIndex => plans.indexWhere((p) => p.isCurrent);

  /// أعلى من باقة الصيدلية — وحدَها تُعرض معها دعوةُ الترقية.
  bool isUpgrade(Plan plan) => plans.indexOf(plan) > currentIndex;
}

enum PlanStatus { trialing, active, pastDue, expired, other }

class CurrentPlan {
  const CurrentPlan({
    required this.code,
    required this.name,
    required this.status,
    this.tagline = '',
    this.endsOn,
    this.graceEndsOn,
    this.isGift = false,
    this.expiredPlanName,
    this.welcomeId,
    this.features = const [],
  });

  factory CurrentPlan.fromJson(Map<String, dynamic> json) => CurrentPlan(
        code: _text(json['code']),
        name: _text(json['nameAr']),
        tagline: _text(json['taglineAr']),
        status: switch (json['status']) {
          'trialing' => PlanStatus.trialing,
          'active' => PlanStatus.active,
          'past_due' => PlanStatus.pastDue,
          'expired' => PlanStatus.expired,
          _ => PlanStatus.other,
        },
        endsOn: _date(json['endsOn']),
        graceEndsOn: _date(json['graceEndsOn']),
        isGift: json['isGift'] == true,
        expiredPlanName: json['expiredPlanNameAr'] as String?,
        welcomeId: json['welcomeId'] as String?,
        features: _list(json['features'], PlanFeature.fromJson),
      );

  final String code;
  final String name;
  final String tagline;
  final PlanStatus status;

  /// `null` = بلا نهاية.
  final DateTime? endsOn;
  final DateTime? graceEndsOn;
  final bool isGift;
  final String? expiredPlanName;

  /// تفعيلٌ حديث يُشرح معه ما في الباقة مرّةً واحدة؛ `null` = لا شيء يُعرض.
  final String? welcomeId;

  /// ما تملكه الصيدليةُ فعلاً، باستثناءاتها.
  final List<PlanFeature> features;

  /// الأيامُ حتى النهاية بتقويم الجهاز: ما ينتهي الليلةَ باقٍ له صفر.
  int? daysLeft(DateTime now) {
    final ends = endsOn;
    if (ends == null) return null;
    return DateTime.utc(ends.year, ends.month, ends.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
  }

  /// المدّةُ جارية: لم تنتهِ ولم تدخل مهلةَ السماح.
  bool get isRunning =>
      status == PlanStatus.active || status == PlanStatus.trialing;

  /// حان وقتُ التجديد: انتهت المدّة، أو بقي منها أسبوعان فأقلّ.
  bool needsRenewal(DateTime now) =>
      status == PlanStatus.pastDue ||
      status == PlanStatus.expired ||
      (daysLeft(now) ?? 1000) <= 14;
}

class Plan {
  const Plan({
    required this.code,
    required this.name,
    required this.priceMonthly,
    required this.priceYearly,
    required this.currency,
    required this.isCurrent,
    required this.features,
    this.tagline = '',
  });

  factory Plan.fromJson(Map<String, dynamic> json) => Plan(
        code: _text(json['code']),
        name: _text(json['nameAr']),
        tagline: _text(json['taglineAr']),
        priceMonthly: (json['priceMonthly'] as num?) ?? 0,
        priceYearly: (json['priceYearly'] as num?) ?? 0,
        currency: _text(json['currency']),
        isCurrent: json['isCurrent'] == true,
        features: _list(json['features'], PlanFeature.fromJson),
      );

  final String code;
  final String name;
  final String tagline;
  final num priceMonthly;
  final num priceYearly;
  final String currency;
  final bool isCurrent;
  final List<PlanFeature> features;

  bool get isFree => priceMonthly <= 0 && priceYearly <= 0;

  String get currencyLabel => currency == 'SYP' ? 'ل.س' : currency;

  /// كم شهراً يوفّر الدفعُ السنوي.
  int get monthsSaved => priceMonthly <= 0 || priceYearly <= 0
      ? 0
      : ((priceMonthly * 12 - priceYearly) / priceMonthly).floor();

  PlanFeature? feature(String key) {
    for (final f in features) {
      if (f.key == key) return f;
    }
    return null;
  }

  /// هل تشمل كلَّ ما في [other]؟ شرطُ أن يُقال «كل ما في كذا، وأيضاً».
  bool includesAllOf(Plan other) => other.features
      .where((f) => f.included)
      .every((f) => feature(f.key)?.included ?? false);

  /// ما تزيده على [base]: ميزةٌ جديدة أو قيمةٌ مختلفة.
  List<PlanFeature> addedOver(Plan base) => [
        for (final f in features)
          if (f.included)
            if (base.feature(f.key) case final b
                when b == null || !b.included || b.valueText != f.valueText)
              f,
      ];
}

class PlanFeature {
  const PlanFeature({
    required this.key,
    required this.name,
    required this.included,
    this.group = '',
    this.description = '',
    this.valueText = '',
    this.comingSoon = false,
  });

  factory PlanFeature.fromJson(Map<String, dynamic> json) => PlanFeature(
        key: _text(json['key']),
        name: _text(json['nameAr']),
        group: _text(json['groupAr']),
        description: _text(json['descriptionAr']),
        included: json['included'] == true,
        valueText: _text(json['valueText']),
        comingSoon: json['comingSoon'] == true,
      );

  final String key;
  final String name;
  final String group;

  /// ماذا تفعل، بجملةٍ يفهمها الصيدلي.
  final String description;
  final bool included;

  /// «3 حسابات» · «بلا حد»؛ فارغٌ للميزة الثنائية.
  final String valueText;
  final bool comingSoon;
}

class PlanUsage {
  const PlanUsage({
    required this.key,
    required this.name,
    required this.used,
    this.limit,
    this.resetsOn,
  });

  factory PlanUsage.fromJson(Map<String, dynamic> json) => PlanUsage(
        key: _text(json['key']),
        name: _text(json['nameAr']),
        used: (json['used'] as num?)?.toInt() ?? 0,
        limit: (json['limit'] as num?)?.toInt(),
        resetsOn: _date(json['resetsOn']),
      );

  final String key;
  final String name;
  final int used;

  /// `null` = بلا حد.
  final int? limit;
  final DateTime? resetsOn;

  double get ratio =>
      limit == null || limit == 0 ? 0 : (used / limit!).clamp(0, 1).toDouble();

  bool get isFull => limit != null && used >= limit!;
}

Map<String, dynamic> _map(Object? v) =>
    v is Map ? v.cast<String, dynamic>() : const {};

List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) read) =>
    v is List ? [for (final e in v) read(_map(e))] : <T>[];

String _text(Object? v) => v?.toString() ?? '';

DateTime? _date(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;
