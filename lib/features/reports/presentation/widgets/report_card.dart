import 'package:flutter/material.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';

/// رقمٌ واحد في شبكة أرقام البطاقة: تسميةٌ صغيرة فوق قيمةٍ بارزة.
class ReportMetric {
  const ReportMetric(
    this.label,
    this.value, {
    this.color,
    this.strong = false,
  });

  final String label;
  final String value;

  /// لونُ القيمة — للموقَّع (ربحٌ أخضر، خسارةٌ حمراء) وحده؛ وما عداه يأخذ
  /// لونَ النصّ العاديّ، فلا تتنافس الأرقام كلُّها على الانتباه.
  final Color? color;

  /// الرقمُ الرئيسيّ في البطاقة (الإجمالي عادةً) — أكبرُ خطّاً.
  final bool strong;
}

/// إجراءٌ على البطاقة: أيقونةٌ بتلميحٍ في ذيلها.
class ReportCardAction {
  const ReportCardAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
}

/// بطاقةُ التقارير الموحَّدة: **ترويسةٌ، ثمّ شبكةُ أرقام، ثمّ تفصيلٌ يُطلَب.**
///
/// وهي الشكلُ الواحد لتقارير التطبيق كلِّها — المبيعاتُ والمشترياتُ والجردُ
/// والصلاحيةُ وغيرُها. فما تعلّمه الصيدليّ في شاشةٍ يعرفه في البقيّة: الترويسةُ
/// تقول «ما هذا ومتى»، والشبكةُ تقول «بكم»، والتفصيلُ لمن سأل.
///
/// **والتفصيلُ لا يُبنى قبل أن يُطلب.** `expandedBuilder` يُستدعى عند أوّل
/// فتح، ويُحفظ بعدها: تقريرُ شهرٍ فيه مئاتُ الفواتير كان سيبني أسطرَها كلَّها
/// وهي مطويّةٌ لا تُرى.
class ReportCard extends StatefulWidget {
  const ReportCard({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.badge,
    this.metrics = const [],
    this.expandLabel,
    this.expandedBuilder,
    this.actions = const [],
    this.accent,
    this.onTap,
    super.key,
  });

  final IconData icon;

  /// السطر الأوّل — «فاتورة ‎#18»، اسمُ الدواء، اسمُ الحساب…
  final String title;

  /// تحت العنوان — «نقدي · 3 أصناف».
  final String? subtitle;

  /// طرفُ الترويسة — التاريخ عادةً.
  final String? trailing;

  /// وسمٌ ملوّن في الترويسة (مرتجع، منتهٍ، نفد المخزون…).
  final ReportCardBadge? badge;

  final List<ReportMetric> metrics;

  /// نصُّ زرّ التوسيع — «عرض الأصناف». غيابُه مع وجود [expandedBuilder] يجعل
  /// البطاقةَ كلَّها هي الزرّ.
  final String? expandLabel;

  /// تفصيلُ البطاقة. `null` يعني بطاقةً لا تُفتَح.
  final WidgetBuilder? expandedBuilder;

  final List<ReportCardAction> actions;

  /// شريطٌ لونيّ على حافة البطاقة — حالةٌ تستحقّ النظر (بيعٌ بخسارة، صنفٌ
  /// منتهٍ). لا يُستعمل للزينة: لونٌ على كلّ بطاقة لا يدلّ على شيء.
  final Color? accent;

  final VoidCallback? onTap;

  @override
  State<ReportCard> createState() => _ReportCardState();
}

/// وسمٌ صغير ملوّن في ترويسة البطاقة.
class ReportCardBadge {
  const ReportCardBadge(this.label, {this.color});

  final String label;
  final Color? color;
}

class _ReportCardState extends State<ReportCard> {
  bool _open = false;

  /// التفصيلُ المبنيّ مرّةً — إعادةُ بنائه عند كلّ طيٍّ وفتح عملٌ مكرَّر بلا
  /// مقابل، والبطاقةُ لا تتغيّر بياناتُها وهي معروضة.
  Widget? _expanded;

  @override
  void didUpdateWidget(ReportCard old) {
    super.didUpdateWidget(old);
    // بياناتٌ جديدة (فترةٌ أخرى، تحديث) ⇒ التفصيلُ المحفوظ لم يعد لها.
    if (old.expandedBuilder != widget.expandedBuilder) _expanded = null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;
    final canExpand = widget.expandedBuilder != null;

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // الحافةُ الملوّنة تعلو البطاقة كلَّها، فتُرى والقائمةُ تُمرَّر سريعاً.
          if (widget.accent != null)
            Container(height: 3, color: widget.accent),
          InkWell(
            onTap: widget.onTap ?? (canExpand ? _toggle : null),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _header(theme, semantic),
                  if (widget.metrics.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    _MetricsGrid(metrics: widget.metrics),
                  ],
                ],
              ),
            ),
          ),
          if (canExpand || widget.actions.isNotEmpty)
            _footer(theme, semantic, canExpand: canExpand),
          if (_open && _expanded != null)
            Container(
              width: double.infinity,
              color: semantic.card,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: _expanded,
            ),
        ],
      ),
    );
  }

  Widget _header(ThemeData theme, AppSemanticColors semantic) {
    final badge = widget.badge;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(widget.icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    _Badge(badge: badge),
                  ],
                ],
              ),
              if (widget.subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    widget.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: semantic.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (widget.trailing != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
            child: Text(
              widget.trailing!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: semantic.textSecondary,
              ),
            ),
          ),
      ],
    );
  }

  Widget _footer(
    ThemeData theme,
    AppSemanticColors semantic, {
    required bool canExpand,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: semantic.border)),
      ),
      padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
      child: Row(
        children: [
          for (final a in widget.actions)
            IconButton(
              icon: Icon(a.icon, size: 18),
              tooltip: a.tooltip,
              visualDensity: VisualDensity.compact,
              onPressed: a.onPressed,
            ),
          const Spacer(),
          if (canExpand)
            TextButton.icon(
              onPressed: _toggle,
              icon: Icon(
                _open ? Icons.expand_less : Icons.expand_more,
                size: 18,
              ),
              label: Text(widget.expandLabel ?? 'التفاصيل'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                textStyle: theme.textTheme.labelMedium,
              ),
            ),
        ],
      ),
    );
  }

  void _toggle() {
    setState(() {
      _open = !_open;
      _expanded ??= _open ? widget.expandedBuilder!(context) : null;
    });
  }
}

/// شبكةُ الأرقام: أعمدةٌ متساوية تلتفّ على النوافذ الضيّقة بدل أن تنضغط
/// أرقامُها إلى نقاطٍ لا تُقرأ.
class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({required this.metrics});

  final List<ReportMetric> metrics;

  /// أقلُّ عرضٍ يَسَع رقمَ مالٍ بفاصلةٍ وكسر. دونه يُقسم السطرُ إلى عمودين.
  static const double _minCell = 120;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final perRow = (c.maxWidth / _minCell).floor().clamp(2, metrics.length);
        final rows = <List<ReportMetric>>[];
        for (var i = 0; i < metrics.length; i += perRow) {
          rows.add(
            metrics.sublist(
              i,
              i + perRow > metrics.length ? metrics.length : i + perRow,
            ),
          );
        }
        return Column(
          children: [
            for (final row in rows)
              Padding(
                padding: EdgeInsets.only(
                  bottom: row == rows.last ? 0 : AppSpacing.sm,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final m in row)
                      Expanded(child: _MetricCell(metric: m)),
                    // صفٌّ أخيرُ ناقص: تُملأ فراغاتُه كي تبقى الأعمدةُ محاذيةً
                    // لما فوقها، لا متمدّدةً على عرضها.
                    for (var i = row.length; i < perRow; i++)
                      const Expanded(child: SizedBox.shrink()),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({required this.metric});

  final ReportMetric metric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = metric.strong
        ? theme.textTheme.titleSmall
        : theme.textTheme.bodyMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          metric.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: context.semantic.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        // **المحاذاةُ خارج الاتّجاه، والاتّجاهُ على النصّ وحده.** الرقمُ يُكتب
        // LTR (إشارةُ السالب وفاصلةُ الآلاف تقعان في موضعٍ مضلِّل بغيره)، لكنّ
        // `Align` داخل ذلك الاتّجاه كان يفهم «البداية» يساراً — فتنزاح القيمةُ
        // عن تسميتها وتُقرأ تحت عمودٍ ليس عمودَها.
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                metric.value,
                maxLines: 1,
                style: style?.copyWith(
                  color: metric.color,
                  fontWeight: metric.strong ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.badge});

  final ReportCardBadge badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = badge.color ?? theme.colorScheme.secondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        badge.label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
