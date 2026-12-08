import 'package:material_ui/material_ui.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:provider/provider.dart';
import 'package:via_mallorca/apis/warnings_api.dart';
import 'package:via_mallorca/components/app_bar.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'emt_timetable_viewmodel.dart';

class EmtTimetableScreen extends StatelessWidget {
  const EmtTimetableScreen({super.key, required this.line, this.subline});

  final EmtLine line;
  final EmtSubline? subline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ChangeNotifierProvider(
      create: (_) => EmtTimetableViewModel(line,
          language: WarningsApi.feedLanguage(Localizations.localeOf(context)),
          subline: subline),
      child: Consumer<EmtTimetableViewModel>(
        builder: (context, viewModel, _) {
          return Scaffold(
            appBar: ViaAppBar(
                title: '${l10n.timetable} · ${line.code}', actions: const []),
            body: SafeArea(child: _body(context, viewModel)),
          );
        },
      ),
    );
  }

  Widget _body(BuildContext context, EmtTimetableViewModel viewModel) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    if (viewModel.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 40, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text(l10n.error),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: viewModel.retry,
              icon: const Icon(Icons.refresh),
              label: Text(MaterialLocalizations.of(context)
                  .refreshIndicatorSemanticLabel),
            ),
          ],
        ),
      );
    }

    final timetables = viewModel.timetables;
    final timetable = viewModel.timetable;
    final direction = viewModel.direction;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (viewModel.sublines.length > 1)
          _Chips(
            children: [
              for (final subline in viewModel.sublines)
                ChoiceChip(
                  label: Text(subline.shortName),
                  selected: viewModel.selected == subline,
                  onSelected: (_) => viewModel.select(subline),
                ),
            ],
          ),
        if (timetables == null)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (timetable == null || direction == null)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(l10n.noTimetable, textAlign: TextAlign.center),
          )
        else ...[
          _Chips(
            children: [
              for (final option in timetables)
                ChoiceChip(
                  label: Text(option.days.name),
                  selected: option == timetable,
                  onSelected: (_) => viewModel.selectTimetable(option),
                ),
            ],
          ),
          if (viewModel.directions.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SegmentedButton<Way>(
                showSelectedIcon: false,
                segments: [
                  for (final option in viewModel.directions)
                    ButtonSegment(
                      value: option.direction,
                      label: Text(
                        viewModel.headsigns[option.routeId] ??
                            (option.direction == Way.way
                                ? l10n.outbound
                                : l10n.inbound),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                selected: {direction.direction},
                onSelectionChanged: (ways) => viewModel.setWay(ways.first),
              ),
            ),
          if (timetable.morningInterval case final interval?)
            Text(l10n.morningInterval(interval.inMinutes)),
          if (timetable.afternoonInterval case final interval?)
            Text(l10n.afternoonInterval(interval.inMinutes)),
          if (direction.comment case final comment? when comment.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(comment,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ),
          const SizedBox(height: 8),
          for (final runs in direction.runs)
            _RunsCard(
              runs: runs,
              stopNames: viewModel.stopNames,
              isToday: viewModel.isToday,
            ),
        ],
      ],
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(spacing: 8, runSpacing: 8, children: children),
    );
  }
}

class _RunsCard extends StatelessWidget {
  const _RunsCard(
      {required this.runs, required this.stopNames, required this.isToday});

  final EmtTimetableRuns runs;
  final Map<int, String> stopNames;
  final bool isToday;

  static String _time(Duration departure) {
    String two(int n) => '$n'.padLeft(2, '0');
    return '${two(departure.inHours % 24)}:${two(departure.inMinutes % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final sinceMidnight = Duration(hours: now.hour, minutes: now.minute);
    final next = isToday
        ? runs.departures.where((d) => d >= sinceMidnight).firstOrNull
        : null;
    final from = stopNames[runs.fromStopId] ?? '${runs.fromStopId}';
    final to = stopNames[runs.toStopId] ?? '${runs.toStopId}';

    return Card(
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$from → $to',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final departure in runs.departures)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: departure == next
                          ? scheme.tertiaryContainer
                          : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _time(departure),
                      style: TextStyle(
                        fontFeatures: const [FontFeature.tabularFigures()],
                        fontWeight: departure == next
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: departure == next
                            ? scheme.onTertiaryContainer
                            : isToday && departure < sinceMidnight
                                ? scheme.onSurfaceVariant.withValues(alpha: 0.5)
                                : scheme.onSurface,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
