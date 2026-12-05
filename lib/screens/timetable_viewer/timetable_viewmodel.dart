import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:via_mallorca/apis/transit.dart';

class TimetableViewModel extends ChangeNotifier {
  final String lineCode;

  /// The line's numeric id, when the caller already has it.
  ///
  /// Without it the line is fetched first purely to read this, costing a whole
  /// round trip before the timetable is even requested.
  final int? lineId;

  Uri? _timetableUri;
  bool _isLoading = true;
  String? _errorMessage;

  TimetableViewModel(this.lineCode, {this.lineId}) {
    _fetchTimetable();
  }

  Uri? get timetableUri => _timetableUri;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> _fetchTimetable() async {
    try {
      final id = lineId ?? (await tib.lines.byCode(lineCode))?.id;
      if (id != null) {
        _timetableUri = (await tib.timetables.current(id))?.url;
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveFile(BuildContext context) async {
    try {
      if (_timetableUri == null) return;
      await launchUrl(_timetableUri!);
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
