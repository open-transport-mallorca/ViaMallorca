import 'package:flutter/widgets.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/local_storage.dart';
import 'package:via_mallorca/apis/warnings_api.dart';
import 'package:via_mallorca/cache/cache_manager.dart';

/// The operator's current service warnings, and which of them the user has
/// already read.
class WarningsProvider extends ChangeNotifier {
  List<TransitWarning> _warnings = const [];
  Map<int, String> _lineCodes = const {};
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

  List<TransitWarning> get warnings => _warnings;
  bool get isLoading => _isLoading;

  /// Whether the last attempt failed. The warnings list is advisory, so a
  /// failure is reported in place rather than thrown.
  bool get hasFailed => _hasFailed;

  /// How many warnings the user has not opened yet.
  int get unreadCount => _warnings.where(isUnread).length;

  /// Unread, and new since the user installed.
  ///
  /// A warning read on any device-language counts as read; one that predates
  /// the install baseline is never unread, so the pre-existing backlog does not
  /// badge. A warning with no publication date is treated as old, since there
  /// is no way to place it after the baseline.
  bool isUnread(TransitWarning warning) {
    if (_seen.contains(_seenKey(warning))) return false;
    final published = warning.published;
    final baseline = _baseline;
    return published != null && baseline != null && published.isAfter(baseline);
  }

  /// The id is the same in every language, so a warning read in one stays
  /// read after the app language changes.
  static String _seenKey(TransitWarning warning) => warning.id;

  /// The codes of the lines [warning] names, in the order given.
  ///
  /// Lines the app doesn't know, e.g. while the lines failed to load, are left
  /// out.
  List<String> affectedLines(TransitWarning warning) =>
      [...warning.affectedLineIds.map((id) => _lineCodes[id]).nonNulls];

  bool _affectsLine(TransitWarning warning, String lineCode) =>
      affectedLines(warning).contains(lineCode);

  /// The warnings naming [lineCode], newest first.
  List<TransitWarning> forLine(String lineCode) => forLines([lineCode]);

  /// The warnings naming any of [lineCodes], newest first.
  List<TransitWarning> forLines(Iterable<String> lineCodes) {
    final wanted = lineCodes.toSet();
    if (wanted.isEmpty) return const [];
    return _warnings
        .where((warning) => wanted.any((code) => _affectsLine(warning, code)))
        .toList();
  }

  /// Which of [lineCodes] have a warning against them, in the order given.
  List<String> warnedLines(Iterable<String> lineCodes) => lineCodes
      .toSet()
      .where((code) => _warnings.any((warning) => _affectsLine(warning, code)))
      .toList();

  /// Whether [warning] is unread and concerns one of [lineCodes].
  ///
  /// What the list highlights, for the same reason the badge counts it.
  bool isHighlighted(TransitWarning warning, Iterable<String> lineCodes) =>
      isUnread(warning) && lineCodes.any((code) => _affectsLine(warning, code));

  /// How many unread warnings name any of [lineCodes].
  ///
  /// What the app bar badge counts. Restricting it to the user's own lines is
  /// the difference between a useful nudge and a permanent unread marker: the
  /// operator publishes disruptions for the whole island, most of which will
  /// never concern any one passenger.
  int unreadCountForLines(Iterable<String> lineCodes) =>
      forLines(lineCodes).where(isUnread).length;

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

    try {
      final cached =
          force ? null : await CacheManager.getWarnings(language.name);
      final (warnings, lineCodes) = await (
        cached != null ? Future.value(cached) : WarningsApi.fetch(language),
        WarningsApi.lineCodes(),
      ).wait;
      _warnings = warnings;
      _lineCodes = lineCodes;
      _loadedLanguage = language;
      if (cached == null) {
        await CacheManager.setWarnings(language.name, warnings);
      }
    } catch (e) {
      debugPrint('Could not load service warnings: $e');
      _hasFailed = true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markSeen(TransitWarning warning) async {
    if (!_seen.add(_seenKey(warning))) return;
    await _persistSeen();
    notifyListeners();
  }

  Future<void> markAllSeen() async {
    final before = _seen.length;
    _seen.addAll(_warnings.map(_seenKey));
    if (_seen.length == before) return;
    await _persistSeen();
    notifyListeners();
  }

  /// Writes the seen keys back, dropping any that are no longer in the feed so
  /// the list cannot grow without bound as warnings are lifted.
  Future<void> _persistSeen() async {
    final live = _warnings.map(_seenKey).toSet();
    _seen = _seen.where(live.contains).toSet();
    await LocalStorageApi.setShownWarnings(_seen.toList());
  }
}
