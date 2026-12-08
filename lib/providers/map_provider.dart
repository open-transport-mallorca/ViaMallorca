import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_animations/flutter_map_animations.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:via_mallorca/apis/transit.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/providers/navigation_provider.dart';
import 'package:via_mallorca/providers/tracking_provider.dart';
import 'package:via_mallorca/utils/adapt_color.dart';
import 'package:via_mallorca/utils/route_follower.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';

typedef TrackedRoute = ({RouteProgress route, Station? station});

/// A provider class that manages the map-related functionality.
class MapProvider extends ChangeNotifier {
  AnimatedMapController? mapController;
  List<List<Polyline>>? customRoutes;
  List<List<Stop>> customStations = [];
  List<String>? customRouteDestinations;
  Way? customWay;

  /// The currently open station bottom sheet, if any. Tracked so it can be
  /// dismissed when navigating away to the map (e.g. when opening a route or a
  /// direction from the route details screen).
  PersistentBottomSheetController? _stationSheet;

  /// The loading progress, represented as a double value.
  ///
  /// The value ranges from 0 to 1.
  double loadingProgress = 1;

  /// Zoom used when framing a tracked bus.
  static const double trackingZoom = 15;

  /// Whether the camera keeps the tracked bus centred as it moves.
  ///
  /// Enabled when tracking starts and switched off by the first map gesture,
  /// so panning away is never fought by the follow. The bus button turns it
  /// back on.
  bool followTrackedBus = false;

  void setFollowTrackedBus(bool value) {
    if (followTrackedBus == value) return;
    followTrackedBus = value;
    notifyListeners();
  }

  /// How far along the tracked route the bus has got, in metres, or null when
  /// nothing is tracked or the bus is off the drawn route.
  ///
  /// A [ValueNotifier] rather than provider state because it changes many times
  /// a second while the bus animates; only the route polylines need to repaint,
  /// not every map layer.
  final ValueNotifier<double?> busRouteDistance = ValueNotifier<double?>(null);

  RouteProgress? _progress;
  List<LatLng>? _progressSource;

  /// A cached [RouteProgress] for [points], rebuilt only when the route itself
  /// changes. Measuring a route is linear in its vertex count, and routes reach
  /// a couple of thousand of them.
  RouteProgress progressFor(List<LatLng> points) {
    if (identical(_progressSource, points) && _progress != null) {
      return _progress!;
    }
    _progressSource = points;
    return _progress = RouteProgress(points);
  }

  /// The tracked route measured for progress, and the station [stationId] on
  /// the way on show, if it is one of its stops
  TrackedRoute? trackedRoute(int? stationId) {
    final points = basePolyline(Brightness.light)?.points;
    if (points == null) return null;

    final stops = switch (customStations.length) {
      0 => const <Stop>[],
      1 => customStations[0],
      _ => customStations[customWay == Way.way ? 0 : 1],
    };
    return (
      route: progressFor(points),
      station: stops
          .whereType<TibStop>()
          .map((stop) => stop.station)
          .where((s) => s.id == stationId)
          .firstOrNull,
    );
  }

  /// The highlighted route as drawn today: one of the two colour variants held
  /// in [customRoutes], and for a line with separate directions the one
  /// matching the way on show.
  ///
  /// The geometry is the same in either variant, so callers that only want the
  /// points can pass any [brightness].
  Polyline? basePolyline(Brightness brightness) {
    final routes = customRoutes;
    if (routes == null || routes.length < 2) return null;

    final polylines = routes[brightness == Brightness.light ? 0 : 1];
    if (polylines.isEmpty) return null;
    if (polylines.length == 1) return polylines.first;

    return polylines[customWay == null || customWay == Way.way ? 0 : 1];
  }

  /// Registers the [controller] of a freshly shown station bottom sheet so it
  /// can later be closed via [closeStationSheet]. Self-clears when the sheet is
  /// dismissed by any other means (drag, back button, tab switch).
  void registerStationSheet(PersistentBottomSheetController controller) {
    _stationSheet = controller;
    controller.closed.whenComplete(() {
      if (_stationSheet == controller) _stationSheet = null;
    });
  }

  /// Closes the open station bottom sheet if there is one; a no-op otherwise.
  void closeStationSheet() {
    _stationSheet?.close();
    _stationSheet = null;
  }

  /// Takes the previewed or tracked route off the map
  void clearRoute() {
    setCustomPolylines(null);
    setCustomStations([]);
    setCustomWay(null);
    setCustomRouteDestinations(null);
  }

  /// Sets the custom polylines for the map.
  ///
  /// The [polylines] parameter is a list of lists of [Polyline] objects.
  /// Each inner list represents a separate route.
  void setCustomPolylines(List<List<Polyline>>? polylines) {
    customRoutes = polylines;
    notifyListeners();
  }

  /// Sets the custom stations for the map.
  ///
  /// The [stations] parameter is a list of lists of [Stop] objects.
  /// Each inner list represents a separate route.
  void setCustomStations(List<List<Stop>> stations) {
    customStations = stations;
    notifyListeners();
  }

  /// Sets the map controller.
  ///
  /// The [controller] parameter is an [AnimatedMapController] object.
  void setMapController(AnimatedMapController controller) {
    mapController = controller;
  }

  /// Updates the location on the map.
  ///
  /// The [location] parameter is the new location as a [LatLng] object.
  /// The [zoom] parameter is an optional double value representing the zoom level.
  void updateLocation(LatLng location, [double? zoom]) {
    mapController!.animateTo(
        dest: location, zoom: zoom ?? mapController!.mapController.camera.zoom);
  }

  /// Adjusts the camera view to fit the specified bounds.
  ///
  /// Uses an animated transition to move the camera to the position defined by [cameraFit].
  void fitToBounds(CameraFit cameraFit) {
    mapController!.animatedFitCamera(cameraFit: cameraFit);
  }

  /// Sets the custom way for the map.
  ///
  /// The [way] parameter is a [Way] object representing the custom way.
  void setCustomWay(Way? way) {
    customWay = way;
    notifyListeners();
  }

  /// Sets the custom route destinations for the map.
  ///
  /// The [destinations] parameter is a list of strings representing the destinations of the custom routes.
  void setCustomRouteDestinations(List<String>? destinations) {
    customRouteDestinations = destinations;
    notifyListeners();
  }

  /// Views a route on the map.
  ///
  /// The [line] parameter is a [RouteLine] object representing the route line to be viewed.
  /// The [context] parameter is the build context.
  /// The [isTracking] parameter indicates whether tracking is enabled.
  /// The [initialWay] parameter pre-selects which direction is shown first; the
  /// way switcher can still flip to the other one. Defaults to [Way.way].
  Future<void> viewRoute(RouteLine line, BuildContext context,
      {bool? isTracking, Way? initialWay}) async {
    final trackingProvider =
        Provider.of<TrackingProvider>(context, listen: false);
    final navigationProvider =
        Provider.of<NavigationProvider>(context, listen: false);

    customRouteDestinations = [];
    customRoutes = [[], []];

    // Close any open station bottom sheet (it lives as a local-history entry on
    // the root route, which popUntil won't dismiss), then return to the root
    // scaffold regardless of depth so the map below becomes visible.
    closeStationSheet();
    Navigator.of(context).popUntil((route) => route.isFirst);

    if (trackingProvider.currentLocation != null) {
      trackingProvider.stopTracking();
    }

    setMapLoadingProgress(0);

    if (navigationProvider.currentIndex != 3) {
      navigationProvider.setIndex(1);
    }
    FocusScope.of(context).unfocus();
    final sublines = await tib.lines.sublines(line);

    setMapLoadingProgress(0.3);

    // Only flip to the back direction when the line actually has more than one
    // subline; a loop has a single polyline at index 0.
    customWay = (sublines.length > 1 ? initialWay : null) ?? Way.way;

    for (Subline subline in sublines) {
      List<LatLng> points = [];
      final route = await tib.lines.path(subline);
      for (List<LatLng> routePath in route.paths) {
        for (LatLng point in routePath) {
          points.add(point);
        }
      }

      setMapLoadingProgress(0.6);

      customRouteDestinations!.add(route.subline.name);
      customRoutes![0].add(Polyline(
          points: points,
          strokeWidth: 3,
          color: adaptColor(Color(line.color))[0]));
      customRoutes![1].add(Polyline(
          points: points,
          strokeWidth: 3,
          color: adaptColor(Color(line.color))[1]));
    }

    setMapLoadingProgress(0.8);
    setCustomStations([
      for (final subline in sublines) subline.stations.map(TibStop.new).toList()
    ]);

    if (isTracking == null || !isTracking) _fitRoute();

    setMapLoadingProgress(1);

    notifyListeners();
  }

  /// Views [subline] of an EMT line on the map, one polyline per direction.
  ///
  /// EMT's sublines are variants of the line, e.g. a shortened one, so only
  /// one is shown at a time. [initialWay] pre-selects a direction.
  Future<void> viewEmtLine(
      EmtLine line, EmtSubline subline, BuildContext context,
      {Way? initialWay}) async {
    final trackingProvider =
        Provider.of<TrackingProvider>(context, listen: false);
    final navigationProvider =
        Provider.of<NavigationProvider>(context, listen: false);

    customRouteDestinations = [];
    customRoutes = [[], []];

    closeStationSheet();
    Navigator.of(context).popUntil((route) => route.isFirst);

    if (trackingProvider.currentLocation != null) {
      trackingProvider.stopTracking();
    }

    setMapLoadingProgress(0);

    if (navigationProvider.currentIndex != 3) {
      navigationProvider.setIndex(1);
    }
    FocusScope.of(context).unfocus();

    final routes = (await emt.lines.routes(subline))
      ..sort((a, b) => a.direction.index.compareTo(b.direction.index));

    setMapLoadingProgress(0.3);
    customWay = (routes.length > 1 ? initialWay : null) ?? Way.way;

    final shapes = await Future.wait([
      for (final route in routes)
        (emt.lines.path(route), emt.lines.stops(route)).wait
    ]);

    setMapLoadingProgress(0.6);

    final colors = adaptColor(Color(line.color));
    for (final (index, (points, _)) in shapes.indexed) {
      customRouteDestinations!.add(routes[index].headsign);
      customRoutes![0]
          .add(Polyline(points: points, strokeWidth: 3, color: colors[0]));
      customRoutes![1]
          .add(Polyline(points: points, strokeWidth: 3, color: colors[1]));
    }

    setMapLoadingProgress(0.8);
    setCustomStations([
      for (final (_, stops) in shapes) stops.map(EmtPalmaStop.new).toList()
    ]);

    _fitRoute();
    setMapLoadingProgress(1);
    notifyListeners();
  }

  void _fitRoute() {
    fitToBounds(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(
          customRoutes![0].expand((polyline) => polyline.points).toList(),
        ),
        padding: const EdgeInsets.all(60.0),
        maxZoom: 18,
      ),
    );
  }

  /// Sets the loading progress of the map.
  ///
  /// The [progress] parameter is a double value representing the loading progress.
  void setMapLoadingProgress(double progress) {
    loadingProgress = progress;
    notifyListeners();
  }
}
