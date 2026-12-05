import 'package:mallorca_transit_services/mallorca_transit_services.dart';

extension EmtLineKey on EmtLine {
  /// For favourites, where TIB lines use their plain code.
  String get key => 'emt:$code';
}
