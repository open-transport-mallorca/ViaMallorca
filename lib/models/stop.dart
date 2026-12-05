import 'package:mallorca_transit_services/mallorca_transit_services.dart';

enum TransitOperator { tib, emt }

/// A stop of either operator.
sealed class Stop {
  const Stop();

  TransitOperator get operator;

  /// Unique across operators, e.g. for favourites. TIB's is its plain code,
  /// so favourites saved before EMT was added still match.
  String get key;

  /// Shown at the stop.
  String get code;

  String get name;
  double get lat;
  double get long;

  @override
  bool operator ==(Object other) => other is Stop && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

final class TibStop extends Stop {
  final Station station;

  const TibStop(this.station);

  @override
  TransitOperator get operator => TransitOperator.tib;

  @override
  String get key => station.code;

  @override
  String get code => station.code;

  @override
  String get name => station.name;

  @override
  double get lat => station.lat;

  @override
  double get long => station.long;
}

final class EmtPalmaStop extends Stop {
  final EmtStop stop;

  const EmtPalmaStop(this.stop);

  @override
  TransitOperator get operator => TransitOperator.emt;

  @override
  String get key => 'emt:${stop.id}';

  @override
  String get code => '${stop.id}';

  @override
  String get name => stop.name;

  @override
  double get lat => stop.lat;

  @override
  double get long => stop.long;
}
