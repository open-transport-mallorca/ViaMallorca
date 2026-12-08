import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:via_mallorca/components/map/map_preview.dart';
import 'package:via_mallorca/components/map/station_marker.dart';
import 'package:via_mallorca/models/stop.dart';

/// A [MapPreview] centred on a stop, marked with the same pin the main map
/// uses.
class StationMapPreview extends StatelessWidget {
  const StationMapPreview({
    super.key,
    required this.stop,
    required this.onTap,
  });

  final Stop stop;
  final VoidCallback onTap;

  static const double _pinSize = 48;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(stop.lat, stop.long);
    final scheme = Theme.of(context).colorScheme;

    return MapPreview(
      onTap: onTap,
      center: point,
      zoom: 16,
      layers: [
        MarkerLayer(
          markers: [
            Marker(
              width: _pinSize,
              height: _pinSize,
              alignment: Alignment.topCenter,
              point: point,
              child: StationMarker(
                color: switch (stop.operator) {
                  TransitOperator.tib => scheme.primary,
                  TransitOperator.emt => scheme.tertiary,
                },
                onColor: switch (stop.operator) {
                  TransitOperator.tib => scheme.onPrimary,
                  TransitOperator.emt => scheme.onTertiary,
                },
                size: _pinSize,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
