/// رموز الصلاحيات التي تتحقّق منها الواجهة — مرآة لكتالوج الخادم
/// (`PermissionCatalogSeeder.cs`). كانت مرآةً جزئية (5 رموز من 32) فبقي
/// إسنادُ `sales.delete` وأمثالِه بلا أي أثرٍ مرئي — وهذا نصُّ شكوى
/// «التعديلات لا تظهر». الآن كلُّ بوّابات التنقّل مربوطة؛ ورموزُ الأفعال
/// الدقيقة (تعديل/حذف داخل الشاشات) تُربَط تدريجياً والخادمُ يفرضها كلَّها.
abstract final class PermissionCodes {
  const PermissionCodes._();

  static const String medicinesView = 'medicines.view';
  static const String medicinesCreate = 'medicines.create';
  static const String medicinesUpdate = 'medicines.update';
  static const String medicinesDelete = 'medicines.delete';

  static const String inventoryView = 'inventory.view';
  static const String inventoryAdjust = 'inventory.adjust';
  static const String inventoryManageWarehouses = 'inventory.manage_warehouses';

  static const String posUse = 'pos.use';

  static const String salesView = 'sales.view';
  static const String salesCreate = 'sales.create';
  static const String salesUpdate = 'sales.update';
  static const String salesDelete = 'sales.delete';
  static const String salesReturn = 'sales.return';

  static const String purchasesView = 'purchases.view';
  static const String purchasesCreate = 'purchases.create';
  static const String purchasesUpdate = 'purchases.update';
  static const String purchasesDelete = 'purchases.delete';
  static const String purchasesReturn = 'purchases.return';

  static const String partiesView = 'parties.view';
  static const String partiesManage = 'parties.manage';

  static const String accountingView = 'accounting.view';
  static const String accountingManage = 'accounting.manage';
  static const String expensesView = 'expenses.view';
  static const String expensesManage = 'expenses.manage';

  static const String reportsView = 'reports.view';

  static const String settingsManage = 'settings.manage';

  static const String usersView = 'users.view';
  static const String usersCreate = 'users.create';
  static const String usersUpdate = 'users.update';
  static const String usersDeactivate = 'users.deactivate';

  static const String rolesView = 'roles.view';
  static const String rolesManage = 'roles.manage';
}
