import 'package:material_ui/material_ui.dart';
import 'package:quick_actions/quick_actions.dart';
import 'package:via_mallorca/apis/local_storage.dart';
import 'package:via_mallorca/cache/cache_manager.dart';
import 'package:via_mallorca/models/stop.dart';

class FavoritesProvider extends ChangeNotifier {
  final List<String> _favoriteStations = [];
  List<String> get favoriteStations => _favoriteStations;

  final List<String> _favoriteRoutes = [];
  List<String> get favoriteRoutes => _favoriteRoutes;

  final QuickActions _quickActions = QuickActions();

  FavoritesProvider() {
    _loadFavoriteStations();
    _loadFavoriteRoutes();
  }

  Future<void> setQuickTiles() async {
    final names = {
      for (final station in await CacheManager.getAllStations())
        TibStop(station).key: station.name,
      for (final stop in await CacheManager.getEmtStops())
        EmtPalmaStop(stop).key: stop.name,
    };
    final shortcuts = [
      for (final key in _favoriteStations.reversed.take(4))
        if (names[key] case final name?)
          ShortcutItem(
            type: 'station_$key',
            localizedTitle: name,
            icon: 'ic_station',
          ),
    ];

    if (shortcuts.isEmpty) return;
    _quickActions.setShortcutItems(shortcuts);
  }

  void _loadFavoriteStations() {
    final stations = LocalStorageApi.getFavoriteStations();
    _favoriteStations.clear();
    _favoriteStations.addAll(stations);
    notifyListeners();
  }

  void _loadFavoriteRoutes() {
    final routes = LocalStorageApi.getFavoriteRoutes();
    _favoriteRoutes.clear();
    _favoriteRoutes.addAll(routes);
    notifyListeners();
  }

  void addFavoriteRoute(String routeId) {
    if (!_favoriteRoutes.contains(routeId)) {
      _favoriteRoutes.add(routeId);
      LocalStorageApi.setFavoriteRoutes(_favoriteRoutes);
      notifyListeners();
    }
  }

  void removeFavoriteRoute(String routeId) {
    if (_favoriteRoutes.contains(routeId)) {
      _favoriteRoutes.remove(routeId);
      LocalStorageApi.setFavoriteRoutes(_favoriteRoutes);
      notifyListeners();
    }
  }

  bool isFavoriteRoute(String routeId) {
    return _favoriteRoutes.contains(routeId);
  }

  void addFavoriteStation(String stationId) {
    if (!_favoriteStations.contains(stationId)) {
      _favoriteStations.add(stationId);
      LocalStorageApi.setFavoriteStations(_favoriteStations);
      setQuickTiles(); // Update quick tiles on change
      notifyListeners();
    }
  }

  void removeFavoriteStation(String stationId) {
    if (_favoriteStations.contains(stationId)) {
      _favoriteStations.remove(stationId);
      LocalStorageApi.setFavoriteStations(_favoriteStations);
      setQuickTiles(); // Update quick tiles on change
      notifyListeners();
    }
  }

  bool isFavoriteStation(String stationId) {
    return _favoriteStations.contains(stationId);
  }
}
