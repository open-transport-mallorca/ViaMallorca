import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:via_mallorca/components/bottom_sheets/emt_stop/emt_departure_card.dart';
import 'package:via_mallorca/components/operator_chips.dart';
import 'package:via_mallorca/components/search_bar.dart';
import 'package:via_mallorca/models/emt_line_key.dart';
import 'package:via_mallorca/providers/favorites_provider.dart';
import 'package:via_mallorca/screens/emt_line_details/emt_line_details_view.dart';
import 'package:via_mallorca/screens/emt_timetable/emt_timetable_view.dart';
import 'package:via_mallorca/screens/route_details/route_details_view.dart';
import 'package:via_mallorca/screens/timetable_viewer/timetable_view.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/utils/line_icon.dart';
import 'routes_viewmodel.dart';

class RoutesScreen extends StatelessWidget {
  const RoutesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<FavoritesProvider>(
        builder: (context, favoritesProvider, child) {
      final favoriteRoutes = favoritesProvider.favoriteRoutes;
      return ChangeNotifierProvider(
        create: (context) => RoutesViewModel(favoritesProvider),
        child: Consumer<RoutesViewModel>(
          builder: (context, viewModel, _) {
            if (viewModel.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (viewModel.onlyFavourites && favoriteRoutes.isEmpty) {
              viewModel.onlyFavourites = false;
            }

            final routes = viewModel.groupedRoutes;
            final searchQuery = viewModel.searchQuery;

            return Column(
              children: [
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: ViaSearchBar(
                      controller: viewModel.searchController,
                      onClear: viewModel.searchController.clear,
                      hintText: AppLocalizations.of(context)!.searchLine),
                ),
                filterChips(context, viewModel, favoriteRoutes),
                Expanded(
                  child: routes.isEmpty && searchQuery.isNotEmpty
                      ? Center(
                          child: Text(AppLocalizations.of(context)!.noResults))
                      : ListView.builder(
                          itemCount: routes.length,
                          itemBuilder: (context, index) {
                            return switch (routes[index]) {
                              SectorHeader header =>
                                _SectorHeaderTile(header: header),
                              EmtLine line => EmtRouteTile(line: line),
                              final item => RouteTile(route: item as RouteLine),
                            };
                          }),
                ),
              ],
            );
          },
        ),
      );
    });
  }

  Widget filterChips(BuildContext context, RoutesViewModel viewModel,
      List<String> favoriteRoutes) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(8.0),
      child: Row(
        children: [
          OperatorChips(
            selected: viewModel.operator,
            onSelected: viewModel.setOperator,
          ),
          const SizedBox(width: 16),
          FilterChip.elevated(
            label: Text(AppLocalizations.of(context)!.favourites),
            selected: viewModel.onlyFavourites,
            onSelected: favoriteRoutes.isNotEmpty
                ? viewModel.toggleFavouritesFilter
                : null,
          ),
        ],
      ),
    );
  }
}

/// Names the sector a run of routes belongs to.
class _SectorHeaderTile extends StatelessWidget {
  const _SectorHeaderTile({required this.header});

  final SectorHeader header;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final sector = header.sector;

    // The operator's numbered sectors have no names of their own, so they are
    // labelled by number; the rail modes and unfiled lines get words.
    final label = header.isEmt
        ? 'EMT Palma'
        : sector == null
            ? l10n.otherLines
            : sector == 'Metro'
                ? l10n.metro
                : sector == 'Tren'
                    ? l10n.train
                    : l10n.sectorNumbered(sector);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: header.isEmt
              ? Theme.of(context).colorScheme.tertiary
              : Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class RouteTile extends StatelessWidget {
  const RouteTile({
    super.key,
    required this.route,
  });

  final RouteLine route;

  @override
  Widget build(BuildContext context) {
    final cardColor = Theme.of(context).colorScheme.surfaceContainerHigh;
    final tileIcon = getIconForRouteLine(route);
    return Consumer<FavoritesProvider>(
        builder: (context, favoritesProvider, child) {
      return Card(
        color: cardColor,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          title: Text(route.code, style: const TextStyle(fontSize: 20)),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(route.name),
              if (route.onDemand == true || route.summerOnly == true)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Wrap(
                    spacing: 4,
                    children: [
                      if (route.onDemand == true)
                        Chip(
                          avatar: Icon(Icons.touch_app,
                              size: 14,
                              color: Theme.of(context).colorScheme.tertiary),
                          label: Text(
                            AppLocalizations.of(context)!.onDemand,
                            style: const TextStyle(fontSize: 11),
                          ),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      if (route.summerOnly == true)
                        Chip(
                          avatar: Icon(Icons.wb_sunny,
                              size: 14, color: Colors.orange.shade700),
                          label: Text(
                            AppLocalizations.of(context)!.summerOnly,
                            style: const TextStyle(fontSize: 11),
                          ),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                    ],
                  ),
                ),
            ],
          ),
          leading: tileIcon,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        TimetableViewer(lineCode: route.code, lineId: route.id),
                  ),
                ),
                icon: const Icon(Icons.access_time_filled_rounded),
              ),
              IconButton(
                icon: Icon(
                  favoritesProvider.isFavoriteRoute(route.code.toString())
                      ? Icons.star
                      : Icons.star_outline,
                ),
                onPressed: () {
                  if (favoritesProvider
                      .isFavoriteRoute(route.code.toString())) {
                    favoritesProvider
                        .removeFavoriteRoute(route.code.toString());
                  } else {
                    favoritesProvider.addFavoriteRoute(route.code.toString());
                  }
                },
              ),
            ],
          ),
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => RouteDetailsScreen(route: route),
              ),
            );
          },
        ),
      );
    });
  }
}

class EmtRouteTile extends StatelessWidget {
  const EmtRouteTile({super.key, required this.line});

  final EmtLine line;

  @override
  Widget build(BuildContext context) {
    return Consumer<FavoritesProvider>(
        builder: (context, favoritesProvider, child) {
      final isFavorite = favoritesProvider.isFavoriteRoute(line.key);
      return Card(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          leading: EmtLineBadge(code: line.code, color: Color(line.color)),
          title: Text(line.name),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EmtTimetableScreen(line: line),
                  ),
                ),
                icon: const Icon(Icons.access_time_filled_rounded),
              ),
              IconButton(
                icon: Icon(isFavorite ? Icons.star : Icons.star_outline),
                onPressed: () => isFavorite
                    ? favoritesProvider.removeFavoriteRoute(line.key)
                    : favoritesProvider.addFavoriteRoute(line.key),
              ),
            ],
          ),
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => EmtLineDetailsScreen(line: line),
              ),
            );
          },
        ),
      );
    });
  }
}
