import 'package:material_ui/material_ui.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/stops_api.dart';
import 'package:via_mallorca/apis/transit.dart';

class EmtStopViewModel extends ChangeNotifier {
  final EmtStop stop;

  EmtStopViewModel(this.stop);

  List<EmtDeparture>? departures;
  bool hasError = false;

  /// `null` until loaded.
  List<EmtLine>? lines;

  /// Line colours by code, as departures only carry the code.
  Map<String, Color> get lineColors =>
      {for (final line in lines ?? <EmtLine>[]) line.code: Color(line.color)};

  Future<void> initialize() async {
    await Future.wait([fetchDepartures(), _fetchLines()]);
  }

  Future<void> fetchDepartures() async {
    try {
      departures = await emt.departures.next(stop.id);
      hasError = false;
    } catch (_) {
      hasError = true;
    } finally {
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<void> _fetchLines() async {
    try {
      lines = await StopsApi.emtStopLines(stop.id);
    } catch (_) {
      lines = const [];
    } finally {
      if (!_isDisposed) notifyListeners();
    }
  }

  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
