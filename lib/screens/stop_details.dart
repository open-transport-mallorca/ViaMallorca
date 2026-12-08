import 'package:material_ui/material_ui.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/screens/emt_stop_details/emt_stop_details_view.dart';
import 'package:via_mallorca/screens/station_details/station_details_view.dart';

void openStopDetails(BuildContext context, Stop stop) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => switch (stop) {
        TibStop(:final station) => StationDetailsScreen(station: station),
        EmtPalmaStop(:final stop) => EmtStopDetailsScreen(stop: stop),
      },
    ),
  );
}
