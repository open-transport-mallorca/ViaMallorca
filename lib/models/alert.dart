import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/models/stop.dart';

/// A service warning of either operator.
sealed class Alert {
  const Alert();

  TransitOperator get operator;

  /// Unique across operators, and the same in every language.
  String get key;

  String get title;
  DateTime? get published;
  List<String> get paragraphs;
}

final class TibAlert extends Alert {
  final TransitWarning warning;

  const TibAlert(this.warning);

  @override
  TransitOperator get operator => TransitOperator.tib;

  @override
  String get key => warning.id;

  @override
  String get title => warning.title;

  @override
  DateTime? get published => warning.published;

  @override
  List<String> get paragraphs => warning.paragraphs;
}

final class EmtPalmaAlert extends Alert {
  final EmtAlert alert;

  const EmtPalmaAlert(this.alert);

  @override
  TransitOperator get operator => TransitOperator.emt;

  @override
  String get key => 'emt:${alert.id}';

  @override
  String get title => alert.title;

  @override
  DateTime? get published => alert.published;

  @override
  List<String> get paragraphs => [
        for (final paragraph in alert.description.split(RegExp(r'\n\s*\n')))
          if (paragraph.trim().isNotEmpty) paragraph.trim()
      ];
}
