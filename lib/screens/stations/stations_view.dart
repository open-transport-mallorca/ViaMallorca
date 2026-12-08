import 'package:material_ui/material_ui.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:provider/provider.dart';
import 'package:via_mallorca/components/operator_avatar.dart';
import 'package:via_mallorca/components/operator_chips.dart';
import 'package:via_mallorca/components/search_bar.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/providers/favorites_provider.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'package:via_mallorca/screens/stop_details.dart';
import 'stations_viewmodel.dart';

class StationsScreen extends StatelessWidget {
  const StationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<FavoritesProvider>(
        builder: (context, favoritesProvider, child) {
      final favoriteStations = favoritesProvider.favoriteStations;
      return ChangeNotifierProvider(
        create: (_) => StationsViewModel(favoritesProvider)..loadStations(),
        child: Consumer<StationsViewModel>(
          builder: (context, viewModel, _) {
            if (viewModel.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (viewModel.onlyFavourites && favoriteStations.isEmpty) {
              viewModel.onlyFavourites = false;
            }

            final stations = viewModel.filteredStations;
            return Column(
              children: [
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: ViaSearchBar(
                      controller: viewModel.searchController,
                      onClear: viewModel.searchController.clear,
                      hintText: AppLocalizations.of(context)!.searchStation),
                ),
                filterChips(context, viewModel, favoriteStations),
                Expanded(
                    child: stations.isEmpty
                        ? Center(
                            child:
                                Text(AppLocalizations.of(context)!.noResults))
                        : ListView.builder(
                            itemCount: stations.length,
                            itemBuilder: (context, index) =>
                                StationTile(stop: stations[index]))),
              ],
            );
          },
        ),
      );
    });
  }

  Widget filterChips(BuildContext context, StationsViewModel viewModel,
      List<String> favoriteStations) {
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
            onSelected: favoriteStations.isNotEmpty
                ? viewModel.toggleFavouritesFilter
                : null,
          ),
        ],
      ),
    );
  }
}

class StationTile extends StatelessWidget {
  const StationTile({super.key, required this.stop});

  final Stop stop;

  @override
  Widget build(BuildContext context) {
    final cardColor = Theme.of(context).colorScheme.surfaceContainerHigh;

    return Consumer<FavoritesProvider>(
        builder: (context, favoritesProvider, child) {
      final isFavorite = favoritesProvider.isFavoriteStation(stop.key);
      return Card(
        color: cardColor,
        child: ListTile(
          leading: OperatorAvatar(operator: stop.operator),
          title: Text(stop.name, style: const TextStyle(fontSize: 18)),
          subtitle: Text(switch (stop) {
            TibStop(station: Station(:final ref?)) when ref.isNotEmpty =>
              '${stop.code} · $ref',
            _ => stop.code,
          }),
          trailing: IconButton(
            icon: Icon(isFavorite ? Icons.star : Icons.star_outline),
            onPressed: () => isFavorite
                ? favoritesProvider.removeFavoriteStation(stop.key)
                : favoritesProvider.addFavoriteStation(stop.key),
          ),
          onTap: () => openStopDetails(context, stop),
        ),
      );
    });
  }
}
