import 'package:flutter/widgets.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/local_storage.dart';
import 'package:via_mallorca/apis/warnings_api.dart';
import 'package:via_mallorca/cache/cache_manager.dart';
import 'package:via_mallorca/models/alert.dart';
import 'package:via_mallorca/models/emt_line_key.dart';

/// Both operators' current service warnings, and which of them the user has
/// already read.
///
/// Lines are named by key, as favourites store them: the plain code for TIB
/// and `emt:<code>` for EMT.
class WarningsProvider extends ChangeNotifier {
  List<Alert> _warnings = const [];
  Map<int, String> _lineCodes = const {};
  Map<int, EmtLine> _emtLines = const {};
  late Set<String> _seen = LocalStorageApi.getShownWarnings().toSet();

  /// Warnings published on or before this were already open when the user
  /// installed, so they are not theirs to catch up on. Set on the first load
  /// and kept. Unlike news, warnings badge only for followed lines, so this
  /// mainly guards against an old disruption on a newly favourited line.
  DateTime? _baseline = LocalStorageApi.getWarningsBaseline();

  bool _isLoading = false;
  bool _hasFailed = false;

  /// The language the loaded warnings were fetched in, so that changing the
  /// app's language refetches rather than showing the previous one's text.
  Language? _loadedLanguage;

  /// Newest first.
  List<Alert> get warnings => _warnings;
  bool get isLoading => _isLoading;

  /// Whether the last attempt failed for both operators. The warnings list is
  /// advisory, so a failure is reported in place rather than thrown.
  bool get hasFailed => _hasFailed;

  /// How many warnings the user has not opened yet.
  int get unreadCount => _warnings.where(isUnread).length;

  /// Unread, and new since the user installed.
  ///
  /// A warning read on any device-language counts as read; one that predates
  /// the install baseline is never unread, so the pre-existing backlog does not
  /// badge. A warning with no publication date is treated as old, since there
  /// is no way to place it after the baseline.
  bool isUnread(Alert warning) {
    if (_seen.contains(warning.key)) return false;
    final published = warning.published;
    final baseline = _baseline;
    return published != null && baseline != null && published.isAfter(baseline);
  }

  /// The keys of the lines [warning] names, in the order given.
  ///
  /// Lines the app doesn't know, e.g. while the lines failed to load, are left
  /// out.
  List<String> affectedLines(Alert warning) => switch (warning) {
        TibAlert(:final warning) => [
            ...warning.affectedLineIds.map((id) => _lineCodes[id]).nonNulls
          ],
        EmtPalmaAlert() => [...affectedEmtLines(warning).map((l) => l.key)],
      };

  /// The EMT lines [warning] names, for their colours.
  List<EmtLine> affectedEmtLines(EmtPalmaAlert warning) =>
      [...warning.alert.lineIds.map((id) => _emtLines[id]).nonNulls];

  bool _affectsLine(Alert warning, String lineKey) =>
      affectedLines(warning).contains(lineKey);

  /// The warnings naming [lineKey], newest first.
  List<Alert> forLine(String lineKey) => forLines([lineKey]);

  /// The warnings naming any of [lineKeys], newest first.
  List<Alert> forLines(Iterable<String> lineKeys) {
    final wanted = lineKeys.toSet();
    if (wanted.isEmpty) return const [];
    return _warnings
        .where((warning) => wanted.any((key) => _affectsLine(warning, key)))
        .toList();
  }

  /// Which of [lineKeys] have a warning against them, in the order given.
  List<String> warnedLines(Iterable<String> lineKeys) => lineKeys
      .toSet()
      .where((key) => _warnings.any((warning) => _affectsLine(warning, key)))
      .toList();

  /// Whether [warning] is unread and concerns one of [lineKeys].
  ///
  /// What the list highlights, for the same reason the badge counts it.
  bool isHighlighted(Alert warning, Iterable<String> lineKeys) =>
      isUnread(warning) && lineKeys.any((key) => _affectsLine(warning, key));

  /// How many unread warnings name any of [lineKeys].
  ///
  /// What the app bar badge counts. Restricting it to the user's own lines is
  /// the difference between a useful nudge and a permanent unread marker: the
  /// operators publish disruptions for the whole island, most of which will
  /// never concern any one passenger.
  int unreadCountForLines(Iterable<String> lineKeys) =>
      forLines(lineKeys).where(isUnread).length;

  /// Loads the warnings for [locale], from cache when it is still fresh.
  ///
  /// Safe to call on every build of the screens that show warnings: it returns
  /// immediately unless the language changed or [force] is set.
  Future<void> load(Locale locale, {bool force = false}) async {
    // Stamp the install baseline the first time warnings are ever loaded,
    // before any early return, so "new since install" is anchored from the
    // user's first encounter with the feed.
    if (_baseline == null) {
      _baseline = DateTime.now();
      await LocalStorageApi.setWarningsBaseline(_baseline!);
    }

    final language = WarningsApi.feedLanguage(locale);
    if (_isLoading) return;
    if (!force && language == _loadedLanguage && _warnings.isNotEmpty) return;

    _isLoading = true;
    _hasFailed = false;
    notifyListeners();

    // One operator failing leaves only its warnings out.
    var failures = 0;
    Future<List<Alert>> orEmpty(Future<List<Alert>> alerts) =>
        alerts.catchError((Object e) {
          debugPrint('Could not load service warnings: $e');
          failures++;
          return <Alert>[];
        });

    final (tibAlerts, emtAlerts, lineCodes, emtLines) = await (
      orEmpty(_tibWarnings(language, force: force)
          .then((w) => w.map(TibAlert.new).toList())),
      orEmpty(WarningsApi.fetchEmt(language, force: force)
          .then((a) => a.map(EmtPalmaAlert.new).toList())),
      WarningsApi.lineCodes(),
      WarningsApi.emtLines(),
    ).wait;

    if (failures < 2) {
      _warnings = [...tibAlerts, ...emtAlerts]..sort(_newestFirst);
      _lineCodes = lineCodes;
      _emtLines = emtLines;
      _loadedLanguage = language;
    } else {
      _hasFailed = true;
    }
    _isLoading = false;
    notifyListeners();
  }

  static Future<List<TransitWarning>> _tibWarnings(Language language,
      {required bool force}) async {
    final cached = force ? null : await CacheManager.getWarnings(language.name);
    if (cached != null) return cached;
    final warnings = await WarningsApi.fetch(language);
    await CacheManager.setWarnings(language.name, warnings);
    return warnings;
  }

  /// Undated warnings last.
  static int _newestFirst(Alert a, Alert b) {
    final (pa, pb) = (a.published, b.published);
    if (pa == null || pb == null) return pa == null ? (pb == null ? 0 : 1) : -1;
    return pb.compareTo(pa);
  }

  Future<void> markSeen(Alert warning) async {
    if (!_seen.add(warning.key)) return;
    await _persistSeen();
    notifyListeners();
  }

  Future<void> markAllSeen() async {
    final before = _seen.length;
    _seen.addAll(_warnings.map((warning) => warning.key));
    if (_seen.length == before) return;
    await _persistSeen();
    notifyListeners();
  }

  /// Writes the seen keys back, dropping any that are no longer in the feed so
  /// the list cannot grow without bound as warnings are lifted.
  Future<void> _persistSeen() async {
    final live = _warnings.map((warning) => warning.key).toSet();
    _seen = _seen.where(live.contains).toSet();
    await LocalStorageApi.setShownWarnings(_seen.toList());
  }
}
