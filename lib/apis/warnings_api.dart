import 'package:flutter/widgets.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/transit.dart';
import 'package:via_mallorca/cache/cache_manager.dart';

/// Fetches the operator's service warnings.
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

  /// Line codes by [RouteLine.id], to read [TransitWarning.affectedLineIds].
  ///
  /// The rest of the app knows lines by code. Empty if the lines can't be
  /// loaded: the warnings are still worth showing without them.
  static Future<Map<int, String>> lineCodes() async {
    try {
      var lines = await CacheManager.getAllLines();
      if (lines.isEmpty) {
        lines = await tib.lines.all();
        await CacheManager.setAllLines(lines);
      }
      return {for (final line in lines) line.id: line.code};
    } catch (e) {
      debugPrint('Could not load line codes for warnings: $e');
      return {};
    }
  }
}
