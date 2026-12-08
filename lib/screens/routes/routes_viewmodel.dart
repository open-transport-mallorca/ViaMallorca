import 'package:material_ui/material_ui.dart';
import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/lines_api.dart';
import 'package:via_mallorca/extensions/remove_punctuation.dart';
import 'package:via_mallorca/models/emt_line_key.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/providers/favorites_provider.dart';

/// Marks the start of a sector's run of routes in [RoutesViewModel.groupedRoutes].
///
/// [sector] is TIB's own value — a number like `"300"`, `"Metro"`, `"Tren"`,
/// or null for lines it files under nothing.
class SectorHeader {
  const SectorHeader(this.sector) : isEmt = false;

  /// Opens EMT's lines, which have no sectors.
  const SectorHeader.emt()
      : sector = null,
        isEmt = true;

  final String? sector;
  final bool isEmt;
}

class RoutesViewModel extends ChangeNotifier {
  final FavoritesProvider favoritesProvider;
  final TextEditingController searchController = TextEditingController();

  List<RouteLine> _cachedLines = [];
  List<EmtLine> _emtLines = [];
  bool _isLoading = true;
  bool onlyFavourites = false;

  /// `null` for every operator.
  TransitOperator? operator;

  RoutesViewModel(this.favoritesProvider) {
    _initialize();
    searchController.addListener(notifyListeners);
  }

  bool get isLoading => _isLoading;

  String get searchQuery => searchController.text;

  /// One operator failing to load leaves only its lines out.
  Future<void> _initialize() async {
    final (tibLines, emtLines) = await (
      LinesApi.tibLines().catchError((_) => <RouteLine>[]),
      LinesApi.emtLines().catchError((_) => <EmtLine>[]),
    ).wait;
    _cachedLines = tibLines;
    _emtLines = emtLines;

    _isLoading = false;
    notifyListeners();
  }

  void setOperator(TransitOperator? value) {
    operator = value;
    notifyListeners();
  }

  void toggleFavouritesFilter(bool value) {
    onlyFavourites = value;
    notifyListeners();
  }

  bool _matches(String code, String name, String key) {
    final query = searchController.text.toLowerCase().removePunctuation();
    bool has(String text) =>
        text.toLowerCase().removePunctuation().contains(query);
    return (!onlyFavourites ||
            favoritesProvider.favoriteRoutes.contains(key)) &&
        (query.isEmpty || has(code) || has(name));
  }

  List<RouteLine> get filteredRoutes => operator == TransitOperator.emt
      ? const []
      : _cachedLines
          .where((line) => _matches(line.code, line.name, line.code))
          .toList();

  List<EmtLine> get filteredEmtLines => operator == TransitOperator.tib
      ? const []
      : _emtLines
          .where((line) => _matches(line.code, line.name, line.key))
          .toList();

  /// TIB's [filteredRoutes] and then [filteredEmtLines], laid out for a flat
  /// list with a [SectorHeader] opening each group.
  ///
  /// TIB files every line under a sector, which splits an otherwise
  /// undifferentiated list of 80-odd routes into a handful of runs.
  List<Object> get groupedRoutes {
    final bySector = <String?, List<RouteLine>>{};
    for (final route in filteredRoutes) {
      bySector.putIfAbsent(route.sector, () => []).add(route);
    }
    final emtLines = filteredEmtLines;

    final sectors = bySector.keys.toList()
      ..sort((a, b) {
        final rankA = _sectorRank(a);
        final rankB = _sectorRank(b);
        if (rankA != rankB) return rankA.compareTo(rankB);
        final numA = int.tryParse(a ?? '');
        final numB = int.tryParse(b ?? '');
        if (numA != null && numB != null) return numA.compareTo(numB);
        return (a ?? '').compareTo(b ?? '');
      });

    return [
      for (final sector in sectors) ...[
        SectorHeader(sector),
        ...bySector[sector]!,
      ],
      if (emtLines.isNotEmpty) ...[
        const SectorHeader.emt(),
        ...emtLines,
      ],
    ];
  }

  /// Numbered sectors first, then the rail modes, then anything unfiled.
  static int _sectorRank(String? sector) {
    if (sector == null) return 3;
    if (int.tryParse(sector) != null) return 0;
    if (sector == 'Metro') return 1;
    if (sector == 'Tren') return 2;
    return 3;
  }

  @override
  void dispose() {
    searchController.removeListener(notifyListeners);
    searchController.dispose();
    super.dispose();
  }
}
