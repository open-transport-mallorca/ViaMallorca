import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:via_mallorca/components/bottom_sheets/emt_stop/emt_stop_view.dart';
import 'package:via_mallorca/components/bottom_sheets/station/station_view.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/providers/map_provider.dart';

/// Opens [stop]'s departures over the map. [highlightedDepartureId] only
/// applies to TIB.
void showStopSheet(BuildContext context, Stop stop,
    {int? highlightedDepartureId}) {
  final sheet = showBottomSheet(
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(10.0)),
    ),
    context: context,
    builder: (_) => switch (stop) {
      TibStop(:final station) => StationSheet(
          station: station, highlightedDepartureId: highlightedDepartureId),
      EmtPalmaStop(:final stop) => EmtStopSheet(stop: stop),
    },
  );
  Provider.of<MapProvider>(context, listen: false).registerStationSheet(sheet);
}
