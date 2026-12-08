import 'package:material_ui/material_ui.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:via_mallorca/apis/transit.dart';

class TimetableViewModel extends ChangeNotifier {
  final String lineCode;

  /// The line's numeric id, when the caller already has it.
  ///
  /// Without it the line is fetched first purely to read this, costing a whole
  /// round trip before the timetable is even requested.
  final int? lineId;

  /// The current timetable, then upcoming ones, then special ones. Superseded
  /// ones are left out.
  List<Timetable> timetables = const [];
  Timetable? current;
  Timetable? selected;

  bool _isLoading = true;
  String? _errorMessage;

  TimetableViewModel(this.lineCode, {this.lineId}) {
    _fetchTimetables();
  }

  Uri? get timetableUri => selected?.url;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  bool isUpcoming(Timetable timetable) =>
      timetable.startDate?.isAfter(DateTime.now()) ?? false;

  Future<void> _fetchTimetables() async {
    try {
      final id = lineId ?? (await tib.lines.byCode(lineCode))?.id;
      if (id != null) {
        final (all, current) = await (
          tib.timetables.forLine(id),
          tib.timetables.current(id),
        ).wait;
        final upcoming = all
            .where((t) => t.id != current?.id && isUpcoming(t))
            .toList()
          ..sort((a, b) => a.startDate!.compareTo(b.startDate!));
        final special = all.where((t) =>
            t.id != current?.id &&
            !upcoming.contains(t) &&
            (t.special || t.startDate == null));
        this.current = current;
        timetables = [if (current != null) current, ...upcoming, ...special];
        selected = timetables.firstOrNull;
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void select(Timetable timetable) {
    selected = timetable;
    notifyListeners();
  }

  Future<void> saveFile(BuildContext context) async {
    try {
      final uri = timetableUri;
      if (uri == null) return;
      await launchUrl(uri);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ));
      }
    }
  }
}
