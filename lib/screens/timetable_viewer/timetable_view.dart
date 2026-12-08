import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:via_mallorca/components/app_bar.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'timetable_viewmodel.dart';

class TimetableViewer extends StatelessWidget {
  const TimetableViewer({super.key, required this.lineCode, this.lineId});

  final String lineCode;

  /// Passed through to skip a lookup request; see [TimetableViewModel.lineId].
  final int? lineId;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => TimetableViewModel(lineCode, lineId: lineId),
      child: Consumer<TimetableViewModel>(
        builder: (context, viewModel, _) {
          return Scaffold(
            appBar: ViaAppBar(
              title:
                  "${AppLocalizations.of(context)!.timetableViewer} - $lineCode",
              actions: [
                IconButton(
                  icon: const Icon(Icons.download),
                  onPressed: () => viewModel.saveFile(context),
                ),
              ],
            ),
            body: SafeArea(
              child: viewModel.isLoading
                  ? const Center(
                      child: CircularProgressIndicator(strokeWidth: 6),
                    )
                  : viewModel.errorMessage != null
                      ? Center(
                          child: Text(
                            '${AppLocalizations.of(context)!.error}: ${viewModel.errorMessage}',
                            style: TextStyle(
                              fontSize: 24,
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        )
                      : viewModel.timetableUri == null
                          ? Center(
                              child: Text(
                                  AppLocalizations.of(context)!.noTimetable))
                          : Column(
                              children: [
                                if (viewModel.timetables.length > 1)
                                  _TimetableChips(viewModel: viewModel),
                                Expanded(
                                  child: SfPdfViewer.network(
                                    viewModel.timetableUri.toString(),
                                    key: ValueKey(viewModel.timetableUri),
                                  ),
                                ),
                              ],
                            ),
            ),
          );
        },
      ),
    );
  }
}

class _TimetableChips extends StatelessWidget {
  const _TimetableChips({required this.viewModel});

  final TimetableViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final format = DateFormat.MMMd(Localizations.localeOf(context).toString());
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        spacing: 8,
        children: [
          for (final timetable in viewModel.timetables)
            ChoiceChip(
              avatar: viewModel.isUpcoming(timetable)
                  ? const Icon(Icons.update, size: 18)
                  : null,
              label: Text(
                timetable.id == viewModel.current?.id
                    ? l10n.currentTimetable
                    : viewModel.isUpcoming(timetable)
                        ? l10n
                            .timetableFrom(format.format(timetable.startDate!))
                        : timetable.name,
              ),
              selected: timetable == viewModel.selected,
              onSelected: (_) => viewModel.select(timetable),
            ),
        ],
      ),
    );
  }
}
