import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:via_mallorca/apis/transit.dart';
import 'package:via_mallorca/components/app_bar.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'package:via_mallorca/models/alert.dart';
import 'package:via_mallorca/providers/favorites_provider.dart';
import 'package:via_mallorca/providers/warnings_provider.dart';
import 'package:via_mallorca/screens/warnings/warning_pdf_view.dart';

class WarningsScreen extends StatefulWidget {
  const WarningsScreen({super.key, this.lineFilter});

  final List<String>? lineFilter;

  @override
  State<WarningsScreen> createState() => _WarningsScreenState();
}

class _WarningsScreenState extends State<WarningsScreen> {
  /// Per-warning overrides on top of [_expandedByDefault].
  final Map<String, bool> _expanded = {};

  bool get _expandedByDefault => widget.lineFilter != null;

  bool _isExpanded(Alert warning) =>
      _expanded[warning.key] ?? _expandedByDefault;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<WarningsProvider>().load(Localizations.localeOf(context));
    });
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final filter = widget.lineFilter;
    return Consumer<WarningsProvider>(
      builder: (context, provider, _) {
        final warnings =
            filter == null ? provider.warnings : provider.forLines(filter);
        return Scaffold(
          appBar: ViaAppBar(
            title: filter == null
                ? localizations.warnings
                : localizations.warningsForLine(filter
                    .map((key) => key.replaceFirst('emt:', ''))
                    .join(', ')),
            actions: [
              if (provider.unreadCount > 0)
                IconButton(
                  tooltip: localizations.markAllRead,
                  onPressed: provider.markAllSeen,
                  icon: const Icon(Icons.done_all),
                ),
            ],
          ),
          body: SafeArea(
            child: RefreshIndicator(
              onRefresh: () =>
                  provider.load(Localizations.localeOf(context), force: true),
              child: _body(context, provider, warnings),
            ),
          ),
        );
      },
    );
  }

  Widget _body(
      BuildContext context, WarningsProvider provider, List<Alert> warnings) {
    final localizations = AppLocalizations.of(context)!;

    if (provider.isLoading && warnings.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (warnings.isEmpty) {
      return ListView(
        children: [
          SizedBox(height: MediaQuery.sizeOf(context).height * 0.25),
          Icon(
            provider.hasFailed ? Icons.cloud_off : Icons.check_circle_outline,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            provider.hasFailed
                ? localizations.warningsFailed
                : localizations.noWarnings,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      );
    }

    final favourites =
        context.watch<FavoritesProvider>().favoriteRoutes.toSet();

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: warnings.length,
      itemBuilder: (context, index) {
        final warning = warnings[index];
        return _WarningCard(
          warning: warning,
          lines: switch (warning) {
            TibAlert() => [
                for (final code in provider.affectedLines(warning)) (code, null)
              ],
            EmtPalmaAlert() => [
                for (final line in provider.affectedEmtLines(warning))
                  (line.code, Color(line.color))
              ],
          },
          isHighlighted: provider.isHighlighted(warning, favourites),
          isExpanded: _isExpanded(warning),
          onToggle: () {
            final expanding = !_isExpanded(warning);
            if (expanding) provider.markSeen(warning);
            setState(() => _expanded[warning.key] = expanding);
          },
        );
      },
    );
  }
}

String _warningTitle(Alert warning) {
  final title = warning.title.trim();
  return title.isEmpty && warning is TibAlert
      ? warning.warning.link.toString()
      : title;
}

class _WarningCard extends StatelessWidget {
  const _WarningCard({
    required this.warning,
    required this.lines,
    required this.isHighlighted,
    required this.isExpanded,
    required this.onToggle,
  });

  final Alert warning;

  /// Codes, with the line's colour where the operator has one.
  final List<(String, Color?)> lines;

  final bool isHighlighted;

  final bool isExpanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final published = warning.published;
    return Card(
      color: theme.colorScheme.surfaceContainerHigh,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: 10),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: isHighlighted
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _warningTitle(warning),
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: isHighlighted
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            warning.operator.name.toUpperCase(),
                            if (published != null)
                              // The package returns UTC; these are local
                              // events.
                              DateFormat.yMMMd(Localizations.localeOf(context)
                                      .toString())
                                  .format(published.toLocal()),
                          ].join(' · '),
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant),
                        ),
                        if (lines.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final (code, color) in lines)
                                _LineChip(code, color: color)
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              AnimatedCrossFade(
                duration: const Duration(milliseconds: 200),
                sizeCurve: Curves.easeOut,
                crossFadeState: isExpanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                firstChild: const SizedBox(width: double.infinity),
                secondChild: _WarningBody(warning: warning),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WarningBody extends StatelessWidget {
  const _WarningBody({required this.warning});

  final Alert warning;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final paragraphs = warning.paragraphs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Divider(height: 1, color: theme.colorScheme.outlineVariant),
        const SizedBox(height: 12),
        if (paragraphs.isEmpty)
          // Some warnings are only a title and the attached notice.
          Text(
            localizations.warningDetailUnavailable,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          )
        else
          Text(paragraphs.join('\n\n'), style: theme.textTheme.bodyMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            // Most warnings attach a notice PDF - often a stop map - which is
            // the part the description text cannot convey.
            ...switch (warning) {
              TibAlert(:final warning) => [
                  if (warning.documentUrl case final url?)
                    _NoticeButton(
                      title: _warningTitle(this.warning),
                      url: url.toString(),
                    ),
                  TextButton.icon(
                    onPressed: () => launchUrl(warning.link,
                        mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text(localizations.openInBrowser),
                  ),
                ],
              // EMT's attachments need its token, so they're downloaded rather
              // than opened by URL, and its alerts have no page to open.
              EmtPalmaAlert(:final alert) => [
                  for (final id in alert.attachmentIds)
                    _NoticeButton(
                      title: _warningTitle(warning),
                      bytes: () => emt.alerts.attachment(alert, id),
                    ),
                ],
            },
          ],
        ),
      ],
    );
  }
}

class _NoticeButton extends StatelessWidget {
  const _NoticeButton({required this.title, this.url, this.bytes});

  final String title;
  final String? url;
  final Future<Uint8List?> Function()? bytes;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              WarningPdfScreen(title: title, url: url, bytes: bytes),
        ),
      ),
      icon: const Icon(Icons.picture_as_pdf, size: 18),
      label: Text(AppLocalizations.of(context)!.viewNotice),
    );
  }
}

class _LineChip extends StatelessWidget {
  const _LineChip(this.line, {this.color});

  final String line;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = color ?? scheme.secondaryContainer;
    final foreground = color == null
        ? scheme.onSecondaryContainer
        : ThemeData.estimateBrightnessForColor(background) == Brightness.dark
            ? Colors.white
            : Colors.black;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        line,
        style: TextStyle(fontSize: 12, color: foreground),
      ),
    );
  }
}
