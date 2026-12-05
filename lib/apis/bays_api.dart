import 'package:flutter/foundation.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/transit.dart';

/// The bays buses leave from at bus stations.
class BaysApi {
  /// Only the Estació Intermodal's bus side. Elsewhere TIB gives the bays the
  /// bus leaves Palma from, and every train gets `1...10`.
  static const _stations = {'40036'};

  /// Bays by [Departure.tripId]. Empty if [station] has none or they can't be
  /// loaded, as the departures are still worth showing without them.
  static Future<Map<int, List<String>>> forStation(Station station,
      {DateTime? at}) async {
    if (!_stations.contains(station.code)) return const {};
    try {
      final departures = await tib.departures.withBays(station.code, at: at);
      return {
        for (final departure in departures)
          if (departure.bays.isNotEmpty) departure.tripId: departure.bays
      };
    } catch (e) {
      debugPrint('Could not load bays: $e');
      return const {};
    }
  }
}
