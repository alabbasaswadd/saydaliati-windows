import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/app/sync/data_sync_controller.dart';
import 'package:saydaliati/core/config/app_version.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/offline/sync/sync_service.dart';
import 'package:saydaliati/core/session/session_controller.dart';
import 'package:saydaliati/core/theme/app_breakpoints.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/auth/auth_providers.dart';
import 'package:saydaliati/shared/utils/formatters.dart';
import 'package:saydaliati/shared/widgets/buttons/app_refresh_button.dart';
import 'package:saydaliati/shared/widgets/dialogs/app_dialogs.dart';
import 'package:saydaliati/shared/widgets/feedback/app_snackbar.dart';
import 'package:saydaliati/shared/widgets/settings/settings_widgets.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

/// الملف الشخصي — **صفحة سطح مكتب لا قائمة موبايل**.
///
/// كانت صورةً رمزية في المنتصف، ثم `ListTile`s تمتدّ على عرض النافذة كلّه،
/// فالهاتف والبريد (نصٌّ لاتيني) يلتصقان بالطرف المقابل للعناوين، واسم
/// الصيدلية مكرَّرٌ مرّتين، وزرّ خروجٍ أحمر بعرض الشاشة كأنه الفعلُ الرئيسي.
///
/// والآن — بهويّة صفحة الإعدادات نفسها:
///  * **بطاقة هوية** عريضة: الحرف الأول من الاسم في مربّعٍ بلونَي الشعار،
///    الاسم والصيدلية، وشاراتُ الدور والصلاحيات ونوع الاشتراك.
///  * **عمودان**: يميناً بيانات الصيدلية والحساب، يساراً هذا الجهاز والجلسة.
///  * الهاتف والبريد يُنسخان بنقرة (فأرة سطح المكتب لا ضغطٌ مطوَّل).
///  * تسجيل الخروج صفٌّ في «الجلسة» بزرٍّ محدَّد الحجم — حاضرٌ لا صارخ.
///
/// تسجيل الخروج **هنا وحده**: كان مكرَّراً في الإعدادات أيضاً، والتكرار في
/// فعلٍ لا رجعة فيه يجعل مكانه غير متوقَّع.
class AccountPage extends ConsumerWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.accountTitle),
        actions: [
          AppRefreshButton(
            onRefresh: () => ref.refresh(currentUserProvider.future),
          ),
        ],
      ),
      body: async.when(
        loading: () => const LoadingState(),
        error: (e, _) => ErrorState.fromError(
          e,
          onRetry: () => ref.invalidate(currentUserProvider),
        ),
        data: (me) => _AccountBody(me: _Me.from(me)),
      ),
    );
  }
}

/// بيانات `/Auth/me` مقروءةً مرّةً واحدة بأسماء واضحة.
class _Me {
  const _Me({
    required this.pharmacy,
    required this.userName,
    required this.role,
    required this.phone,
    required this.email,
    required this.permissions,
    required this.stockOn,
  });

  factory _Me.from(Map<String, dynamic> me) {
    String text(Object? v) => v?.toString().trim() ?? '';
    return _Me(
      pharmacy: text(me['pharmacyName']),
      userName: text(me['userName']),
      role: text(me['roleName']),
      phone: text(me['phone']),
      email: text(me['email']),
      // عدد الصلاحيات من الحمولة نفسها — لا نداء شبكة إضافي.
      permissions: me['permissions'] is List
          ? (me['permissions'] as List).length
          : null,
      stockOn: me['stockEnabled'] != false,
    );
  }

  final String pharmacy;
  final String userName;
  final String role;
  final String phone;
  final String email;
  final int? permissions;
  final bool stockOn;

  String get displayPharmacy =>
      pharmacy.isNotEmpty ? pharmacy : AppStrings.appName;

  /// الاسم الظاهر في البطاقة: اسم المستخدم، وإلا الصيدلية.
  String get displayName => userName.isNotEmpty ? userName : displayPharmacy;
}

class _AccountBody extends StatelessWidget {
  const _AccountBody({required this.me});

  final _Me me;

  @override
  Widget build(BuildContext context) {
    final pharmacySide = <Widget>[_PharmacyGroup(me: me), _RoleGroup(me: me)];
    const deviceSide = <Widget>[_DeviceGroup(), _SessionGroup()];

    return ConstrainedContent(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          _IdentityCard(me: me),
          // وضع الاشتراك يُقال هنا لا في كل شاشة: من يتساءل «أين المبيعات؟»
          // يفتح حسابه فيجد الجواب.
          if (!me.stockOn) ...[AppSpacing.vLg, const _CatalogOnlyBanner()],
          AppSpacing.vXl,
          if (context.isCompact)
            _Stack(groups: [...pharmacySide, ...deviceSide])
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _Stack(groups: pharmacySide)),
                AppSpacing.hLg,
                const Expanded(child: _Stack(groups: deviceSide)),
              ],
            ),
        ],
      ),
    );
  }
}

class _Stack extends StatelessWidget {
  const _Stack({required this.groups});

  final List<Widget> groups;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < groups.length; i++) ...[
        if (i > 0) AppSpacing.vXl,
        groups[i],
      ],
    ],
  );
}

// ═══════════════════════ بطاقة الهوية ═══════════════════════

/// بطاقة عريضة بتدرّجٍ خفيف من أخضر الشعار إلى أزرقه، فيها الصورة الرمزية
/// والاسم وشارات الحساب — أوّل ما تقع عليه العين، وتقول «مَن أنا» بلمحة.
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.me});

  final _Me me;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = context.semantic;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: AppRadius.brLg,
        border: Border.all(color: semantic.border),
        gradient: LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: [
            Color.alphaBlend(
              scheme.primary.withValues(alpha: 0.10),
              semantic.card,
            ),
            Color.alphaBlend(
              scheme.secondary.withValues(alpha: 0.07),
              semantic.card,
            ),
          ],
        ),
      ),
      child: Stack(
        children: [
          // شعار صيدليتي علامةً مائية في الطرف الآخر — يملأ الفراغ بهوية
          // التطبيق دون أن يزاحم النص.
          PositionedDirectional(
            end: -24,
            top: -36,
            bottom: -36,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.08,
                // صورة الشعار بخلفيةٍ فاتحة مربّعة: تُذاب حوافّها تدريجياً
                // فلا يظهر حدّ المربّع فوق تدرّج البطاقة.
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (bounds) => const RadialGradient(
                    colors: [Colors.white, Colors.transparent],
                    stops: [0.5, 0.72],
                  ).createShader(bounds),
                  child: Image.asset(
                    'assets/icon/app_icon.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Row(
              children: [
                _Avatar(name: me.displayName),
                const SizedBox(width: AppSpacing.xl),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        me.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            Icons.local_pharmacy_outlined,
                            size: AppSizes.iconXs,
                            color: semantic.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              me.displayPharmacy,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: semantic.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      AppSpacing.vMd,
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          if (me.role.isNotEmpty)
                            _Chip(
                              icon: Icons.badge_outlined,
                              label: me.role,
                              color: scheme.primary,
                            ),
                          if (me.permissions != null)
                            _Chip(
                              icon: Icons.verified_user_outlined,
                              label:
                                  '${Formatters.integer(me.permissions!)} صلاحية',
                              color: scheme.secondary,
                            ),
                          _Chip(
                            icon: me.stockOn
                                ? Icons.workspace_premium_outlined
                                : Icons.menu_book_outlined,
                            label: me.stockOn
                                ? 'اشتراك كامل'
                                : AppStrings.catalogOnlyModeTitle,
                            color: me.stockOn
                                ? semantic.success
                                : semantic.info,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// الحرف الأول من الاسم في مربّعٍ مستدير بلونَي الشعار — هوية التطبيق لا
/// أيقونة «شخص» عامّة تتكرّر في كل برنامج.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initial = name.trim().isEmpty ? '' : name.trim().characters.first;
    return Container(
      width: 84,
      height: 84,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [scheme.primary, scheme.secondary],
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.30),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: initial.isEmpty
          ? const Icon(Icons.person_rounded, size: 42, color: Colors.white)
          : Text(
              initial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 38,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 1,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppSizes.iconXs, color: color),
          const SizedBox(width: AppSpacing.xs + 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════ المجموعات ═══════════════════════

class _PharmacyGroup extends StatelessWidget {
  const _PharmacyGroup({required this.me});

  final _Me me;

  @override
  Widget build(BuildContext context) => SettingsGroup(
    icon: Icons.storefront_outlined,
    title: 'الصيدلية',
    rows: [
      SettingsRow(
        icon: Icons.local_pharmacy_outlined,
        title: AppStrings.pharmacyNameField,
        trailing: SettingsValueLabel(
          value: me.pharmacy,
          fallback: '—',
          maxWidth: 260,
        ),
      ),
      SettingsRow(
        icon: Icons.phone_outlined,
        title: AppStrings.phoneField,
        iconColor: context.semantic.info,
        trailing: _CopyableValue(value: me.phone, label: 'رقم الهاتف'),
      ),
      SettingsRow(
        icon: Icons.alternate_email_rounded,
        title: AppStrings.email,
        iconColor: context.semantic.info,
        trailing: _CopyableValue(value: me.email, label: 'البريد'),
      ),
    ],
  );
}

class _RoleGroup extends StatelessWidget {
  const _RoleGroup({required this.me});

  final _Me me;

  @override
  Widget build(BuildContext context) => SettingsGroup(
    icon: Icons.admin_panel_settings_outlined,
    title: 'الحساب والصلاحيات',
    footnote:
        'الدور والصلاحيات يحدّدها مدير الصيدلية من «المستخدمون والصلاحيات».',
    rows: [
      SettingsRow(
        icon: Icons.person_outline,
        title: 'اسم المستخدم',
        trailing: SettingsValueLabel(value: me.userName, fallback: '—'),
      ),
      SettingsRow(
        icon: Icons.badge_outlined,
        title: AppStrings.roleLabel,
        trailing: SettingsValueLabel(value: me.role, fallback: '—'),
      ),
      SettingsRow(
        icon: Icons.verified_user_outlined,
        title: AppStrings.permissionsLabel,
        description: 'ما يحقّ لهذا الحساب فتحه وتعديله',
        trailing: SettingsValueLabel(
          value: me.permissions == null
              ? null
              : AppStrings.permissionsEnabled(
                  Formatters.integer(me.permissions!),
                ),
          fallback: '—',
        ),
      ),
      SettingsRow(
        icon: me.stockOn
            ? Icons.workspace_premium_outlined
            : Icons.menu_book_outlined,
        iconColor: me.stockOn
            ? context.semantic.success
            : context.semantic.info,
        title: 'نوع الاشتراك',
        description: me.stockOn
            ? 'المبيعات والمشتريات والمخزون والكاتلوغ'
            : 'الكاتلوغ وحده — بلا مبيعات ولا مخزون',
        trailing: SettingsValueLabel(
          value: me.stockOn ? 'كامل' : 'كاتلوغ فقط',
          fallback: '—',
        ),
      ),
    ],
  );
}

/// هذا الجهاز — إصدار البرنامج وحال المزامنة: ما يُسأل عنه الدعمُ أولاً.
class _DeviceGroup extends ConsumerWidget {
  const _DeviceGroup();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(dataSyncControllerProvider);
    final pending = ref.watch(pendingOperationsCountProvider).value ?? 0;
    final semantic = context.semantic;

    final String syncValue;
    final Color syncColor;
    if (sync.running) {
      syncValue = AppStrings.syncing;
      syncColor = semantic.info;
    } else if (sync.offline) {
      syncValue = 'بلا اتصال';
      syncColor = semantic.warning;
    } else {
      syncValue = 'متّصل';
      syncColor = semantic.success;
    }

    return SettingsGroup(
      icon: Icons.desktop_windows_outlined,
      title: 'هذا الجهاز',
      rows: [
        const SettingsRow(
          icon: Icons.info_outline,
          title: 'إصدار البرنامج',
          description: 'صيدليتي لويندوز',
          trailing: _Ltr(kAppVersionName),
        ),
        SettingsRow(
          icon: sync.offline
              ? Icons.cloud_off_outlined
              : Icons.cloud_done_outlined,
          iconColor: syncColor,
          title: 'حالة الاتصال',
          description: sync.lastSyncedAt == null
              ? null
              : '${AppStrings.lastSynced}: ${AppDate.ymdHm(sync.lastSyncedAt!)}',
          trailing: _StatusDot(label: syncValue, color: syncColor),
        ),
        SettingsRow(
          icon: Icons.pending_actions_outlined,
          iconColor: pending > 0 ? semantic.warning : null,
          title: AppStrings.pendingOperations,
          description: pending > 0
              ? 'تُرسَل تلقائياً عند عودة الاتصال'
              : 'كل ما على هذا الجهاز وصل إلى الخادم',
          trailing: SettingsValueLabel(
            value: Formatters.integer(pending),
            fallback: '0',
          ),
        ),
      ],
    );
  }
}

class _SessionGroup extends ConsumerWidget {
  const _SessionGroup();

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmationDialog(
      context,
      title: AppStrings.logout,
      message: AppStrings.logoutConfirm,
      confirmLabel: AppStrings.logout,
      icon: Icons.logout,
      destructive: true,
    );
    if (!ok) return;
    await ref.read(sessionControllerProvider.notifier).clear();
    // تحويل الراوتر يأخذ المستخدم إلى شاشة الدخول.
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final danger = Theme.of(context).colorScheme.error;
    return SettingsGroup(
      icon: Icons.lock_outline,
      title: 'الجلسة',
      rows: [
        SettingsRow(
          icon: Icons.logout,
          iconColor: danger,
          title: AppStrings.logout,
          description: 'يُغلق حسابك على هذا الجهاز ويعود إلى شاشة الدخول',
          trailing: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: danger,
              side: BorderSide(color: danger.withValues(alpha: 0.5)),
            ),
            onPressed: () => _logout(context, ref),
            icon: const Icon(Icons.logout, size: AppSizes.iconSm),
            label: const Text(AppStrings.logout),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════ عناصر صغيرة ═══════════════════════

/// قيمة لاتينية (هاتف/بريد) في طرف الصفّ مع زرّ نسخ.
///
/// الاتجاه LTR لتُقرأ الأرقام والبريد صحيحة، والمحاذاة إلى **الطرف الخارجي**
/// (يسار الصفّ في واجهة عربية) — كانت تلتصق بالجهة المعاكسة فتبدو مقطوعة.
class _CopyableValue extends StatelessWidget {
  const _CopyableValue({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) {
      return Text(
        '—',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: context.semantic.textSecondary),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: _Ltr(value),
        ),
        const SizedBox(width: AppSpacing.xs),
        IconButton(
          tooltip: 'نسخ $label',
          visualDensity: VisualDensity.compact,
          iconSize: AppSizes.iconSm,
          color: context.semantic.textSecondary,
          icon: const Icon(Icons.copy_rounded),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: value));
            if (context.mounted) AppSnackbar.success(context, 'نُسخ $label');
          },
        ),
      ],
    );
  }
}

class _Ltr extends StatelessWidget {
  const _Ltr(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: text,
    waitDuration: const Duration(milliseconds: 600),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.left,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: AppSpacing.sm),
      Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    ],
  );
}

/// لافتة وضع «الكاتلوغ فقط»: معلومة عن الاشتراك بنبرة info — ليست خطأً ولا
/// تحذيراً، فالتطبيق يعمل كما بيع — ولا عنصر تفاعلي فيها.
class _CatalogOnlyBanner extends StatelessWidget {
  const _CatalogOnlyBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = context.semantic.info;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: info.withValues(alpha: 0.10),
        borderRadius: AppRadius.brMd,
        border: Border.all(color: info.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.menu_book_outlined, size: 20, color: info),
          AppSpacing.hSm,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppStrings.catalogOnlyModeTitle,
                  style: theme.textTheme.titleSmall?.copyWith(color: info),
                ),
                const SizedBox(height: 2),
                Text(
                  AppStrings.catalogOnlyModeBody,
                  style: theme.textTheme.bodySmall?.copyWith(color: info),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
