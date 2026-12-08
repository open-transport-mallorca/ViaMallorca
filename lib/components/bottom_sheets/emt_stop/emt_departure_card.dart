import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';

class EmtDepartureCard extends StatelessWidget {
  const EmtDepartureCard({super.key, required this.departure, this.lineColor});

  final EmtDeparture departure;

  /// `null` while the stop's lines are loading.
  final Color? lineColor;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final minutes = departure.arrival.difference(DateTime.now()).inMinutes;
    final arrival = departure.atStop
        ? l10n.atStop
        : departure.arriving || minutes <= 0
            ? l10n.arrivingIn(0)
            : '${l10n.arrivingIn(minutes)} '
                '(${DateFormat.Hm().format(departure.arrival)})';

    return Card(
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          spacing: 12,
          children: [
            EmtLineBadge(code: departure.lineCode, color: lineColor),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    departure.destination,
                    style: TextStyle(fontSize: 20, color: scheme.onSurface),
                  ),
                  Text(
                    arrival,
                    style: TextStyle(
                      fontSize: 14,
                      color: departure.atStop || departure.arriving
                          ? scheme.tertiary
                          : scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              l10n.busNumber(departure.busNumber),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Falls back to the theme while the line's colour isn't known.
class EmtLineBadge extends StatelessWidget {
  const EmtLineBadge({super.key, required this.code, this.color, this.onTap});

  final String code;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = color ?? scheme.tertiaryContainer;
    final foreground = color == null
        ? scheme.onTertiaryContainer
        : ThemeData.estimateBrightnessForColor(background) == Brightness.dark
            ? Colors.white
            : Colors.black;
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 40),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text(
            code,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold, color: foreground),
          ),
        ),
      ),
    );
  }
}
