import 'package:material_ui/material_ui.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/stops_api.dart';
import 'package:via_mallorca/apis/transit.dart';

class EmtTimetableViewModel extends ChangeNotifier {
  EmtTimetableViewModel(this.line, {required this.language, this.subline}) {
    _load();
  }

  final EmtLine line;

  /// Only applies to the day type names and comments.
  final Language language;

  /// The subline to open on. The first one if `null`.
  final EmtSubline? subline;

  List<EmtSubline> sublines = const [];
  EmtSubline? selected;

  /// `null` while loading.
  List<EmtTimetable>? timetables;
  EmtTimetable? timetable;
  Way way = Way.way;

  Map<int, String> headsigns = const {};

  /// Empty if the stops can't be loaded, as their ids still say enough.
  Map<int, String> stopNames = const {};

  bool hasError = false;

  /// The directions [timetable] has, outbound first.
  List<EmtTimetableDirection> get directions => [
        ...?timetable?.directions,
      ]..sort((a, b) => a.direction.index.compareTo(b.direction.index));

  EmtTimetableDirection? get direction =>
      directions.where((d) => d.direction == way).firstOrNull ??
      directions.firstOrNull;

  /// Whether [timetable] is today's, so the next bus can be pointed out.
  bool get isToday =>
      timetable?.days.weekdays.contains(DateTime.now().weekday) ?? false;

  Future<void> _load() async {
    try {
      hasError = false;
      final (sublines, stops) = await (
        emt.lines.sublines(line),
        StopsApi.emtStops().catchError((_) => <EmtStop>[]),
      ).wait;
      this.sublines = sublines;
      stopNames = {for (final stop in stops) stop.id: stop.name};
      final initial = sublines.where((s) => s.id == subline?.id).firstOrNull ??
          sublines.firstOrNull;
      if (initial != null) {
        await select(initial);
      } else {
        timetables = const [];
      }
    } catch (_) {
      hasError = true;
    } finally {
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<void> select(EmtSubline subline) async {
    selected = subline;
    timetables = null;
    timetable = null;
    if (!_isDisposed) notifyListeners();
    try {
      final (timetables, routes) = await (
        emt.timetables.forSubline(subline, language: language),
        emt.lines.routes(subline),
      ).wait;
      if (selected != subline) return;
      this.timetables = timetables;
      headsigns = {for (final route in routes) route.id: route.headsign};
      timetable = timetables
              .where((t) => t.days.weekdays.contains(DateTime.now().weekday))
              .firstOrNull ??
          timetables.firstOrNull;
    } catch (_) {
      if (selected == subline) hasError = true;
    } finally {
      if (!_isDisposed) notifyListeners();
    }
  }

  void selectTimetable(EmtTimetable value) {
    timetable = value;
    notifyListeners();
  }

  void setWay(Way value) {
    way = value;
    notifyListeners();
  }

  Future<void> retry() {
    sublines = const [];
    selected = null;
    timetables = null;
    timetable = null;
    return _load();
  }

  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
