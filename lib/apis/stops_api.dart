import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/transit.dart';
import 'package:via_mallorca/cache/cache_manager.dart';
import 'package:via_mallorca/models/stop.dart';

/// Every operator's stops, from cache when it's still fresh.
class StopsApi {
  /// Stops of an operator that fails to load are left out, so one operator
  /// being down doesn't empty the map. Throws only if both fail.
  static Future<List<Stop>> all() async {
    Object? error;
    Future<List<Stop>> orEmpty(Future<List<Stop>> stops) =>
        stops.catchError((Object e) {
          error = e;
          return <Stop>[];
        });

    final [tibList, emtList] = await Future.wait([
      orEmpty(tibStations().then((s) => s.map(TibStop.new).toList())),
      orEmpty(emtStops().then((s) => s.map(EmtPalmaStop.new).toList())),
    ]);
    if (tibList.isEmpty && emtList.isEmpty && error != null) throw error!;
    return [...tibList, ...emtList];
  }

  static Future<List<Station>> tibStations() async {
    var stations = await CacheManager.getAllStations();
    if (stations.isEmpty) {
      stations = await tib.stations.all();
      await CacheManager.setAllStations(stations);
    }
    return stations;
  }

  /// The lines serving the EMT stop with [id], in EMT's display order.
  static Future<List<EmtLine>> emtStopLines(int id) async {
    final cached = await CacheManager.getEmtStopLines(id);
    if (cached != null) return cached;
    final lines = await emt.stops.lines(id);
    await CacheManager.setEmtStopLines(id, lines);
    return lines;
  }

  static Future<List<EmtStop>> emtStops() async {
    var stops = await CacheManager.getEmtStops();
    if (stops.isEmpty) {
      stops = await emt.stops.all();
      await CacheManager.setEmtStops(stops);
    }
    return stops;
  }
}
