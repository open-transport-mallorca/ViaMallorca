import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:via_mallorca/components/app_bar.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';

/// Shows the PDF at [url], or the one [bytes] downloads.
class WarningPdfScreen extends StatefulWidget {
  const WarningPdfScreen({super.key, required this.title, this.url, this.bytes})
      : assert((url == null) != (bytes == null));

  final String title;
  final String? url;
  final Future<Uint8List?> Function()? bytes;

  @override
  State<WarningPdfScreen> createState() => _WarningPdfScreenState();
}

class _WarningPdfScreenState extends State<WarningPdfScreen> {
  late final Future<Uint8List?>? _bytes = widget.bytes?.call();

  @override
  Widget build(BuildContext context) {
    final url = widget.url;
    return Scaffold(
      appBar: ViaAppBar(
        title: widget.title,
        actions: [
          if (url != null)
            IconButton(
              icon: const Icon(Icons.open_in_new),
              onPressed: () => launchUrl(Uri.parse(url),
                  mode: LaunchMode.externalApplication),
            ),
        ],
      ),
      body: SafeArea(
        child: url != null
            ? SfPdfViewer.network(url)
            : FutureBuilder<Uint8List?>(
                future: _bytes,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final bytes = snapshot.data;
                  if (bytes == null) {
                    return Center(
                        child: Text(AppLocalizations.of(context)!.error));
                  }
                  return SfPdfViewer.memory(bytes);
                },
              ),
      ),
    );
  }
}
