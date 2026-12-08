import 'package:material_ui/material_ui.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:via_mallorca/apis/stops_api.dart';
import 'package:via_mallorca/components/bottom_sheets/emt_stop/emt_departure_card.dart';
import 'package:via_mallorca/screens/emt_line_details/emt_line_details_view.dart';

/// The lines serving an EMT stop, as badges in their colours.
class EmtStopLines extends StatefulWidget {
  const EmtStopLines({super.key, required this.stopId});

  final int stopId;

  @override
  State<EmtStopLines> createState() => _EmtStopLinesState();
}

class _EmtStopLinesState extends State<EmtStopLines> {
  late final Future<List<EmtLine>> _lines =
      StopsApi.emtStopLines(widget.stopId);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<EmtLine>>(
      future: _lines,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Skeletonizer(child: EmtLineBadge(code: '00'));
        }
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final line in snapshot.data ?? <EmtLine>[])
              EmtLineBadge(
                code: line.code,
                color: Color(line.color),
                onTap: () => openEmtLineDetails(context, line),
              ),
          ],
        );
      },
    );
  }
}
