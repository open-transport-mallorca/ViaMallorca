import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:via_mallorca/components/emt_stop_lines.dart';
import 'package:via_mallorca/components/operator_avatar.dart';
import 'package:via_mallorca/components/popups/location_denied_popup.dart';
import 'package:via_mallorca/components/skeletons/nearby_card_skeleton.dart';
import 'package:via_mallorca/components/station_line_labels/station_line_labels_view.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/providers/favorites_provider.dart';
import 'package:via_mallorca/providers/settings_provider.dart';
import 'package:via_mallorca/screens/nearby/nearby_viewmodel.dart';
import 'package:via_mallorca/screens/stop_details.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'package:via_mallorca/utils/distance_formatter.dart';
import 'package:via_mallorca/utils/station_sort.dart';

class NearbyStops extends StatelessWidget {
  const NearbyStops({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => NearbyStopsViewModel()..initialize(),
      child: Consumer<NearbyStopsViewModel>(
        builder: (context, viewModel, _) {
          if (viewModel.errorMessage != null) {
            return Center(
              child: Text(
                '${AppLocalizations.of(context)!.error}: ${viewModel.errorMessage}',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.error, fontSize: 16),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: viewModel.loadStations,
            child: Column(
                spacing: 16,
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: Text(AppLocalizations.of(context)!.nearbyStations,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20)),
                  ),
                  if (viewModel.locationPermission ==
                          LocationPermission.always ||
                      viewModel.locationPermission ==
                          LocationPermission.whileInUse)
                    Consumer<SettingsProvider>(
                      builder: (context, settings, _) {
                        final stations = viewModel.stationsByDistance
                            .take(settings.nearbyStopCount)
                            .toList();
                        return Expanded(
                          child: ListView.builder(
                            itemCount:
                                viewModel.isLoading ? 5 : stations.length,
                            itemBuilder: (context, index) {
                              if (viewModel.isLoading) {
                                return const NearbyCardSkeleton();
                              }
                              return nearbyCard(
                                  viewModel, stations[index], context);
                            },
                          ),
                        );
                      },
                    )
                  else
                    locationNotLoaded(context, viewModel),
                ]),
          );
        },
      ),
    );
  }

  Widget nearbyCard(
      NearbyStopsViewModel viewModel, Stop station, BuildContext context) {
    String formattedDistance = '';
    if (viewModel.currentLocation != null) {
      int distanceInMeters = calculateDistance(
              lat1: viewModel.currentLocation!.latitude,
              lon1: viewModel.currentLocation!.longitude,
              lat2: station.lat,
              lon2: station.long)
          .round();
      formattedDistance = DistanceFormatter.formatDistance(
          distanceInMeters.toDouble(), context);
    }
    return Consumer<FavoritesProvider>(
        builder: (context, favoritesProvider, child) {
      // Read theme colours inside the builder so they refresh when switching
      // between light/dark mode. The outer itemBuilder context isn't rebuilt on
      // a theme change, so capturing them there leaves the card colour stale.
      final cardColor = Theme.of(context).colorScheme.surfaceContainerHigh;
      final favoriteBorder = Theme.of(context).colorScheme.primaryContainer;
      return Card(
        color: cardColor,
        child: ListTile(
          shape: RoundedRectangleBorder(
            side: favoritesProvider.isFavoriteStation(station.key)
                ? BorderSide(color: favoriteBorder, width: 3.0)
                : BorderSide.none,
            borderRadius: BorderRadius.circular(10),
          ),
          leading: OperatorAvatar(operator: station.operator),
          title: Text(
            station.name,
          ),
          subtitle: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: switch (station) {
              TibStop(:final station) => [
                  if (station.ref != null) ...[
                    Text(station.ref!),
                    const SizedBox(height: 5),
                  ],
                  StationLineLabels(station: station),
                ],
              EmtPalmaStop(:final stop) => [
                  const SizedBox(height: 5),
                  EmtStopLines(stopId: stop.id),
                ],
            },
          ),
          isThreeLine: false,
          trailing: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Sized like the line labels beside it
              Container(
                padding: const EdgeInsets.all(6.0),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.location_pin,
                      size: 14,
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      formattedDistance,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color:
                            Theme.of(context).colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const Icon(Icons.arrow_forward_ios_rounded),
            ],
          ),
          onTap: () => openStopDetails(context, station),
        ),
      );
    });
  }

  Widget locationNotLoaded(
      BuildContext context, NearbyStopsViewModel viewModel) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Text(AppLocalizations.of(context)!.locationDisabled),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () async {
                await viewModel.requestLocationPermission();
                if (viewModel.locationPermission == LocationPermission.always ||
                    viewModel.locationPermission ==
                        LocationPermission.whileInUse) {
                  await viewModel.loadStations();
                } else {
                  if (context.mounted) {
                    showDialog(
                        context: context,
                        builder: (context) {
                          return LocationDeniedPopup();
                        });
                  }
                }
              },
              child: Text(AppLocalizations.of(context)!.enableLocation),
            ),
          ],
        ),
      ),
    );
  }
}
