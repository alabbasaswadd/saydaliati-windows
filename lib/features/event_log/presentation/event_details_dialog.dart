import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/event_log/event_log.dart';
import 'package:saydaliati/features/event_log/event_log_providers.dart';
import 'package:saydaliati/shared/widgets/dialogs/adaptive_modal.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';

Future<void> showEventDetails(BuildContext context, EventLogEntry entry) =>
    showAdaptiveModal<void>(
      context,
      maxWidth: 620,
      builder: (_) => _EventDetails(entry: entry),
    );

class _EventDetails extends ConsumerWidget {
  const _EventDetails({required this.entry});

  final EventLogEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.title, style: theme.textTheme.titleLarge),
                    Text(
                      '${entry.userName} · ${AppDate.ymdHm(entry.occurredOn)}',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: context.semantic.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Flexible(
            child: SingleChildScrollView(
              child: ref.watch(eventLogDetailsProvider(entry.id)).when(
                    data: (d) => EventChangesView(details: d),
                    loading: () => const Padding(
                      padding: EdgeInsets.all(AppSpacing.xl),
                      child: LoadingState(),
                    ),
                    error: (e, _) => ErrorState.fromError(e,
                        onRetry: () =>
                            ref.invalidate(eventLogDetailsProvider(entry.id))),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// القيمُ التي تغيّرت في الحدث، مجموعةً تحت كل سجلٍّ تأثّر به.
class EventChangesView extends StatelessWidget {
  const EventChangesView({required this.details, super.key});

  final EventLogDetails details;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: context.semantic.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (details.changes.isEmpty)
          Text(AppStrings.eventNoDetails, style: muted),
        for (final change in details.changes) _ChangeCard(change: change),
        if (details.omittedChanges > 0)
          Text(AppStrings.eventMoreChanges(details.omittedChanges),
              style: muted),
      ],
    );
  }
}

class _ChangeCard extends StatelessWidget {
  const _ChangeCard({required this.change});

  final EventLogChange change;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.semantic;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: s.card,
        border: Border.all(color: s.border),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(change.title, style: theme.textTheme.titleSmall),
          for (final f in change.fields)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      f.label,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: s.textSecondary),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(flex: 3, child: _value(context, f)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _value(BuildContext context, EventLogField f) {
    final style = Theme.of(context).textTheme.bodyMedium;
    if (change.action != EventAction.update) {
      return Text(
        eventValueText(
            change.action == EventAction.delete ? f.oldValue : f.newValue),
        style: style,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${AppStrings.eventBefore}: ${eventValueText(f.oldValue)}',
          style: style?.copyWith(color: context.semantic.textSecondary),
        ),
        Text(
          '${AppStrings.eventAfter}: ${eventValueText(f.newValue)}',
          style: style?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
