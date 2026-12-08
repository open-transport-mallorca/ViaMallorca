import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:via_mallorca/components/warnings_summary_chip.dart';
import 'package:via_mallorca/components/bottom_sheets/emt_stop/emt_departure_card.dart';
import 'package:via_mallorca/screens/emt_line_details/emt_line_details_view.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/providers/favorites_provider.dart';
import 'emt_stop_viewmodel.dart';

class EmtStopSheet extends StatefulWidget {
  final EmtStop stop;

  const EmtStopSheet({super.key, required this.stop});

  @override
  State<EmtStopSheet> createState() => _EmtStopSheetState();
}

class _EmtStopSheetState extends State<EmtStopSheet> {
  Timer? _timer;
  late final EmtStopViewModel _viewModel = EmtStopViewModel(widget.stop)
    ..initialize();

  @override
  void initState() {
    super.initState();
    _scheduleNextUpdate();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _viewModel.dispose();
    super.dispose();
  }

  void _scheduleNextUpdate() {
    _timer?.cancel();
    final now = DateTime.now();
    final nextMinute =
        DateTime(now.year, now.month, now.day, now.hour, now.minute + 1);
    _timer = Timer(nextMinute.difference(now), () async {
      if (!mounted) return;
      await _viewModel.fetchDepartures();
      _scheduleNextUpdate();
    });
  }

  @override
  Widget build(BuildContext context) {
    final key = EmtPalmaStop(widget.stop).key;
    return ChangeNotifierProvider.value(
      value: _viewModel,
      child: Consumer2<EmtStopViewModel, FavoritesProvider>(
        builder: (context, viewModel, favorites, _) {
          return Stack(
            children: [
              SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Column(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.directions),
                                onPressed: () => launchUrl(Uri(
                                  scheme: "geo",
                                  path:
                                      "${widget.stop.lat},${widget.stop.long}",
                                  query:
                                      "q=${widget.stop.lat},${widget.stop.long}",
                                )),
                              ),
                              IconButton(
                                icon: Icon(favorites.isFavoriteStation(key)
                                    ? Icons.star
                                    : Icons.star_outline),
                                onPressed: () =>
                                    favorites.isFavoriteStation(key)
                                        ? favorites.removeFavoriteStation(key)
                                        : favorites.addFavoriteStation(key),
                              ),
                            ],
                          ),
                          Expanded(
                            child: Text(
                              "${widget.stop.name} (${widget.stop.id})",
                              style: const TextStyle(fontSize: 24),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(width: 48),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _lines(viewModel),
                      const SizedBox(height: 16),
                      _departures(context, viewModel),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _lines(EmtStopViewModel viewModel) {
    final lines = viewModel.lines;
    return Skeletonizer(
      enabled: lines == null,
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final line in lines ?? <EmtLine>[])
            EmtLineBadge(
              code: line.code,
              color: Color(line.color),
              onTap: () => openEmtLineDetails(context, line),
            ),
          if (lines == null) const EmtLineBadge(code: '00'),
        ],
      ),
    );
  }

  Widget _departures(BuildContext context, EmtStopViewModel viewModel) {
    final l10n = AppLocalizations.of(context)!;
    final departures = viewModel.departures;

    if (viewModel.hasError || (departures != null && departures.isEmpty)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 32.0),
        child: Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(4.0),
            child: ListTile(
              title: Text(l10n.info, style: const TextStyle(fontSize: 24)),
              subtitle: Text(
                l10n.noDepartures,
                style: TextStyle(
                    fontSize: 16, color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        ),
      );
    }

    final colors = viewModel.lineColors;
    return RefreshIndicator(
      onRefresh: viewModel.fetchDepartures,
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            WarningsSummaryChip(lineCodes: [
              for (final departure in departures ?? <EmtDeparture>[])
                'emt:${departure.lineCode}'
            ]),
            Flexible(
              child: Skeletonizer(
                enabled: departures == null,
                child: ListView.separated(
                  shrinkWrap: true,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemCount: departures?.length ?? 5,
                  itemBuilder: (context, index) {
                    if (departures == null) {
                      return Card(
                        color:
                            Theme.of(context).colorScheme.surfaceContainerHigh,
                        child: Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: ListTile(
                            leading: const Icon(Icons.directions_bus),
                            title: Text(l10n.loading,
                                style: const TextStyle(fontSize: 20)),
                            subtitle: Text(l10n.pleaseWait,
                                style: const TextStyle(fontSize: 16)),
                          ),
                        ),
                      );
                    }
                    final departure = departures[index];
                    return EmtDepartureCard(
                      departure: departure,
                      lineColor: colors[departure.lineCode],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
