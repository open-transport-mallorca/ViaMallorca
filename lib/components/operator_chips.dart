import 'package:material_ui/material_ui.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'package:via_mallorca/models/stop.dart';

/// All / TIB / EMT. [selected] is `null` for all.
class OperatorChips extends StatelessWidget {
  const OperatorChips(
      {super.key, required this.selected, required this.onSelected});

  final TransitOperator? selected;
  final ValueChanged<TransitOperator?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        ChoiceChip.elevated(
          label: Text(AppLocalizations.of(context)!.all),
          selected: selected == null,
          onSelected: (_) => onSelected(null),
        ),
        for (final operator in TransitOperator.values)
          ChoiceChip.elevated(
            label: Text(operator.name.toUpperCase()),
            selected: selected == operator,
            onSelected: (_) => onSelected(operator),
          ),
      ],
    );
  }
}
