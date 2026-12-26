import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/app/sync/data_sync_controller.dart';
import 'package:saydaliati/core/config/app_version.dart';
import 'package:saydaliati/core/constants/app_constants.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/offline/connectivity/work_mode.dart';
import 'package:saydaliati/core/offline/sync/sync_service.dart';
import 'package:saydaliati/core/sync/restore_controller.dart';
import 'package:saydaliati/core/theme/app_breakpoints.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/update/app_update.dart';
import 'package:saydaliati/core/update/update_dialog.dart';
import 'package:saydaliati/features/auth/presentation/pages/account_page.dart';
import 'package:saydaliati/features/settings/presentation/providers/appearance_provider.dart';
import 'package:saydaliati/features/settings/presentation/widgets/restore_data_dialog.dart';
import 'package:saydaliati/features/settings/sale_stock_settings.dart';
import 'package:saydaliati/features/settings/settings_providers.dart';
import 'package:saydaliati/features/shortcuts/presentation/pages/shortcuts_page.dart';
import 'package:saydaliati/features/tutorials/presentation/tutorial_help.dart';
import 'package:saydaliati/shared/utils/whatsapp.dart';
import 'package:saydaliati/shared/widgets/buttons/app_segmented_pill.dart';
import 'package:saydaliati/shared/widgets/dialogs/entity_form_dialog.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/settings/settings_widgets.dart';

/// شاشة الإعدادات — **عمودان على سطح المكتب، لا طومارٌ واحد**.
///
/// كانت ثماني مجموعاتٍ مرصوفةً فوق بعضها، أربعٌ منها بصفٍّ واحدٍ يتيم، في
/// `ListView` يمتدّ على عرض النافذة كلّه. فكان الشائعُ منها (المظهر، التحديث)
/// تحت الطيّ، وكان كلُّ صفٍّ خطّاً طويلاً بين اسمٍ في اليمين ومفتاحٍ في
/// اليسار. والنافذةُ هنا عريضةٌ قصيرة (1280×720 حدّاً أدنى): العرضُ فائضٌ
/// والارتفاعُ شحيح.
///
/// فصارت ستَّ مجموعاتٍ في عمودين، وقسمتُهما معنىً لا حشواً:
///  * **اليمين — عملُ الصيدلية**: مَن أنت، وبمَ تبيع، وكيف تصل بياناتُك.
///  * **اليسار  — التطبيق وأنت**: شكلُه، وحسابُك، ونسختُه ومَن تسأل.
///
/// **تسجيل الخروج ليس هنا**: مكانه الملف الشخصي وحده. كان في الشاشتين، وفعلٌ
/// لا رجعة فيه يجب أن يكون مكانه واحداً متوقَّعاً، لا مُجاوراً لمفاتيح
/// التفضيلات التي تُجرَّب بالنقر.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.settings),
        actions: const [TutorialHelpButton(TutorialTopic.settings)],
      ),
      body: ConstrainedContent(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: const [_SettingsColumns()],
        ),
      ),
    );
  }
}

/// العمودان — ويلتئمان عموداً واحداً إن ضاقت النافذة عن [AppBreakpoints.medium]
/// (لوحةٌ منقسمة، أو نافذةٌ صغّرها المستخدم): عمودان بعرض مئتين وخمسين بكسلاً
/// يقصّان كلّ عنوانٍ فيهما.
class _SettingsColumns extends StatelessWidget {
  const _SettingsColumns();

  static const List<Widget> _pharmacySide = [
    _PharmacyGroup(),
    _SalesGroup(),
    _ConnectivityGroup(),
  ];

  static const List<Widget> _appSide = [
    _AppearanceGroup(),
    _AccountGroup(),
    _AboutGroup(),
  ];

  @override
  Widget build(BuildContext context) {
    if (context.isCompact) {
      return const _Stack(groups: [..._pharmacySide, ..._appSide]);
    }
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _Stack(groups: _pharmacySide)),
        SizedBox(width: AppSpacing.lg),
        Expanded(child: _Stack(groups: _appSide)),
      ],
    );
  }
}

/// مجموعاتٌ فوق بعضها بفراغٍ واحدٍ بينها.
class _Stack extends StatelessWidget {
  const _Stack({required this.groups});

  final List<Widget> groups;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < groups.length; i++) ...[
        if (i > 0) const SizedBox(height: AppSpacing.xl),
        groups[i],
      ],
    ],
  );
}

/// يُعلِم المستخدم بنتيجة الحفظ — نفس الرسالة في كل إعداد.
void _notify(BuildContext context, {required bool saved}) {
  if (!context.mounted) return;
  if (saved) {
    AppSnackbar.success(context, AppStrings.settingsSaved);
  } else {
    AppSnackbar.error(context, AppStrings.saveFailed);
  }
}

// ═══════════════════════ الصيدلية ═══════════════════════

class _PharmacyGroup extends StatelessWidget {
  const _PharmacyGroup();

  @override
  Widget build(BuildContext context) => const SettingsGroup(
    icon: Icons.local_pharmacy_outlined,
    title: 'الصيدلية',
    footnote: AppStrings.changeWarehouseSoon,
    rows: [_PharmacyNameRow(), _DefaultWarehouseRow()],
  );
}

class _PharmacyNameRow extends ConsumerWidget {
  const _PharmacyNameRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(pharmacyNameProvider);
    return SettingsRow(
      icon: Icons.storefront_outlined,
      title: AppStrings.pharmacyName,
      description: 'الاسم الذي يظهر في الفواتير والتقارير المطبوعة',
      onTap: () => _edit(context, ref, async.value),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SettingsValueLabel(
            value: async.value,
            fallback: AppStrings.notSet,
            loading: async.isLoading,
            maxWidth: 160,
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: AppSizes.iconSm),
            tooltip: AppStrings.edit,
            visualDensity: VisualDensity.compact,
            onPressed: () => _edit(context, ref, async.value),
          ),
        ],
      ),
    );
  }

  /// الحوار من [showEntityFormDialog] لا مبنيّاً هنا: كان نسخةً يدوية بنفس
  /// التصميم، فتتبدّل مع كل تحسين في المكوّن المشترك وتتخلّف عنه.
  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    String? current,
  ) async {
    final result = await showEntityFormDialog(
      context,
      title: AppStrings.pharmacyName,
      icon: Icons.storefront_outlined,
      fields: [
        EntityField(
          key: 'name',
          label: AppStrings.pharmacyName,
          initial: current ?? '',
          isRequired: true,
        ),
      ],
    );
    if (result == null) return;

    final saved = await ref
        .read(settingsRepositoryProvider)
        .setValue(AppConstants.pharmacyNameKey, result['name'] ?? '');

    ref.invalidate(pharmacyNameProvider);
    if (!context.mounted) return;
    saved.fold(
      (_) => _notify(context, saved: true),
      (_) => _notify(context, saved: false),
    );
  }
}

/// المستودع الرئيسي — يُحلّ تلقائياً من الخادم، وتغييره ميزة مؤجَّلة
/// (القفل ظاهرٌ عن قصد، وحاشيةُ المجموعة تقول السبب).
class _DefaultWarehouseRow extends ConsumerWidget {
  const _DefaultWarehouseRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(defaultWarehouseProvider);
    final warehouse = async.value;
    return SettingsRow(
      icon: Icons.inventory_2_outlined,
      title: AppStrings.defaultWarehouse,
      description: 'كلّ بيعٍ وشراءٍ وجردٍ يُسجَّل فيه — يُحدَّد من الخادم',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SettingsValueLabel(
            value: warehouse == null
                ? null
                : (warehouse.name.isNotEmpty ? warehouse.name : warehouse.id),
            fallback: async.hasError ? 'تعذّر التحديد' : AppStrings.notSet,
            loading: async.isLoading,
            maxWidth: 150,
          ),
          AppSpacing.gapSm,
          Tooltip(
            message: AppStrings.changeWarehouseSoon,
            child: Icon(
              Icons.lock_outline,
              size: AppSizes.iconSm,
              color: Theme.of(context).disabledColor,
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════ البيع والمخزون ═══════════════════════

class _SalesGroup extends StatelessWidget {
  const _SalesGroup();

  @override
  Widget build(BuildContext context) => const SettingsGroup(
    icon: Icons.point_of_sale_outlined,
    title: 'البيع والمخزون',
    rows: [
      _AllowNegativeSaleRow(),
      _AssistantSalesAlertsRow(),
      _LowStockThresholdRow(),
    ],
  );
}

/// تنبيهات المبيعات والمصاريف — إعدادٌ للصيدلية كلّها: مَن يُطفئه يُطفئه
/// عن كل الأجهزة، فالمدير لا يُلاحق جهازاً جهازاً ليسكته (منقول عن الموبايل).
/// المفتاح واحد (AssistantSalesAlerts) ويغطي على الخادم إشعارَي البيع
/// (بمجموع مبيعات اليوم لكل عملة) والمصروف (بلا رصيد الصندوق).
class _AssistantSalesAlertsRow extends ConsumerWidget {
  const _AssistantSalesAlertsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(assistantSalesAlertsProvider);
    return SettingsRow(
      icon: Icons.notifications_active_outlined,
      title: 'تنبيهات المبيعات والمصاريف',
      description: 'إشعارٌ للمدير عند كل بيعة (مع مجموع مبيعات اليوم) وكل مصروف',
      trailing: Switch(
        value: async.value ?? false,
        onChanged: async.isLoading ? null : (v) => _set(context, ref, v),
      ),
    );
  }

  Future<void> _set(BuildContext context, WidgetRef ref, bool value) async {
    final result = await ref.read(settingsRepositoryProvider).setValue(
        AppConstants.assistantSalesAlertsKey, value ? 'true' : 'false');

    // يُبطَل المزوّد في الحالتين — نفس منطق مفتاح البيع بالسالب أعلاه.
    ref.invalidate(assistantSalesAlertsProvider);
    if (!context.mounted) return;
    result.fold(
      (_) => _notify(context, saved: true),
      (_) => _notify(context, saved: false),
    );
  }
}

/// حدُّ المخزون المنخفض — عنده أو دونه يُعلَّم الدواء «منخفضاً» في كروت
/// نقطة البيع وقائمة الأدوية. كان مثبَّتاً 10 يدوياً بلا إعدادٍ يُغيَّر.
class _LowStockThresholdRow extends ConsumerWidget {
  const _LowStockThresholdRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(lowStockThresholdProvider);
    return SettingsRow(
      icon: Icons.inventory_2_outlined,
      title: 'حدّ المخزون المنخفض',
      description: 'الكمية التي عندها أو دونها يُعلَّم الدواء «منخفضاً»',
      onTap: async.hasValue ? () => _edit(context, ref, async.value!) : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SettingsValueLabel(
            value: async.value?.toString(),
            fallback: '—',
            loading: async.isLoading,
            maxWidth: 80,
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: AppSizes.iconSm),
            tooltip: AppStrings.edit,
            visualDensity: VisualDensity.compact,
            onPressed:
                async.hasValue ? () => _edit(context, ref, async.value!) : null,
          ),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, int current) async {
    final result = await showEntityFormDialog(
      context,
      title: 'حدّ المخزون المنخفض',
      icon: Icons.inventory_2_outlined,
      fields: [
        EntityField(
          key: 'threshold',
          label: 'الحدّ (بالوحدة الأساسية)',
          initial: '$current',
          isRequired: true,
        ),
      ],
    );
    if (result == null) return;

    final parsed = int.tryParse((result['threshold'] ?? '').trim());
    if (parsed == null || parsed < 0) {
      if (context.mounted) {
        AppSnackbar.error(context, 'أدخل رقماً صحيحاً غير سالب');
      }
      return;
    }

    final saved = await ref
        .read(settingsRepositoryProvider)
        .setValue(AppConstants.lowStockThresholdKey, '$parsed');

    ref.invalidate(lowStockThresholdProvider);
    if (!context.mounted) return;
    saved.fold(
      (_) => _notify(context, saved: true),
      (_) => _notify(context, saved: false),
    );
  }
}

class _AllowNegativeSaleRow extends ConsumerWidget {
  const _AllowNegativeSaleRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(allowNegativeSaleProvider);
    return SettingsRow(
      icon: Icons.production_quantity_limits,
      title: AppStrings.allowNegativeSale,
      description: AppStrings.allowNegativeSaleHint,
      trailing: Switch(
        value: async.value ?? false,
        onChanged: async.isLoading ? null : (v) => _set(context, ref, v),
      ),
    );
  }

  Future<void> _set(BuildContext context, WidgetRef ref, bool value) async {
    final result = await ref
        .read(settingsRepositoryProvider)
        .setValue(AppConstants.allowNegativeSaleKey, value ? 'true' : 'false');

    // يُبطَل المزوّد في الحالتين: الفشل يعيد المفتاح إلى قيمة الخادم الحقيقية
    // بدل تركه يعرض ما لم يُحفَظ.
    ref.invalidate(allowNegativeSaleProvider);
    if (!context.mounted) return;
    result.fold(
      (_) => _notify(context, saved: true),
      (_) => _notify(context, saved: false),
    );
  }
}

// ═══════════════════════ الاتصال والبيانات ═══════════════════════

class _ConnectivityGroup extends StatelessWidget {
  const _ConnectivityGroup();

  @override
  Widget build(BuildContext context) => const SettingsGroup(
    icon: Icons.cloud_outlined,
    title: AppStrings.connectivitySection,
    rows: [_OfflineModeRow(), _SyncDataRow(), _RestoreDataRow()],
  );
}

class _OfflineModeRow extends ConsumerWidget {
  const _OfflineModeRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(workModeControllerProvider) == WorkMode.offline;
    return SettingsRow(
      icon: offline ? Icons.cloud_off_outlined : Icons.cloud_done_outlined,
      iconColor: offline ? Theme.of(context).colorScheme.error : null,
      title: AppStrings.offlineMode,
      description: AppStrings.offlineModeHint,
      trailing: Switch(
        value: offline,
        onChanged: (v) =>
            ref.read(workModeControllerProvider.notifier).toggleOffline(v),
      ),
    );
  }
}

/// «تحديث البيانات» — مزامنة شاملة: ترحيل الكتابات المعلَّقة ثم سحب الكاش،
/// مع عرض التقدّم وآخر وقت مزامنة وعدد العمليات المعلَّقة.
class _SyncDataRow extends ConsumerWidget {
  const _SyncDataRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(dataSyncControllerProvider);
    final pending = ref.watch(pendingOperationsCountProvider).value ?? 0;

    return SettingsRow(
      icon: Icons.cloud_sync_outlined,
      title: AppStrings.syncData,
      description: _description(sync, pending),
      trailing: sync.running
          ? const SettingsBusyIndicator()
          : OutlinedButton.icon(
              onPressed: () => _run(context, ref),
              icon: const Icon(Icons.sync, size: AppSizes.iconSm),
              label: const Text('تحديث الآن'),
            ),
    );
  }

  static String _description(SyncProgress sync, int pending) {
    final String base;
    if (sync.running) {
      base = '${AppStrings.syncing} ${sync.step ?? ''}'.trim();
    } else if (sync.lastSyncedAt != null) {
      base = '${AppStrings.lastSynced}: ${_fmtTime(sync.lastSyncedAt!)}';
    } else {
      base = AppStrings.syncDataHint;
    }
    return pending > 0
        ? '$base • ${AppStrings.pendingOperations}: $pending'
        : base;
  }

  Future<void> _run(BuildContext context, WidgetRef ref) async {
    await ref.read(dataSyncControllerProvider.notifier).syncAll();
    if (!context.mounted) return;
    final st = ref.read(dataSyncControllerProvider);
    if (st.offline) {
      AppSnackbar.error(context, AppStrings.noInternetToRefresh);
    } else {
      AppSnackbar.success(context, AppStrings.syncDone);
    }
  }

  static String _fmtTime(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// «إعادة تخزين البيانات» — بابُ النسخة المحلّية حين لا تُصلحها مزامنة.
///
/// وهي تحت «تحديث البيانات» لا بدلاً منه: ذاك يسحب ما تغيّر وهذا يُنزّل النوعَ
/// كاملاً من جديد، فلا يُقصد إلا عن قصد.
class _RestoreDataRow extends ConsumerWidget {
  const _RestoreDataRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(restoreControllerProvider);

    return SettingsRow(
      icon: Icons.settings_backup_restore,
      title: AppStrings.restoreData,
      description: progress.busy
          ? AppStrings.restoring
          : AppStrings.restoreDataHint,
      trailing: progress.busy
          ? const SettingsBusyIndicator()
          : OutlinedButton(
              onPressed: () => showRestoreDataDialog(context),
              child: const Text('اختيار البيانات'),
            ),
    );
  }
}

// ═══════════════════════ المظهر وبيئة العمل ═══════════════════════

class _AppearanceGroup extends StatelessWidget {
  const _AppearanceGroup();

  @override
  Widget build(BuildContext context) => const SettingsGroup(
    icon: Icons.display_settings_outlined,
    title: 'المظهر وبيئة العمل',
    rows: [_ThemeModeRow(), _ShortcutsRow()],
  );
}

/// فاتح / داكن / يتبع النظام — يُحفَظ ويُطبَّق فوراً.
class _ThemeModeRow extends ConsumerWidget {
  const _ThemeModeRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return SettingsRow(
      icon: Icons.palette_outlined,
      title: 'مظهر التطبيق',
      description: 'يُطبَّق فوراً ويُحفَظ لهذا الجهاز',
      trailing: AppSegmentedPill<ThemeMode>(
        dense: true,
        options: const [
          AppSegmentedOption(
            value: ThemeMode.system,
            icon: Icons.brightness_auto_outlined,
            label: 'النظام',
            tooltip: 'يتبع إعداد ويندوز',
          ),
          AppSegmentedOption(
            value: ThemeMode.light,
            icon: Icons.light_mode_outlined,
            label: 'فاتح',
          ),
          AppSegmentedOption(
            value: ThemeMode.dark,
            icon: Icons.dark_mode_outlined,
            label: 'داكن',
          ),
        ],
        selected: mode,
        onChanged: (v) => ref.read(themeModeProvider.notifier).set(v),
      ),
    );
  }
}

class _ShortcutsRow extends StatelessWidget {
  const _ShortcutsRow();

  @override
  Widget build(BuildContext context) => SettingsRow(
    icon: Icons.keyboard_command_key,
    title: 'اختصارات لوحة المفاتيح',
    description: 'عرضُ كلّ اختصارٍ وتغييرُ تركيبته، وإظهارُ شريط التلميحات',
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ShortcutsPage()),
    ),
  );
}

// ═══════════════════════ الحساب ═══════════════════════

class _AccountGroup extends StatelessWidget {
  const _AccountGroup();

  @override
  Widget build(BuildContext context) => const SettingsGroup(
    icon: Icons.person_outline,
    title: AppStrings.account,
    rows: [_AccountRow()],
  );
}

class _AccountRow extends StatelessWidget {
  const _AccountRow();

  @override
  Widget build(BuildContext context) => SettingsRow(
    icon: Icons.account_circle_outlined,
    title: 'الملفّ الشخصي',
    description: 'بياناتُك وصلاحياتُك، وتسجيلُ الخروج',
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AccountPage()),
    ),
  );
}

// ═══════════════════════ التطبيق والدعم ═══════════════════════

class _AboutGroup extends StatelessWidget {
  const _AboutGroup();

  @override
  Widget build(BuildContext context) => SettingsGroup(
    icon: Icons.info_outline,
    title: 'التطبيق والدعم',
    rows: [
      const _UpdateRow(),
      for (var i = 0; i < AppConstants.supportWhatsAppNumbers.length; i++)
        _WhatsAppSupportRow(
          number: AppConstants.supportWhatsAppNumbers[i],
          alternate: i > 0,
        ),
    ],
  );
}

/// الإصدار المثبَّت، وفحصٌ يدويّ للتحديث.
class _UpdateRow extends ConsumerStatefulWidget {
  const _UpdateRow();

  @override
  ConsumerState<_UpdateRow> createState() => _UpdateRowState();
}

class _UpdateRowState extends ConsumerState<_UpdateRow> {
  bool _checking = false;

  Future<void> _check() async {
    setState(() => _checking = true);
    try {
      final st = await ref.read(appUpdateProvider.notifier).check(manual: true);
      if (!mounted) return;
      if (st.hasUpdate && st.info != null) {
        await showUpdateDialog(context, st.info!, mandatory: st.isMandatory);
      } else {
        AppSnackbar.success(context, 'لديك أحدث إصدار');
      }
    } catch (_) {
      if (mounted) {
        AppSnackbar.error(
          context,
          'تعذّر التحقّق من التحديثات — تحقّق من الاتصال',
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(appUpdateProvider);
    final hasUpdate = st.hasUpdate && st.info != null;
    return SettingsRow(
      icon: Icons.desktop_windows_outlined,
      iconColor: hasUpdate ? context.semantic.warning : null,
      title: 'الإصدار $kAppVersionName',
      description: hasUpdate
          ? 'يتوفّر الإصدار ${st.info!.versionName}'
          : 'رقم البناء $kAppBuildNumber — مثبَّت على هذا الجهاز',
      trailing: _checking
          ? const SettingsBusyIndicator()
          : OutlinedButton.icon(
              onPressed: _check,
              icon: const Icon(
                Icons.system_update_alt,
                size: AppSizes.iconSm,
              ),
              label: Text(hasUpdate ? 'تحديث' : 'التحقّق من التحديثات'),
            ),
    );
  }
}

class _WhatsAppSupportRow extends StatelessWidget {
  const _WhatsAppSupportRow({required this.number, required this.alternate});

  final String number;

  /// الرقم الثاني — يُسمّى بديلاً لا «الدعم الفنّي» مرّةً أخرى: صفّان
  /// بعنوانٍ واحدٍ يُقرآن تكراراً لا خيارين.
  final bool alternate;

  static const _whatsappGreen = Color(0xFF25D366);

  @override
  Widget build(BuildContext context) => SettingsRow(
    icon: Icons.support_agent,
    iconColor: _whatsappGreen,
    title: alternate ? 'الدعم الفنّي — رقمٌ بديل' : 'الدعم الفنّي — واتساب',
    // علامةُ الاتّجاه قبل الرقم: «‎+963…‎» في سياقٍ عربيّ تُقرأ معكوسةً
    // لولاها، فيصير الرمزُ الدوليّ في آخر الرقم.
    description: '‎${formatWhatsAppNumber(number)}',
    onTap: () => openWhatsApp(context, number),
  );
}
