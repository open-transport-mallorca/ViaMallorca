import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:via_mallorca/components/warnings_summary_chip.dart';
import 'package:via_mallorca/components/app_bar.dart';
import 'package:via_mallorca/components/bottom_sheets/emt_stop/emt_departure_card.dart';
import 'package:via_mallorca/screens/emt_line_details/emt_line_details_view.dart';
import 'package:via_mallorca/components/bottom_sheets/emt_stop/emt_stop_viewmodel.dart';
import 'package:via_mallorca/components/map/station_map_preview.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/providers/favorites_provider.dart';
import 'package:via_mallorca/providers/map_provider.dart';
import 'package:via_mallorca/providers/navigation_provider.dart';

class EmtStopDetailsScreen extends StatefulWidget {
  const EmtStopDetailsScreen({super.key, required this.stop});

  final EmtStop stop;

  @override
  State<EmtStopDetailsScreen> createState() => _EmtStopDetailsScreenState();
}

class _EmtStopDetailsScreenState extends State<EmtStopDetailsScreen> {
  late final EmtStopViewModel _viewModel = EmtStopViewModel(widget.stop)
    ..initialize();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _scheduleNextDepartureUpdate();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _viewModel.dispose();
    super.dispose();
  }

  void _scheduleNextDepartureUpdate() {
    _timer?.cancel();
    final now = DateTime.now();
    final nextMinute =
        DateTime(now.year, now.month, now.day, now.hour, now.minute + 1);
    _timer = Timer(nextMinute.difference(now), () async {
      if (!mounted) return;
      await _viewModel.fetchDepartures();
      _scheduleNextDepartureUpdate();
    });
  }

  @override
  Widget build(BuildContext context) {
    final stop = widget.stop;
    final key = EmtPalmaStop(stop).key;
    return ChangeNotifierProvider.value(
      value: _viewModel,
      child: Consumer2<EmtStopViewModel, FavoritesProvider>(
        builder: (context, viewModel, favorites, _) {
          final isFavorite = favorites.isFavoriteStation(key);
          return Scaffold(
            appBar: ViaAppBar(
              title: stop.name,
              actions: [
                IconButton(
                  icon: Icon(isFavorite ? Icons.star : Icons.star_outline),
                  onPressed: () => isFavorite
                      ? favorites.removeFavoriteStation(key)
                      : favorites.addFavoriteStation(key),
                ),
              ],
            ),
            body: SafeArea(
              child: RefreshIndicator(
                onRefresh: viewModel.fetchDepartures,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    _Header(stop: stop),
                    StationMapPreview(
                      stop: EmtPalmaStop(stop),
                      onTap: () => _viewOnMap(context),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _viewOnMap(context),
                              icon: const Icon(Icons.map_outlined),
                              label:
                                  Text(AppLocalizations.of(context)!.viewOnMap),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: () => launchUrl(Uri(
                                scheme: "geo",
                                path: "${stop.lat},${stop.long}",
                                query: "q=${stop.lat},${stop.long}",
                              )),
                              icon: const Icon(Icons.directions),
                              label: Text(
                                  AppLocalizations.of(context)!.openInMaps),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _Section(
                      title: AppLocalizations.of(context)!.linesServingStop,
                      icon: Icons.linear_scale_sharp,
                      child: _Lines(viewModel: viewModel),
                    ),
                    _Departures(viewModel: viewModel),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _viewOnMap(BuildContext context) {
    final mapProvider = Provider.of<MapProvider>(context, listen: false);
    final navProvider = Provider.of<NavigationProvider>(context, listen: false);
    Navigator.of(context).popUntil((route) => route.isFirst);
    navProvider.setIndex(1);
    mapProvider.updateLocation(LatLng(widget.stop.lat, widget.stop.long), 18);
  }
}

/// The TIB details header, in EMT's colour.
class _Header extends StatelessWidget {
  const _Header({required this.stop});

  final EmtStop stop;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.tertiary.withValues(alpha: 0.18),
            scheme.tertiary.withValues(alpha: 0.03),
          ],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: scheme.tertiaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.directions_bus,
                color: scheme.onTertiaryContainer, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stop.name,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  'EMT · ${stop.id}',
                  style:
                      TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Lines extends StatelessWidget {
  const _Lines({required this.viewModel});

  final EmtStopViewModel viewModel;

  @override
  Widget build(BuildContext context) {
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
}

class _Departures extends StatelessWidget {
  const _Departures({required this.viewModel});

  final EmtStopViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final departures = viewModel.departures;

    if (viewModel.hasError || (departures != null && departures.isEmpty)) {
      return _Section(
        title: l10n.departures,
        icon: Icons.schedule,
        child: Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: ListTile(
            title: Text(l10n.info),
            subtitle: Text(
              l10n.noDepartures,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
      );
    }

    final colors = viewModel.lineColors;
    return _Section(
      title: l10n.departures,
      icon: Icons.schedule,
      child: Skeletonizer(
        enabled: departures == null,
        child: Column(
          children: [
            WarningsSummaryChip(lineCodes: [
              for (final departure in departures ?? <EmtDeparture>[])
                'emt:${departure.lineCode}'
            ]),
            if (departures == null)
              for (var i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    child: const ListTile(
                      leading: Icon(Icons.directions_bus),
                      title: Text('Line - Destination'),
                      subtitle: Text('Arriving in 0 minutes'),
                    ),
                  ),
                )
            else
              for (final departure in departures)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: EmtDepartureCard(
                    departure: departure,
                    lineColor: colors[departure.lineCode],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(
      {required this.title, required this.icon, required this.child});

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon,
                  size: 20, color: Theme.of(context).colorScheme.tertiary),
              const SizedBox(width: 8),
              Text(
                title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
