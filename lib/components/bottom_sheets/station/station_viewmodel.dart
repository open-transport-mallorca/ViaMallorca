import 'package:material_ui/material_ui.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/bays_api.dart';
import 'package:via_mallorca/apis/transit.dart';

class StationSheetViewModel extends ChangeNotifier {
  final Station station;

  StationSheetViewModel(this.station);

  List<Departure>? departures;
  Map<int, List<String>> bays = const {};
  bool isLoading = true;
  bool hasError = false;
  final int numberOfDepartures = 10;

  Future<void> initialize() async {
    await fetchDepartures();
  }

  Future<void> fetchDepartures() async {
    try {
      isLoading = true;
      hasError = false;
      if (!_isDisposed) {
        notifyListeners();
      }

      final (departures, bays) = await (
        tib.departures.next(station.code, count: numberOfDepartures),
        BaysApi.forStation(station),
      ).wait;
      this.departures = departures;
      this.bays = bays;
    } catch (e) {
      hasError = true;
    } finally {
      isLoading = false;
      if (!_isDisposed) {
        notifyListeners();
      }
    }
  }

  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
