import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';

/// Cache manager for the app.
///
/// This class is used to cache data in the app.
/// as some data is not updated frequently, it is better to cache it.
/// Spanish servers are notoriously unstable and slow, so caching data
/// is a good idea.
class CacheManager {
  static SharedPreferences? _prefs;

  /// Bumped whenever a cached model gains fields the app relies on, so that
  /// entries written by an older version are dropped instead of silently
  /// reading back as null until they expire.
  ///
  /// v2: mallorca_transit_services 2.4.0 added `pickupType`/`dropoffType` to
  /// [Station], which the departures list uses to flag discharge-only stops.
  /// v3: line details are stored once under [_linePrefix] and referenced by
  /// station, instead of a full copy per station.
  /// v4: mallorca_transit_services 2.4.1 added `town` to [Station], which the
  /// route timeline groups stops by.
  /// v5: 2.5.0 added `sector`/`startDate`/`entityId` to [RouteLine] and
  /// `description`/`lineId` to [Subline], none of which are in entries written
  /// by earlier versions.
  /// v6: mallorca_transit_services 3.0.0 changed the JSON of every model, and
  /// warnings and news now come from TIB's JSON API instead of RSS.
  static const int _schemaVersion = 6;

  static const String _schemaVersionKey = 'cache_schema_version';

  /// A single line, with its sublines and their stops.
  static const String _linePrefix = 'line_';

  /// The line codes serving a station - a reference list, not the lines.
  static const String _stationLinesPrefix = 'station_lines_';

  /// The lines serving an EMT stop, in full: EMT's lines are few and small.
  static const String _emtStopLinesPrefix = 'emt_stop_lines_';

  /// Line composition at a stop changes far less often than the lines
  /// themselves, so the reference list outlives the details it points at.
  static const Duration _stationLinesTtl = Duration(days: 7);

  static const Duration _lineTtl = Duration(days: 2);

  /// Service warnings, per feed language.
  static const String _warningsPrefix = 'warnings_';

  /// EMT's alerts, per language, kept as long as TIB's warnings.
  static const String _emtAlertsPrefix = 'emt_alerts_';

  /// Short, because a warning the user is shown after it has been lifted is
  /// worse than one that arrives a few minutes late.
  static const Duration _warningsTtl = Duration(minutes: 30);

  /// News, per feed language.
  static const String _newsPrefix = 'news_';

  /// Longer than warnings: news is not time-critical, so a stale-by-an-hour
  /// article list is fine, and the feed carries fifty items.
  static const Duration _newsTtl = Duration(hours: 6);

  /// Initialize the cache manager.
  ///
  /// This method should be called before any other method in this class.
  /// Usually called in the main method.
  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    await _migrate();
    await _pruneExpired();
  }

  /// Drops the whole cache when it was written under an older schema.
  static Future<void> _migrate() async {
    final prefs = _prefs;
    if (prefs == null) return;
    if ((prefs.getInt(_schemaVersionKey) ?? 1) == _schemaVersion) return;
    await clearCache();
    await prefs.setInt(_schemaVersionKey, _schemaVersion);
  }

  /// Deletes cached lines whose expiry has passed.
  ///
  /// Reads only ever skip expired entries, so without this they would sit in
  /// the preferences file forever - the whole file is parsed into memory on
  /// first access, so dead entries cost startup time on every launch.
  static Future<void> _pruneExpired() async {
    final prefs = _prefs;
    if (prefs == null) return;
    final now = DateTime.now();
    for (final key in prefs.getKeys().toList()) {
      if (!key.startsWith('expiry_$_linePrefix') &&
          !key.startsWith('expiry_$_stationLinesPrefix') &&
          !key.startsWith('expiry_$_emtStopLinesPrefix') &&
          !key.startsWith('expiry_$_warningsPrefix') &&
          !key.startsWith('expiry_$_emtAlertsPrefix') &&
          !key.startsWith('expiry_$_newsPrefix')) {
        continue;
      }
      final expiry = DateTime.tryParse(prefs.getString(key) ?? '');
      if (expiry == null || expiry.isAfter(now)) continue;
      await prefs.remove(key);
      await prefs.remove(key.substring('expiry_'.length));
    }
  }

  /// Get the expiry date for a specific resource.
  ///
  /// This method returns the expiry date of the specific resource cache.
  /// If the cache is expired, the data should be fetched again.
  /// If the expiry date is not set, it is assumed that the cache is expired.
  ///
  /// [resourceName] is the name of the resource, e.g., 'stations', 'lines', or 'lines_123'.
  static Future<DateTime> getExpiry(String resourceName) async {
    final String? expiry = _prefs?.getString('expiry_$resourceName');
    if (expiry != null) {
      return DateTime.parse(expiry);
    }
    return DateTime.now().subtract(
        const Duration(days: 1)); // Return a past date to force refresh
  }

  /// Set the expiry date for a specific resource.
  ///
  /// This method sets the expiry date of the specific resource cache.
  ///
  /// [resourceName] is the name of the resource, e.g., 'stations', 'lines', or 'lines_123'.
  /// [expiry] is the DateTime when the cache should expire.
  static Future<void> setExpiry(String resourceName, DateTime expiry) async {
    await _prefs?.setString('expiry_$resourceName', expiry.toIso8601String());
  }

  /// Get all stations from the cache.
  /// Only returns the overview of the stations.
  /// Not the lines that go through them.
  static Future<List<Station>> getAllStations() async {
    List<Station> stations = [];
    const String resourceName = 'stations';
    bool shouldRefresh =
        (await getExpiry(resourceName)).isBefore(DateTime.now());
    if (shouldRefresh) {
      return [];
    }
    final List<String>? data = _prefs?.getStringList(resourceName);
    if (data != null) {
      try {
        for (var station in data) {
          stations.add(Station.fromJson(jsonDecode(station)));
        }
      } catch (_) {
        // Cached data is incompatible (e.g. station.code migrated from int to
        // String). Clear and force a fresh fetch.
        await _prefs?.remove(resourceName);
        await _prefs?.remove('expiry_$resourceName');
        return [];
      }
    }
    return stations;
  }

  /// Set all stations in the cache.
  /// Only the overview of the stations.
  static Future<void> setAllStations(List<Station> stations) async {
    const String resourceName = 'stations';
    List<String> data = [];
    for (var station in stations) {
      data.add(jsonEncode(station.toJson()));
    }
    await _prefs?.setStringList(resourceName, data);
    DateTime expiry = DateTime.now().add(const Duration(days: 2));
    await setExpiry(resourceName, expiry);
  }

  /// All of EMT's stops, or an empty list when absent or stale.
  static Future<List<EmtStop>> getEmtStops() async {
    const String resourceName = 'emt_stops';
    if ((await getExpiry(resourceName)).isBefore(DateTime.now())) {
      return [];
    }
    final data = _prefs?.getStringList(resourceName);
    if (data == null) return [];
    try {
      return data.map((stop) => EmtStop.fromJson(jsonDecode(stop))).toList();
    } catch (_) {
      await _prefs?.remove(resourceName);
      await _prefs?.remove('expiry_$resourceName');
      return [];
    }
  }

  static Future<void> setEmtStops(List<EmtStop> stops) async {
    const String resourceName = 'emt_stops';
    await _prefs?.setStringList(
        resourceName, stops.map((stop) => jsonEncode(stop.toJson())).toList());
    await setExpiry(resourceName, DateTime.now().add(const Duration(days: 2)));
  }

  /// The lines serving the EMT stop with [stopId], or null when absent or
  /// stale.
  static Future<List<EmtLine>?> getEmtStopLines(int stopId) async {
    final String resourceName = '$_emtStopLinesPrefix$stopId';
    if ((await getExpiry(resourceName)).isBefore(DateTime.now())) {
      return null;
    }
    final data = _prefs?.getStringList(resourceName);
    if (data == null) return null;
    try {
      return data.map((line) => EmtLine.fromJson(jsonDecode(line))).toList();
    } catch (_) {
      await _prefs?.remove(resourceName);
      await _prefs?.remove('expiry_$resourceName');
      return null;
    }
  }

  static Future<void> setEmtStopLines(int stopId, List<EmtLine> lines) async {
    final String resourceName = '$_emtStopLinesPrefix$stopId';
    await _prefs?.setStringList(
        resourceName, lines.map((line) => jsonEncode(line.toJson())).toList());
    await setExpiry(resourceName, DateTime.now().add(_stationLinesTtl));
  }

  /// The codes of the lines that pass through a station, or null when that
  /// list is absent or stale.
  ///
  /// This is only the reference list - call [getLine] for each code to get the
  /// lines themselves. The [stationCode] is the `code` (not `id`) of the
  /// station.
  static Future<List<String>?> getStationLineCodes(String stationCode) async {
    final String resourceName = '$_stationLinesPrefix$stationCode';
    if ((await getExpiry(resourceName)).isBefore(DateTime.now())) {
      return null;
    }
    return _prefs?.getStringList(resourceName);
  }

  /// A single cached line with its sublines, or null when absent or stale.
  ///
  /// Lines are stored once and shared by every station they serve, so a line
  /// cached while viewing one stop is a hit at all the others.
  static Future<RouteLine?> getLine(String lineCode) async {
    final String resourceName = '$_linePrefix$lineCode';
    if ((await getExpiry(resourceName)).isBefore(DateTime.now())) {
      return null;
    }
    final data = _prefs?.getString(resourceName);
    if (data == null) return null;
    try {
      return RouteLine.fromJson(jsonDecode(data));
    } catch (_) {
      // Unreadable entry (e.g. written by an older model). Drop it so the
      // caller refetches instead of failing.
      await _prefs?.remove(resourceName);
      await _prefs?.remove('expiry_$resourceName');
      return null;
    }
  }

  /// Store a single line, shared across every station it serves.
  static Future<void> setLine(RouteLine line) async {
    final String resourceName = '$_linePrefix${line.code}';
    await _prefs?.setString(resourceName, jsonEncode(line.toJson()));
    await setExpiry(resourceName, DateTime.now().add(_lineTtl));
  }

  /// Store the lines that pass through a station.
  ///
  /// Writes one shared copy of each line plus a short list of line codes for
  /// the station, so a line serving many stops is held once rather than once
  /// per stop. The [stationCode] is the `code` (not `id`) of the station.
  static Future<void> setLines(
      String stationCode, List<RouteLine> lines) async {
    for (final line in lines) {
      await setLine(line);
    }
    final String resourceName = '$_stationLinesPrefix$stationCode';
    await _prefs?.setStringList(
        resourceName, lines.map((line) => line.code).toList());
    await setExpiry(resourceName, DateTime.now().add(_stationLinesTtl));
  }

  /// Get all lines from the cache.
  /// Doesn't contain the stations that the lines go through.
  static Future<List<RouteLine>> getAllLines() async {
    const String resourceName = 'lines';
    if ((await getExpiry(resourceName)).isBefore(DateTime.now())) {
      return [];
    }
    List<RouteLine> lines = [];
    final List<String>? data = _prefs?.getStringList(resourceName);
    if (data != null) {
      for (var line in data) {
        lines.add(RouteLine.fromJson(jsonDecode(line)));
      }
    }
    return lines;
  }

  /// Set all lines in the cache.
  /// Doesn't contain the stations that the lines go through.
  static Future<void> setAllLines(List<RouteLine> lines) async {
    const String resourceName = 'lines';
    List<String> data = [];
    for (var line in lines) {
      data.add(jsonEncode(line.toJson()));
    }
    await _prefs?.setStringList(resourceName, data);
    DateTime expiry = DateTime.now().add(const Duration(days: 2));
    await setExpiry(resourceName, expiry);
  }

  /// All of EMT's lines, or an empty list when absent or stale.
  static Future<List<EmtLine>> getEmtLines() async {
    const String resourceName = 'emt_lines';
    if ((await getExpiry(resourceName)).isBefore(DateTime.now())) {
      return [];
    }
    final data = _prefs?.getStringList(resourceName);
    if (data == null) return [];
    try {
      return data.map((line) => EmtLine.fromJson(jsonDecode(line))).toList();
    } catch (_) {
      await _prefs?.remove(resourceName);
      await _prefs?.remove('expiry_$resourceName');
      return [];
    }
  }

  static Future<void> setEmtLines(List<EmtLine> lines) async {
    const String resourceName = 'emt_lines';
    await _prefs?.setStringList(
        resourceName, lines.map((line) => jsonEncode(line.toJson())).toList());
    await setExpiry(resourceName, DateTime.now().add(_lineTtl));
  }

  /// The cached service warnings for [language], or null when absent or stale.
  static Future<List<TransitWarning>?> getWarnings(String language) async {
    final String resourceName = '$_warningsPrefix$language';
    if ((await getExpiry(resourceName)).isBefore(DateTime.now())) {
      return null;
    }
    final data = _prefs?.getStringList(resourceName);
    if (data == null) return null;
    try {
      return data
          .map((warning) => TransitWarning.fromJson(jsonDecode(warning)))
          .toList();
    } catch (_) {
      await _prefs?.remove(resourceName);
      await _prefs?.remove('expiry_$resourceName');
      return null;
    }
  }

  /// Stores the service warnings for [language].
  static Future<void> setWarnings(
      String language, List<TransitWarning> warnings) async {
    final String resourceName = '$_warningsPrefix$language';
    await _prefs?.setStringList(
        resourceName, warnings.map((w) => jsonEncode(w.toJson())).toList());
    await setExpiry(resourceName, DateTime.now().add(_warningsTtl));
  }

  /// The cached EMT alerts for [language], or null when absent or stale.
  static Future<List<EmtAlert>?> getEmtAlerts(String language) async {
    final String resourceName = '$_emtAlertsPrefix$language';
    if ((await getExpiry(resourceName)).isBefore(DateTime.now())) {
      return null;
    }
    final data = _prefs?.getStringList(resourceName);
    if (data == null) return null;
    try {
      return data.map((alert) => EmtAlert.fromJson(jsonDecode(alert))).toList();
    } catch (_) {
      await _prefs?.remove(resourceName);
      await _prefs?.remove('expiry_$resourceName');
      return null;
    }
  }

  static Future<void> setEmtAlerts(
      String language, List<EmtAlert> alerts) async {
    final String resourceName = '$_emtAlertsPrefix$language';
    await _prefs?.setStringList(
        resourceName, alerts.map((a) => jsonEncode(a.toJson())).toList());
    await setExpiry(resourceName, DateTime.now().add(_warningsTtl));
  }

  /// The cached news for [language], or null when absent or stale.
  static Future<List<TransitNews>?> getNews(String language) async {
    final String resourceName = '$_newsPrefix$language';
    if ((await getExpiry(resourceName)).isBefore(DateTime.now())) {
      return null;
    }
    final data = _prefs?.getStringList(resourceName);
    if (data == null) return null;
    try {
      return data
          .map((news) => TransitNews.fromJson(jsonDecode(news)))
          .toList();
    } catch (_) {
      await _prefs?.remove(resourceName);
      await _prefs?.remove('expiry_$resourceName');
      return null;
    }
  }

  /// Stores the news for [language].
  static Future<void> setNews(String language, List<TransitNews> news) async {
    final String resourceName = '$_newsPrefix$language';
    await _prefs?.setStringList(
        resourceName, news.map((n) => jsonEncode(n.toJson())).toList());
    await setExpiry(resourceName, DateTime.now().add(_newsTtl));
  }

  /// Clear the cache. Remove all cached data.
  /// The data will be fetched again when needed.
  ///
  /// Used for debugging purposes. Not recommended for production.
  static Future<void> clearCache() async {
    final prefs = _prefs;
    if (prefs == null) return;

    // Get all keys
    final keys = prefs.getKeys();

    // Remove all stations and lines data
    await prefs.remove('stations');
    await prefs.remove('emt_stops');
    await prefs.remove('emt_lines');

    // Remove all line-specific data, including the pre-v3 per-station copies.
    for (final key in keys) {
      if (key.startsWith('lines_') ||
          key.startsWith(_linePrefix) ||
          key.startsWith(_stationLinesPrefix) ||
          key.startsWith(_emtStopLinesPrefix) ||
          key.startsWith(_warningsPrefix) ||
          key.startsWith(_emtAlertsPrefix) ||
          key.startsWith(_newsPrefix) ||
          key == 'lines' ||
          key.startsWith('expiry_')) {
        await prefs.remove(key);
      }
    }
  }
}
