import 'package:flutter/widgets.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/lines_api.dart';
import 'package:via_mallorca/apis/transit.dart';
import 'package:via_mallorca/cache/cache_manager.dart';

/// Fetches both operators' service warnings.
class WarningsApi {
  /// The feed language closest to [locale].
  ///
  /// The operator publishes in four languages, which is fewer than the app
  /// supports, so French and Ukrainian fall back to English rather than to the
  /// Spanish the package would otherwise default to.
  static Language feedLanguage(Locale locale) {
    return switch (locale.languageCode) {
      'ca' => Language.ca,
      'es' => Language.es,
      'de' => Language.de,
      _ => Language.en,
    };
  }

  /// The current warnings, complete with their text and affected lines.
  static Future<List<TransitWarning>> fetch(Language language) =>
      tib.warnings.all(language: language);

  /// EMT's alerts, from cache when they're still fresh.
  ///
  /// Titles come in all four languages, but descriptions only in Catalan and
  /// Spanish, so English and German get Spanish ones.
  static Future<List<EmtAlert>> fetchEmt(Language language,
      {bool force = false}) async {
    final cached =
        force ? null : await CacheManager.getEmtAlerts(language.name);
    if (cached != null) return cached;
    final alerts = await emt.alerts.all(language: language);
    await CacheManager.setEmtAlerts(language.name, alerts);
    return alerts;
  }

  /// EMT's lines by [EmtLine.id], to read [EmtAlert.lineIds]. Empty if they
  /// can't be loaded.
  static Future<Map<int, EmtLine>> emtLines() async {
    try {
      return {for (final line in await LinesApi.emtLines()) line.id: line};
    } catch (e) {
      debugPrint('Could not load EMT lines for alerts: $e');
      return {};
    }
  }

  /// Line codes by [RouteLine.id], to read [TransitWarning.affectedLineIds].
  ///
  /// The rest of the app knows lines by code. Empty if the lines can't be
  /// loaded: the warnings are still worth showing without them.
  static Future<Map<int, String>> lineCodes() async {
    try {
      final lines = await LinesApi.tibLines();
      return {for (final line in lines) line.id: line.code};
    } catch (e) {
      debugPrint('Could not load line codes for warnings: $e');
      return {};
    }
  }
}
