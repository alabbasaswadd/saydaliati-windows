import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';

/// مكوّنات شاشة الإعدادات على سطح المكتب — **صفٌّ ومجموعةٌ وقيمة**.
///
/// الشاشةُ كانت قائمةَ موبايل: `ListTile` داخل `Card` تمتدّ على عرض نافذةٍ
/// بألفٍ ومئتَي بكسل، فيقف العنوانُ في أقصى اليمين ومفتاحُه في أقصى اليسار
/// وبينهما خلاءٌ تقطعه العينُ في كل سطر. وعلى سطح المكتب فأرةٌ تُمرَّر وشاشةٌ
/// عريضةٌ قصيرة: فالصفُّ هنا يستجيب للتمرير، والمجموعاتُ تُصَفّ في عمودين
/// فيقصُر الطومار ويُستعمَل العرضُ المهدور.

/// أيقونةُ الصفّ في مربّعٍ مصبوغ — تمييزُ الإعداد بلمحةٍ قبل قراءة اسمه، كما
/// في إعدادات ويندوز. والمربّعُ يُعطي الأيقونةَ وزناً لا تناله عاريةً في صفٍّ
/// فيه نصّان.
class SettingsIconTile extends StatelessWidget {
  const SettingsIconTile({required this.icon, this.color, super.key});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: AppSizes.settingsIconTile,
      height: AppSizes.settingsIconTile,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: AppRadius.brSm,
      ),
      child: Icon(icon, size: AppSizes.iconSm, color: accent),
    );
  }
}

/// صفُّ إعدادٍ واحد: أيقونةٌ مصبوغة، فاسمٌ وشرحُه، فأداةُ التحكّم.
///
/// الشرحُ ليس زينة: «الاختصارات» و«الحساب» و«مظهر التطبيق» كانت أسماءً عاريةً
/// لا تقول ما وراءها، والسطرُ الثاني يُغني عن فتحِ الصفحة لمعرفة ما فيها.
class SettingsRow extends StatefulWidget {
  const SettingsRow({
    required this.icon,
    required this.title,
    this.description,
    this.trailing,
    this.onTap,
    this.iconColor,
    this.enabled = true,
    super.key,
  });

  final IconData icon;
  final String title;

  /// سطرٌ واحد يقول ما يفعله الإعداد — أو ما يُوجَد خلف الصفّ إن كان باباً.
  final String? description;

  /// أداةُ التحكّم: مفتاحٌ أو مبدّلٌ أو زرّ. تُترَك فارغةً في الصفّ الذي يفتح
  /// صفحةً، فيوضع مكانَها سهمُ الخروج.
  final Widget? trailing;

  final VoidCallback? onTap;
  final Color? iconColor;

  /// صفٌّ معطَّل — يبهت ولا يستجيب، وشرحُه يبقى مقروءاً ليُعرَف السبب.
  final bool enabled;

  @override
  State<SettingsRow> createState() => _SettingsRowState();
}

class _SettingsRowState extends State<SettingsRow> {
  bool _hovered = false;

  bool get _tappable => widget.enabled && widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = context.semantic.textSecondary;

    return MouseRegion(
      cursor: _tappable ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: _tappable ? widget.onTap : null,
        child: AnimatedContainer(
          duration: AppMotion.control,
          curve: AppMotion.curve,
          constraints: const BoxConstraints(
            minHeight: AppSizes.settingsRowMinHeight,
          ),
          color: _hovered && _tappable
              ? theme.colorScheme.primary.withValues(alpha: 0.05)
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              SettingsIconTile(
                icon: widget.icon,
                color: widget.enabled ? widget.iconColor : theme.disabledColor,
              ),
              AppSpacing.gapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: widget.enabled
                            ? theme.colorScheme.onSurface
                            : theme.disabledColor,
                      ),
                    ),
                    if (widget.description != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.description!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              AppSpacing.gapMd,
              if (widget.trailing != null)
                widget.trailing!
              else if (_tappable)
                // سهمُ الخروج لا «chevron» الموبايل: هذا صفٌّ يفتح صفحةً،
                // والسهمُ المائل يقولها دون أن يعتمد على اتجاه اللغة.
                Icon(Icons.north_east, size: AppSizes.iconSm, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// مجموعةُ إعداداتٍ واحدة: رأسٌ بأيقونةٍ واسم، وصفوفٌ يفصلها خطٌّ شعريّ،
/// وحاشيةٌ اختيارية تحتها.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    required this.icon,
    required this.title,
    required this.rows,
    this.footnote,
    super.key,
  });

  final IconData icon;
  final String title;
  final List<Widget> rows;

  /// سطرٌ تحت البطاقة يشرح قيداً أو وعداً لا يخصّ صفّاً بعينه.
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            right: AppSpacing.xs,
            left: AppSpacing.xs,
            bottom: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: AppSizes.iconSm,
                color: theme.colorScheme.primary,
              ),
              AppSpacing.gapSm,
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, thickness: 1, color: semantic.border),
                rows[i],
              ],
            ],
          ),
        ),
        if (footnote != null)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.sm,
              right: AppSpacing.sm,
              left: AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline,
                  size: AppSizes.iconXs,
                  color: semantic.textSecondary,
                ),
                AppSpacing.gapSm,
                Expanded(
                  child: Text(
                    footnote!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: semantic.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// القيمةُ الحاليّة في طرف الصفّ — اسمُ الصيدلية، اسمُ المستودع…
///
/// في الطرف لا تحت العنوان: السطرُ الثاني موضعُ الشرح الثابت، والقيمةُ
/// المتغيّرة تُقرأ حيث يُقرأ المفتاحُ والزرُّ في بقية الصفوف.
class SettingsValueLabel extends StatelessWidget {
  const SettingsValueLabel({
    required this.value,
    required this.fallback,
    this.loading = false,
    this.maxWidth = 200,
    super.key,
  });

  final String? value;
  final String fallback;
  final bool loading;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = context.semantic.textSecondary;
    final v = value;
    final isSet = !loading && v != null && v.isNotEmpty;
    final text = loading ? '…' : (isSet ? v : fallback);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.end,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: isSet ? FontWeight.w700 : FontWeight.w400,
          color: isSet ? theme.colorScheme.onSurface : muted,
        ),
      ),
    );
  }
}

/// مؤشّرُ عملٍ جارٍ في طرف الصفّ — بقياس أداة التحكّم نفسها، فلا يقفز الصفُّ
/// حين يبدأ العمل أو ينتهي.
class SettingsBusyIndicator extends StatelessWidget {
  const SettingsBusyIndicator({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: AppSizes.iconMd,
    height: AppSizes.iconMd,
    child: CircularProgressIndicator(strokeWidth: 2),
  );
}
