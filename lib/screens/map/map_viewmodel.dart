import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map_animations/flutter_map_animations.dart';
import 'package:flutter_map_location_marker/flutter_map_location_marker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:provider/provider.dart';
import 'package:via_mallorca/apis/location.dart';
import 'package:via_mallorca/apis/transit.dart';
import 'package:via_mallorca/cache/cache_manager.dart';
import 'package:via_mallorca/components/popups/location_denied_popup.dart';
import 'package:via_mallorca/providers/map_provider.dart';

class MapViewModel extends ChangeNotifier with WidgetsBindingObserver {
  List<Station> _cachedStations = [];
  LocationPermission _locationPermission = LocationPermission.denied;
  final StreamController<double?> alignPositionStreamController =
      StreamController<double?>.broadcast();
  AlignOnUpdate alignPositionOnUpdate = AlignOnUpdate.never;

  List<Station> get cachedStations => _cachedStations;
  LocationPermission get locationPermission => _locationPermission;

  Future<void> initialize(BuildContext context, TickerProvider vsync) async {
    context
        .read<MapProvider>()
        .setMapController(AnimatedMapController(vsync: vsync));
    _cachedStations = await CacheManager.getAllStations();
    if (_cachedStations.isEmpty) {
      _cachedStations = await tib.stations.all();
      await CacheManager.setAllStations(_cachedStations);
    }

    _locationPermission = await LocationApi.permissionStatus();

    if (_locationPermission == LocationPermission.whileInUse ||
        _locationPermission == LocationPermission.always) {
      // Delay the location update to ensure the map is fully loaded
      Future.delayed(
        const Duration(seconds: 2),
        () {
          // A trip already being tracked when the map mounted owns the camera;
          // the opening centre-on-me is a convenience and gives way to it.
          if (!context.mounted ||
              context.read<MapProvider>().followTrackedBus) {
            return;
          }
          moveToCurrentLocation(context);
        },
      );
    }

    notifyListeners();
  }

  Future<void> moveToLocation(
      {required BuildContext context,
      required LatLng position,
      double zoom = 16}) async {
    final mapProvider = context.read<MapProvider>();
    mapProvider.updateLocation(position, zoom);
  }

  Future<void> moveToCurrentLocation(BuildContext context) async {
    _locationPermission = await LocationApi.permissionStatus();
    notifyListeners();
    if (_locationPermission == LocationPermission.denied) {
      _locationPermission = await LocationApi.requestPermission();
      if ((_locationPermission == LocationPermission.denied ||
              _locationPermission == LocationPermission.deniedForever) &&
          context.mounted) {
        showDialog(
            context: context,
            builder: (context) => const LocationDeniedPopup());
        return;
      }
    } else if (_locationPermission == LocationPermission.deniedForever) {
      if (context.mounted) {
        showDialog(
            context: context,
            builder: (context) => const LocationDeniedPopup());
      }
      return;
    }

    if (!context.mounted) return;

    // The camera can only serve one master. Recentring on the user gives up
    // following the tracked bus, which reports no gesture when it moves the
    // map and so would otherwise pull the camera straight back on the next
    // frame, leaving this button looking broken.
    context.read<MapProvider>().setFollowTrackedBus(false);

    /// This will move the map to the current location
    /// and set the zoom level to 16
    alignPositionStreamController.add(16);
  }
}
