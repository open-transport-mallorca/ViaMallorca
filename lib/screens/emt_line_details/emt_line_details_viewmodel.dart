import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/transit.dart';

typedef EmtDirection = ({
  EmtRoute route,
  List<EmtStop> stops,
  List<LatLng> path
});

class EmtLineDetailsViewModel extends ChangeNotifier {
  EmtLineDetailsViewModel(this.line) {
    _loadSublines();
  }

  final EmtLine line;

  List<EmtSubline> sublines = const [];
  EmtSubline? selected;

  /// The directions of [selected], outbound first. `null` while loading.
  List<EmtDirection>? directions;

  bool hasError = false;

  Future<void> _loadSublines() async {
    try {
      hasError = false;
      sublines = await emt.lines.sublines(line);
      if (sublines.isNotEmpty) await select(sublines.first);
    } catch (_) {
      hasError = true;
    } finally {
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<void> select(EmtSubline subline) async {
    selected = subline;
    directions = null;
    if (!_isDisposed) notifyListeners();
    try {
      final routes = (await emt.lines.routes(subline))
        ..sort((a, b) => a.direction.index.compareTo(b.direction.index));
      final loaded = await Future.wait([
        for (final route in routes)
          (emt.lines.stops(route), emt.lines.path(route)).wait
      ]);
      // Another subline may have been picked meanwhile.
      if (selected != subline) return;
      directions = [
        for (final (index, (stops, path)) in loaded.indexed)
          (route: routes[index], stops: stops, path: path)
      ];
    } catch (_) {
      if (selected == subline) hasError = true;
    } finally {
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<void> retry() {
    sublines = const [];
    selected = null;
    directions = null;
    return _loadSublines();
  }

  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
