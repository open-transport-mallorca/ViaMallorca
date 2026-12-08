import 'package:material_ui/material_ui.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/lines_api.dart';
import 'package:via_mallorca/apis/stops_api.dart';
import 'package:via_mallorca/apis/transit.dart';

class TripViewModel extends ChangeNotifier {
  TripViewModel(this.departure, this.station) {
    load();
  }

  final Departure departure;

  /// Where the user boards.
  final Station station;

  Trip? trip;
  bool hasError = false;

  /// Index in [Trip.stops] of where the user boards. `null` until loaded.
  int? boardingIndex;

  /// To open a stop's details, as trips only name their stops.
  Map<String, Station> stations = const {};

  Color? lineColor;

  /// The day the trip started, which is the day before [departure] for one
  /// that runs past midnight.
  DateTime get _serviceDay {
    final arrival = departure.scheduledArrival;
    final start = departure.tripDepartureTime;
    final day = DateTime(arrival.year, arrival.month, arrival.day);
    final startedBefore =
        start.hour * 60 + start.minute > arrival.hour * 60 + arrival.minute;
    return startedBefore ? day.subtract(const Duration(days: 1)) : day;
  }

  Future<void> load() async {
    hasError = false;
    notifyListeners();
    try {
      final (trip, stations, lines) = await (
        tib.trips.byId(departure.tripId, date: _serviceDay),
        StopsApi.tibStations().catchError((_) => <Station>[]),
        LinesApi.tibLines().catchError((_) => <RouteLine>[]),
      ).wait;
      if (trip?.stops?.isEmpty ?? true) throw StateError('No stops');
      this.trip = trip;
      this.stations = {for (final station in stations) station.code: station};
      final color = departure.lineColorValue ??
          lines.where((l) => l.code == departure.lineCode).firstOrNull?.color;
      lineColor = color == null ? null : Color(color);
      boardingIndex = _boardingIndex(trip!.stops!);
    } catch (_) {
      hasError = true;
    } finally {
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Loops pass some stops twice, so the time picks the right visit.
  int? _boardingIndex(List<TripStop> stops) {
    int? best;
    Duration? bestGap;
    for (final (i, stop) in stops.indexed) {
      if (stop.stopCode != station.code) continue;
      final gap = stop.time.difference(departure.scheduledArrival).abs();
      if (bestGap == null || gap < bestGap) {
        best = i;
        bestGap = gap;
      }
    }
    return best;
  }

  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
