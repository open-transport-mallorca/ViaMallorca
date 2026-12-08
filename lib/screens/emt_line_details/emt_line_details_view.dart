import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:via_mallorca/components/app_bar.dart';
import 'package:via_mallorca/components/map/map_preview.dart';
import 'package:via_mallorca/components/map/route_map_preview.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'package:via_mallorca/models/emt_line_key.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/providers/favorites_provider.dart';
import 'package:via_mallorca/providers/map_provider.dart';
import 'package:via_mallorca/providers/navigation_provider.dart';
import 'package:via_mallorca/screens/emt_timetable/emt_timetable_view.dart';
import 'package:via_mallorca/screens/stop_details.dart';
import 'package:via_mallorca/utils/adapt_color.dart';
import 'emt_line_details_viewmodel.dart';

class EmtLineDetailsScreen extends StatelessWidget {
  const EmtLineDetailsScreen({super.key, required this.line});

  final EmtLine line;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => EmtLineDetailsViewModel(line),
      child: Consumer2<EmtLineDetailsViewModel, FavoritesProvider>(
        builder: (context, viewModel, favorites, _) {
          final isFavorite = favorites.isFavoriteRoute(line.key);
          final directions = viewModel.directions;
          final preview = directions?.firstOrNull;
          return Scaffold(
            appBar: ViaAppBar(
              title: line.code,
              actions: [
                IconButton(
                  icon: Icon(isFavorite ? Icons.star : Icons.star_outline),
                  onPressed: () => isFavorite
                      ? favorites.removeFavoriteRoute(line.key)
                      : favorites.addFavoriteRoute(line.key),
                ),
              ],
            ),
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _Header(line: line),
                  if (viewModel.hasError)
                    _ErrorRetry(onRetry: viewModel.retry)
                  else ...[
                    if (preview == null)
                      const MapPreviewPlaceholder()
                    else
                      RouteMapPreview(
                        points: preview.path,
                        stops: [
                          for (final stop in preview.stops)
                            LatLng(stop.lat, stop.long)
                        ],
                        color: Color(line.color),
                        onTap: () => _openOnMap(context, viewModel),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: viewModel.selected == null
                                  ? null
                                  : () => _openOnMap(context, viewModel),
                              icon: const Icon(Icons.map_outlined),
                              label:
                                  Text(AppLocalizations.of(context)!.viewOnMap),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => EmtTimetableScreen(
                                      line: line, subline: viewModel.selected),
                                ),
                              ),
                              icon:
                                  const Icon(Icons.access_time_filled_rounded),
                              label:
                                  Text(AppLocalizations.of(context)!.timetable),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _Directions(viewModel: viewModel),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

void _openOnMap(BuildContext context, EmtLineDetailsViewModel viewModel,
    {Way? initialWay}) {
  Provider.of<NavigationProvider>(context, listen: false).setIndex(1);
  Provider.of<MapProvider>(context, listen: false).viewEmtLine(
      viewModel.line, viewModel.selected!, context,
      initialWay: initialWay);
}

class _Header extends StatelessWidget {
  const _Header({required this.line});

  final EmtLine line;

  @override
  Widget build(BuildContext context) {
    final accent = Color(line.color);
    final onAccent =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
            ? Colors.white
            : Colors.black;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.22),
            accent.withValues(alpha: 0.04),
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
              color: accent,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.4),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(Icons.directions_bus, color: onAccent, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.code,
                  style: const TextStyle(
                      fontSize: 26, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  line.name,
                  style: TextStyle(
                    fontSize: 15,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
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

class _Directions extends StatelessWidget {
  const _Directions({required this.viewModel});

  final EmtLineDetailsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final directions = viewModel.directions;
    final cardColor = Theme.of(context).colorScheme.surfaceContainerHigh;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.alt_route,
                  size: 20, color: Theme.of(context).colorScheme.tertiary),
              const SizedBox(width: 8),
              Text(
                l10n.directions,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // A line's sublines are its variants, e.g. a shortened one.
          if (viewModel.sublines.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final subline in viewModel.sublines)
                    ChoiceChip(
                      label: Text(subline.shortName),
                      selected: viewModel.selected == subline,
                      onSelected: (_) => viewModel.select(subline),
                    ),
                ],
              ),
            ),
          if (directions == null)
            Skeletonizer(
              child: Column(
                children: [
                  for (var i = 0; i < 2; i++)
                    Card(
                      color: cardColor,
                      child: const ListTile(
                        leading: Icon(Icons.arrow_forward),
                        title: Text('Direction placeholder name'),
                        subtitle: Text('00 stops'),
                      ),
                    ),
                ],
              ),
            )
          else
            for (final direction in directions)
              _DirectionTile(
                viewModel: viewModel,
                direction: direction,
                // A single direction is a loop.
                isLoop: directions.length == 1,
              ),
        ],
      ),
    );
  }
}

class _DirectionTile extends StatelessWidget {
  const _DirectionTile(
      {required this.viewModel, required this.direction, required this.isLoop});

  final EmtLineDetailsViewModel viewModel;
  final EmtDirection direction;
  final bool isLoop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final way = direction.route.direction;
    final lineColour = adaptColor(Color(viewModel.line.color))[
        Theme.of(context).colorScheme.brightness == Brightness.light ? 0 : 1];

    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        leading: Icon(isLoop
            ? Icons.loop
            : way == Way.way
                ? Icons.arrow_forward
                : Icons.arrow_back),
        title: Text(direction.route.headsign),
        subtitle: Text(l10n.stopCount(direction.stops.length)),
        trailing: isLoop
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(way == Way.way ? l10n.outbound : l10n.inbound,
                      style: Theme.of(context).textTheme.labelMedium),
                  const Icon(Icons.expand_more),
                ],
              ),
        children: [
          for (final (index, stop) in direction.stops.indexed)
            _StopRow(
              stop: stop,
              color: lineColour,
              isFirst: index == 0,
              isLast: index == direction.stops.length - 1,
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.map_outlined),
                label: Text(l10n.viewOnMap),
                onPressed: () =>
                    _openOnMap(context, viewModel, initialWay: way),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A stop on a direction's line, joined to its neighbours.
class _StopRow extends StatelessWidget {
  const _StopRow(
      {required this.stop,
      required this.color,
      required this.isFirst,
      required this.isLast});

  final EmtStop stop;
  final Color color;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isEnd = isFirst || isLast;
    return InkWell(
      onTap: () => openStopDetails(context, EmtPalmaStop(stop)),
      child: IntrinsicHeight(
        child: Row(
          children: [
            const SizedBox(width: 24),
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
                            color: isFirst ? Colors.transparent : color),
                      ),
                      Expanded(
                        child: Container(
                            width: 3,
                            color: isLast ? Colors.transparent : color),
                      ),
                    ],
                  ),
                  Container(
                    width: isEnd ? 14 : 10,
                    height: isEnd ? 14 : 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isEnd ? color : scheme.surface,
                      border: Border.all(color: color, width: 2),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  stop.name,
                  style: TextStyle(
                      fontWeight: isEnd ? FontWeight.bold : FontWeight.normal),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                '${stop.id}',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorRetry extends StatelessWidget {
  const _ErrorRetry({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        children: [
          Icon(Icons.error_outline,
              size: 40, color: Theme.of(context).colorScheme.error),
          const SizedBox(height: 12),
          Text(AppLocalizations.of(context)!.error),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(MaterialLocalizations.of(context)
                .refreshIndicatorSemanticLabel),
          ),
        ],
      ),
    );
  }
}

void openEmtLineDetails(BuildContext context, EmtLine line) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => EmtLineDetailsScreen(line: line)),
  );
}
