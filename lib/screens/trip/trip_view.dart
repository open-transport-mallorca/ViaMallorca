import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:provider/provider.dart';
import 'package:via_mallorca/components/app_bar.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/screens/stop_details.dart';
import 'trip_viewmodel.dart';

/// Every stop of the trip behind [departure], with its times.
class TripScreen extends StatelessWidget {
  const TripScreen({super.key, required this.departure, required this.station});

  final Departure departure;
  final Station station;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => TripViewModel(departure, station),
      child: Consumer<TripViewModel>(
        builder: (context, viewModel, _) {
          return Scaffold(
            appBar: ViaAppBar(
              title: [
                departure.lineCode,
                if (departure.destination case final destination?) destination,
              ].join(' · '),
              actions: const [],
            ),
            body: SafeArea(child: _body(context, viewModel)),
          );
        },
      ),
    );
  }

  Widget _body(BuildContext context, TripViewModel viewModel) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final stops = viewModel.trip?.stops;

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
              onPressed: viewModel.load,
              icon: const Icon(Icons.refresh),
              label: Text(MaterialLocalizations.of(context)
                  .refreshIndicatorSemanticLabel),
            ),
          ],
        ),
      );
    }
    if (stops == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final color = viewModel.lineColor ?? theme.colorScheme.primary;
    final boarding = viewModel.boardingIndex;
    final now = DateTime.now();
    final day = departure.scheduledArrival;
    final isToday =
        day.year == now.year && day.month == now.month && day.day == now.day;

    final boardingKey = GlobalKey();
    return _StopList(
      boardingKey: boardingKey,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(departure.name, style: theme.textTheme.titleMedium),
              if (!isToday)
                Text(
                  DateFormat.MMMMEEEEd(
                          Localizations.localeOf(context).toString())
                      .format(day),
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
            ],
          ),
        ),
        for (final (i, stop) in stops.indexed)
          _TripStopRow(
            key: i == boarding ? boardingKey : null,
            stop: stop,
            color: color,
            isFirst: i == 0,
            isLast: i == stops.length - 1,
            isBoarding: i == boarding,
            // Where the bus has been before reaching the user.
            isDimmed: boarding != null && i < boarding,
            onTap: switch (viewModel.stations[stop.stopCode]) {
              final station? => () =>
                  openStopDetails(context, TibStop(station)),
              null => null,
            },
          ),
      ],
    );
  }
}

/// Scrolls to the boarding stop once shown, as it can be far down the trip.
class _StopList extends StatefulWidget {
  const _StopList({required this.boardingKey, required this.children});

  final GlobalKey boardingKey;
  final List<Widget> children;

  @override
  State<_StopList> createState() => _StopListState();
}

class _StopListState extends State<_StopList> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = widget.boardingKey.currentContext;
      if (context != null) Scrollable.ensureVisible(context, alignment: 0.3);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: widget.children,
      ),
    );
  }
}

class _TripStopRow extends StatelessWidget {
  const _TripStopRow({
    super.key,
    required this.stop,
    required this.color,
    required this.isFirst,
    required this.isLast,
    required this.isBoarding,
    required this.isDimmed,
    required this.onTap,
  });

  final TripStop stop;
  final Color color;
  final bool isFirst;
  final bool isLast;
  final bool isBoarding;
  final bool isDimmed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final lineColor = isDimmed ? color.withValues(alpha: 0.35) : color;
    final textColor = isDimmed ? scheme.onSurfaceVariant : scheme.onSurface;
    final isEnd = isFirst || isLast || isBoarding;

    return Material(
      color: isBoarding ? scheme.primaryContainer : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            children: [
              SizedBox(
                width: 64,
                child: Text(
                  DateFormat.Hm().format(stop.time),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: isBoarding ? FontWeight.bold : null,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 16,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Column(
                      children: [
                        Expanded(
                          child: Container(
                              width: 3,
                              color: isFirst ? Colors.transparent : lineColor),
                        ),
                        Expanded(
                          child: Container(
                              width: 3,
                              color: isLast ? Colors.transparent : lineColor),
                        ),
                      ],
                    ),
                    Container(
                      width: isEnd ? 14 : 10,
                      height: isEnd ? 14 : 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isEnd ? lineColor : scheme.surface,
                        border: Border.all(color: lineColor, width: 2),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stop.name,
                        style: TextStyle(
                          color: isBoarding
                              ? scheme.onPrimaryContainer
                              : textColor,
                          fontWeight: isEnd ? FontWeight.bold : null,
                        ),
                      ),
                      if (isBoarding)
                        Text(
                          l10n.youBoardHere,
                          style: TextStyle(
                              fontSize: 12, color: scheme.onPrimaryContainer),
                        )
                      else if (stop.town case final town?)
                        Text(
                          town,
                          style: TextStyle(
                              fontSize: 12, color: scheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ),
              if (stop.onDemand)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Tooltip(
                    message: l10n.onDemand,
                    child: Icon(Icons.pan_tool_outlined,
                        size: 16, color: scheme.onSurfaceVariant),
                  ),
                )
              else
                const SizedBox(width: 16),
            ],
          ),
        ),
      ),
    );
  }
}
