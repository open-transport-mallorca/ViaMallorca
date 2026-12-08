import 'package:material_ui/material_ui.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/bays_api.dart';
import 'package:via_mallorca/apis/transit.dart';

/// View model for the station details screen.
///
/// Handles the upcoming departures. The lines serving the stop are loaded
/// independently by the reused [StationLineLabels] widget.
class StationDetailsViewModel extends ChangeNotifier {
  StationDetailsViewModel(this.station);

  final Station station;

  static const int numberOfDepartures = 10;

  /// `null` for the next departures, with live times.
  DateTime? time;

  List<Departure>? departures;
  Map<int, List<String>> bays = const {};
  bool departuresError = false;

  bool _isDisposed = false;

  Future<void> initialize() async {
    await fetchDepartures();
  }

  Future<void> setTime(DateTime? value) {
    time = value;
    departures = null;
    departuresError = false;
    notifyListeners();
    return fetchDepartures();
  }

  Future<void> fetchDepartures() async {
    final time = this.time;
    try {
      final (departures, bays) = await (
        time == null
            ? tib.departures.next(station.code, count: numberOfDepartures)
            : tib.departures.at(station.code, time),
        BaysApi.forStation(station, at: time),
      ).wait;
      if (time != this.time) return;
      this.departures = departures;
      this.bays = bays;
      departuresError = false;
    } catch (_) {
      if (time == this.time) departuresError = true;
    } finally {
      if (!_isDisposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
