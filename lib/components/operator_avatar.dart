import 'package:material_ui/material_ui.dart';
import 'package:via_mallorca/models/stop.dart';

/// Tells the operators apart in lists, in the colours of their map pins.
class OperatorAvatar extends StatelessWidget {
  const OperatorAvatar({super.key, required this.operator});

  final TransitOperator operator;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (operator) {
      TransitOperator.tib => (
          scheme.primaryContainer,
          scheme.onPrimaryContainer
        ),
      TransitOperator.emt => (
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer
        ),
    };
    return CircleAvatar(
      radius: 18,
      backgroundColor: background,
      child: Icon(Icons.directions_bus, size: 20, color: foreground),
    );
  }
}
