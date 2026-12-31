import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saydaliati/core/constants/app_strings.dart';
import 'package:saydaliati/core/theme/app_semantic_colors.dart';
import 'package:saydaliati/core/theme/app_spacing.dart';
import 'package:saydaliati/core/utils/app_date.dart';
import 'package:saydaliati/features/event_log/event_log.dart';
import 'package:saydaliati/features/event_log/event_log_providers.dart';
import 'package:saydaliati/features/event_log/presentation/event_details_dialog.dart';
import 'package:saydaliati/features/reports/domain/report_period.dart';
import 'package:saydaliati/features/subscription/plan_access.dart';
import 'package:saydaliati/features/subscription/presentation/plan_notice.dart';
import 'package:saydaliati/features/users/domain/entities/staff_user.dart';
import 'package:saydaliati/features/users/user_providers.dart';
import 'package:saydaliati/shared/widgets/buttons/app_refresh_button.dart';
import 'package:saydaliati/shared/widgets/buttons/app_segmented_pill.dart';
import 'package:saydaliati/shared/widgets/filters/filter_side_sheet.dart';
import 'package:saydaliati/shared/widgets/filters/period_filter_list.dart';
import 'package:saydaliati/shared/widgets/grids/app_grid.dart';
import 'package:saydaliati/shared/widgets/inputs/app_dropdown.dart';
import 'package:saydaliati/shared/widgets/online_only_view.dart';
import 'package:saydaliati/shared/widgets/states/app_states.dart';
import 'package:trina_grid/trina_grid.dart';

/// سجل الأحداث — مَن أضاف وعدّل وحذف، الأحدثُ أولاً. للقراءة فقط.
class EventLogPage extends ConsumerStatefulWidget {
  const EventLogPage({super.key});

  @override
  ConsumerState<EventLogPage> createState() => _EventLogPageState();
}

class _EventLogPageState extends ConsumerState<EventLogPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  EventAction? _action;
  String? _userId;
  ReportPeriod? _period;
  int _page = 1;

  EventLogRequest get _request => (
        filter: EventLogFilter(
          action: _action,
          userId: _userId,
          fromIso: _period?.startUtcIso,
          toIso: _period?.endUtcIso,
        ),
        page: _page,
      );

  bool get _hasPanelFilters => _userId != null || _period != null;

  /// كلُّ تغييرٍ في الفلتر يعيد إلى الصفحة الأولى.
  void _filter(VoidCallback change) => setState(() {
        change();
        _page = 1;
      });

  void _clear() => _filter(() {
        _userId = null;
        _period = null;
      });

  @override
  Widget build(BuildContext context) {
    if (ref.watch(planAccessProvider).denies(PlanKeys.eventLog)) {
      return Scaffold(
        appBar: AppBar(title: const Text(AppStrings.eventLog)),
        body: const PlanNoticeView(featureKey: PlanKeys.eventLog),
      );
    }

    final users = ref.watch(staffUsersProvider).value ?? const <StaffUser>[];

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        title: const Text(AppStrings.eventLog),
        actions: [
          Center(
            child: AppSegmentedPill<EventAction?>.labels(
              dense: true,
              height: 40,
              selected: _action,
              options: [
                (null, AppStrings.all),
                for (final a in EventAction.values) (a, a.label),
              ],
              onChanged: (a) => _filter(() => _action = a),
            ),
          ),
          AppRefreshButton(
            onRefresh: () => ref.refresh(eventLogPageProvider(_request).future),
          ),
          IconButton(
            tooltip: AppStrings.filters,
            onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
            icon: Badge(
              isLabelVisible: _hasPanelFilters,
              child: const Icon(Icons.filter_list),
            ),
          ),
        ],
      ),
      endDrawer: FilterSideSheet(
        onClear: _hasPanelFilters ? _clear : null,
        children: [
          AppDropdown<String?>(
            label: AppStrings.eventUser,
            value: _userId,
            items: [
              const AppDropdownItem<String?>(
                  value: null, label: AppStrings.allUsers),
              for (final u in users)
                AppDropdownItem<String?>(value: u.id, label: u.userName),
            ],
            onChanged: (v) => _filter(() => _userId = v),
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          Text(AppStrings.period,
              style: Theme.of(context).textTheme.labelLarge),
          PeriodFilterList(
            period: _period,
            onChanged: (p) => _filter(() => _period = p),
          ),
        ],
      ),
      body: OnlineOnlyView(
        onReconnect: () => ref.invalidate(eventLogPageProvider(_request)),
        child: ref.watch(eventLogPageProvider(_request)).when(
              loading: () => const LoadingState(),
              error: (e, _) => ErrorState.fromError(e,
                  onRetry: () =>
                      ref.invalidate(eventLogPageProvider(_request))),
              data: _content,
            ),
      ),
    );
  }

  Widget _content(EventLogPageData data) {
    if (data.items.isEmpty && _page == 1) {
      return EmptyState(
        icon: Icons.history,
        message: _action != null || _hasPanelFilters
            ? AppStrings.eventLogNoMatch
            : AppStrings.eventLogEmpty,
      );
    }
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          Expanded(child: _EventGrid(items: data.items)),
          if (_page > 1 || data.hasMore)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed:
                        _page > 1 ? () => setState(() => _page--) : null,
                    child: const Text(AppStrings.eventNewer),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    child: Text(AppStrings.eventPage(_page)),
                  ),
                  TextButton(
                    onPressed:
                        data.hasMore ? () => setState(() => _page++) : null,
                    child: const Text(AppStrings.eventOlder),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _EventGrid extends StatelessWidget {
  const _EventGrid({required this.items});

  final List<EventLogEntry> items;

  static const _fTime = 'time';
  static const _fUser = 'user';
  static const _fAction = 'action';
  static const _fTitle = 'title';
  static const _fId = 'id';

  @override
  Widget build(BuildContext context) {
    final byId = {for (final e in items) e.id: e};
    return AppGrid(
      // الشبكةُ تأخذ صفوفَها عند الإنشاء: قائمةٌ جديدة = شبكةٌ جديدة.
      key: ObjectKey(items),
      searchHint: AppStrings.eventSearchHint,
      columns: [
        appGridTextColumn(AppStrings.eventTime, _fTime,
            width: 150, textAlign: TrinaColumnTextAlign.center),
        appGridTextColumn(AppStrings.eventUser, _fUser, width: 170),
        appGridTextColumn(AppStrings.eventAction, _fAction, width: 110,
            renderer: (ctx) {
          final entry = byId[ctx.row.cells[_fId]?.value];
          if (entry == null) return const SizedBox.shrink();
          final color = _colorOf(context, entry.action);
          return Row(
            children: [
              Icon(_iconOf(entry.action), size: 15, color: color),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  entry.action.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          );
        }),
        appGridTextColumn(AppStrings.eventDescription, _fTitle,
            width: 420, flexible: true),
        appGridTextColumn('', _fId, hide: true),
      ],
      rows: [
        for (final e in items)
          TrinaRow(cells: {
            _fTime: TrinaCell(value: AppDate.ymdHm(e.occurredOn)),
            _fUser: TrinaCell(value: e.userName),
            _fAction: TrinaCell(value: e.action.label),
            _fTitle: TrinaCell(value: e.title),
            _fId: TrinaCell(value: e.id),
          }),
      ],
      onRowDoubleTap: (event) {
        final entry = byId[event.row.cells[_fId]?.value];
        if (entry != null) showEventDetails(context, entry);
      },
    );
  }

  static IconData _iconOf(EventAction action) => switch (action) {
        EventAction.add => Icons.add_circle_outline,
        EventAction.update => Icons.edit_outlined,
        EventAction.delete => Icons.delete_outline,
      };

  static Color _colorOf(BuildContext context, EventAction action) =>
      switch (action) {
        EventAction.add => context.semantic.success,
        EventAction.update => context.semantic.info,
        EventAction.delete => Theme.of(context).colorScheme.error,
      };
}
