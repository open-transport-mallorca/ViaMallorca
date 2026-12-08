import 'package:material_ui/material_ui.dart';
import 'package:via_mallorca/apis/stops_api.dart';
import 'package:via_mallorca/extensions/remove_punctuation.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/providers/favorites_provider.dart';

class StationsViewModel extends ChangeNotifier {
  final FavoritesProvider favoritesProvider;

  final TextEditingController searchController = TextEditingController();
  List<Stop> stops = [];
  bool onlyFavourites = false;

  /// `null` for every operator.
  TransitOperator? operator;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  StationsViewModel(this.favoritesProvider) {
    searchController.addListener(notifyListeners);
  }

  Future<void> loadStations() async {
    stops = await StopsApi.all();
    _isLoading = false;
    notifyListeners();
  }

  void toggleFavouritesFilter(bool value) {
    onlyFavourites = value;
    notifyListeners();
  }

  void setOperator(TransitOperator? value) {
    operator = value;
    notifyListeners();
  }

  List<Stop> get filteredStations {
    final query = searchController.text.toLowerCase().removePunctuation();
    final favourites = favoritesProvider.favoriteStations.toSet();
    return [
      for (final stop in stops)
        if ((operator == null || stop.operator == operator) &&
            (!onlyFavourites || favourites.contains(stop.key)) &&
            (query.isEmpty || _matches(stop, query)))
          stop
    ];
  }

  static bool _matches(Stop stop, String query) {
    bool has(String? text) =>
        text?.toLowerCase().removePunctuation().contains(query) ?? false;
    return has(stop.name) ||
        has(stop.code) ||
        (stop is TibStop && has(stop.station.ref));
  }

  @override
  void dispose() {
    searchController.removeListener(notifyListeners);
    searchController.dispose();
    super.dispose();
  }
}
