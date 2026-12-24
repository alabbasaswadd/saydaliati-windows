/// عنصر من كتالوج الصلاحيات الثابت على مستوى النظام (`GET /Permissions`).
class PermissionItem {
  const PermissionItem({
    required this.id,
    required this.code,
    required this.module,
    required this.descriptionAr,
    this.moduleAr = '',
  });

  final String id;
  final String code;

  /// مفتاح التجميع الثابت («Sales») — لا يُعرض.
  final String module;

  /// عنوان المجموعة المعروض («المبيعات») — يرسله الخادم، وخادمٌ أقدم
  /// بلا الحقل يسقط إلى [kModuleArFallback] فلا يظهر الإنجليزي.
  final String moduleAr;

  final String descriptionAr;

  /// العنوان الذي تعرضه الواجهة: العربيُّ من الخادم، ثم خريطةُ الاحتياط،
  /// ثم المفتاحُ الخام آخرَ الملاذ (صلاحية جديدة لم تُعرَّب بعد).
  String get displayModule => moduleAr.isNotEmpty
      ? moduleAr
      : (kModuleArFallback[module] ?? module);
}

/// احتياطُ تعريبِ المجموعات ريثما يصل `moduleAr` من خادمٍ منشورٍ حديثاً —
/// نفسُ قيم `PermissionCatalogSeeder` في الباكند حرفياً.
const Map<String, String> kModuleArFallback = {
  'Medicines': 'الأدوية',
  'Inventory': 'المخزون',
  'Pos': 'نقطة البيع',
  'Sales': 'المبيعات',
  'Purchases': 'المشتريات',
  'Parties': 'العملاء والموردون',
  'Accounting': 'المحاسبة',
  'Reports': 'التقارير',
  'Settings': 'الإعدادات',
  'Users': 'المستخدمون',
  'Roles': 'الأدوار',
};
