import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';

const _scanSteps = [
  (icon: Icons.point_of_sale_outlined, label: 'تحميل بيانات المبيعات'),
  (icon: Icons.inventory_2_outlined, label: 'تحليل المخزون'),
  (icon: Icons.event_busy_outlined, label: 'فحص تواريخ الصلاحية'),
  (icon: Icons.trending_up_outlined, label: 'حساب الأرباح والمؤشرات'),
  (icon: Icons.smart_toy_outlined, label: 'توليد التقرير بالذكاء الاصطناعي'),
];

enum _Phase { idle, scanning, comingSoon }

class AiReportPage extends ConsumerStatefulWidget {
  const AiReportPage({super.key});

  @override
  ConsumerState<AiReportPage> createState() => _AiReportPageState();
}

class _AiReportPageState extends ConsumerState<AiReportPage>
    with TickerProviderStateMixin {
  _Phase _phase = _Phase.idle;
  int _completedSteps = 0;

  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulseAnim;
  late final AnimationController _rotateCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.92, end: 1.08).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
    _rotateCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _rotateCtrl.dispose();
    super.dispose();
  }

  Future<void> _startScan() async {
    setState(() {
      _phase = _Phase.scanning;
      _completedSteps = 0;
    });
    _rotateCtrl.repeat();

    for (var i = 0; i < _scanSteps.length; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      setState(() => _completedSteps = i + 1);
    }

    _rotateCtrl.stop();
    if (mounted) setState(() => _phase = _Phase.comingSoon);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.smart_toy_outlined, size: 20),
            SizedBox(width: AppSpacing.sm),
            Text('تقرير AI'),
          ],
        ),
        actions: [
          if (_phase == _Phase.comingSoon)
            TextButton.icon(
              onPressed: _startScan,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('مسح جديد'),
            ),
        ],
      ),
      body: switch (_phase) {
        _Phase.idle => _buildIdle(),
        _Phase.scanning => _buildScanning(),
        _Phase.comingSoon => _buildComingSoon(),
      },
    );
  }

  Widget _buildIdle() {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ScaleTransition(
            scale: _pulseAnim,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.primaryContainer,
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withValues(alpha: 0.25),
                    blurRadius: 32,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: Icon(Icons.smart_toy,
                  color: theme.colorScheme.onPrimaryContainer, size: 56),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'تقرير الذكاء الاصطناعي',
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'يحلل بيانات الصيدلية ويقدم تقريراً شاملاً\nيشمل المبيعات والمخزون والتنبيهات والتوصيات',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxl),
          SizedBox(
            height: AppSizes.buttonHeight + 8,
            child: FilledButton.icon(
              onPressed: _startScan,
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
              ),
              icon: const Icon(Icons.smart_toy_outlined),
              label: const Text(
                'ابدأ تحليل الصيدلية',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          _buildFeatureChips(),
        ],
      ),
    );
  }

  Widget _buildFeatureChips() {
    final theme = Theme.of(context);
    final features = [
      (Icons.trending_up, 'أكثر الأدوية مبيعاً'),
      (Icons.trending_down, 'الأدوية الخاملة'),
      (Icons.warning_amber_outlined, 'تنبيهات الصلاحية'),
      (Icons.hourglass_bottom, 'توقع نفاذ المخزون'),
      (Icons.attach_money, 'المؤشرات المالية'),
      (Icons.tips_and_updates, 'توصيات ذكية'),
    ];
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      alignment: WrapAlignment.center,
      children: features
          .map((f) => Chip(
                avatar: Icon(f.$1, size: 14),
                label: Text(f.$2, style: theme.textTheme.labelSmall),
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ))
          .toList(),
    );
  }

  Widget _buildScanning() {
    final theme = Theme.of(context);
    final progress = _completedSteps / _scanSteps.length;

    return Center(
      child: SizedBox(
        width: 480,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: _rotateCtrl,
              builder: (_, child) => Transform.rotate(
                angle: _rotateCtrl.value * 2 * math.pi,
                child: child,
              ),
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).colorScheme.primaryContainer,
                ),
                child: Icon(Icons.smart_toy,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                    size: 40),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'جارٍ تحليل بيانات الصيدلية...',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpacing.lg),
            LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              borderRadius: AppRadius.brSm,
              backgroundColor:
                  theme.colorScheme.primary.withValues(alpha: 0.15),
            ),
            const SizedBox(height: AppSpacing.xl),
            ...List.generate(_scanSteps.length, (i) {
              final done = i < _completedSteps;
              final active = i == _completedSteps;
              final step = _scanSteps[i];
              return _StepRow(
                icon: step.icon,
                label: step.label,
                done: done,
                active: active,
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildComingSoon() {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.secondaryContainer,
            ),
            child: Icon(
              Icons.rocket_launch_outlined,
              size: 48,
              color: theme.colorScheme.onSecondaryContainer,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'هذه الميزة قريباً',
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'نعمل على تقرير الذكاء الاصطناعي الشامل\nسيكون متاحاً في تحديث قادم',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxl),
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _phase = _Phase.idle;
              _completedSteps = 0;
            }),
            icon: const Icon(Icons.arrow_back, size: 16),
            label: const Text('العودة'),
          ),
        ],
      ),
    );
  }
}

// ── Scan step row ─────────────────────────────────────────────────────────────

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.icon,
    required this.label,
    required this.done,
    required this.active,
  });

  final IconData icon;
  final String label;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = done
        ? Colors.green
        : active
            ? theme.colorScheme.primary
            : theme.colorScheme.outlineVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: done
                ? const Icon(Icons.check_circle,
                    color: Colors.green, size: 22, key: ValueKey('done'))
                : active
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        key: const ValueKey('active'),
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      )
                    : Icon(icon,
                        color: color,
                        size: 22,
                        key: const ValueKey('idle')),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: done
                  ? Colors.green
                  : active
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant,
              fontWeight: active ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          if (done)
            Padding(
              padding:
                  const EdgeInsetsDirectional.only(start: AppSpacing.sm),
              child: Text('✓',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: Colors.green)),
            ),
        ],
      ),
    );
  }
}
