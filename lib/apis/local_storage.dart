import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The units distances are shown in.
///
/// Mallorca is signposted in metric, but a large share of the app's users are
/// visitors from countries that are not.
enum DistanceUnits { metric, imperial }

/// API for local storage.
///
/// This class is used to store data locally on the device.
/// Used for user settings, and tracking user preferences/viewed content
class LocalStorageApi {
  static SharedPreferences? _preferences;

  /// Initialize the local storage API.
  ///
  /// This method should be called before any other method in this class.
  /// Usually called in the main method.
  static Future<void> init() async {
    _preferences = await SharedPreferences.getInstance();
  }

  /// Retrieves the current theme mode from the local storage.
  ///
  /// If the theme mode is not set in the local storage,
  /// it defaults to `ThemeMode.system`.
  ///
  /// Returns the current theme mode as a [ThemeMode] enum value.
  static ThemeMode getThemeMode() {
    final themeMode = _preferences?.getString('themeMode');
    return themeMode != null
        ? ThemeMode.values.firstWhere(
            (mode) => mode.name == themeMode,
            orElse: () => ThemeMode.system,
          )
        : ThemeMode.system;
  }

  /// Sets the theme mode in the local storage.
  ///
  /// The [themeMode] parameter specifies the theme mode to be set.
  /// It should be one of the values from the [ThemeMode] enum.
  /// The theme mode is stored as a string in the local storage.
  static Future<void> setThemeMode(ThemeMode themeMode) async {
    final String mode = themeMode.name;
    await _preferences!.setString('themeMode', mode);
  }

  /// Retrieves the current locale from the shared preferences.
  ///
  /// Returns the current locale as a [Locale] object if it exists in the shared preferences.
  /// If the locale is set to 'auto' or is null, it returns null.
  ///
  /// Null means the app should use the system locale.
  static Locale? getLocale() {
    final locale = _preferences!.getString('locale');
    if (locale == 'auto' || locale == null) {
      return null;
    } else {
      return Locale(locale);
    }
  }

  /// Sets the locale for the application.
  ///
  /// The [locale] parameter specifies the desired locale to be set.
  /// If [locale] is null, the locale will be set to 'auto'.
  /// The locale is stored in the shared preferences as a string.
  static Future<void> setLocale(Locale? locale) async {
    await _preferences!.setString('locale', locale?.languageCode ?? 'auto');
  }

  /// Checks if the app is being opened for the first time.
  ///
  /// Returns `true` if the app is being opened for the first time,
  /// otherwise returns `false`.
  static bool openedFirstTime() {
    return _preferences!.getBool('openedFirstTime') ?? true;
  }

  /// Sets the value of 'openedFirstTime' in the local storage.
  ///
  /// This method is used to store the boolean value of 'openedFirstTime' in the local storage.
  /// It takes a boolean parameter 'openedFirstTime' and sets the value in the local storage.
  ///
  /// Example usage:
  /// ```dart
  /// await LocalStorageApi.setOpenedFirstTime(true);
  /// ```
  static Future setOpenedFirstTime(bool openedFirstTime) async {
    await _preferences!.setBool('openedFirstTime', openedFirstTime);
  }

  /// The ids of the service warnings the user has already seen.
  static List<String> getShownWarnings() {
    return _preferences!.getStringList("shownWarnings") ?? [];
  }

  /// The moment warnings were first loaded on this install, or null before then.
  ///
  /// Only warnings published after this count as unread, so a fresh install
  /// does not flag disruptions the user was never around for.
  static DateTime? getWarningsBaseline() {
    final value = _preferences!.getString("warningsBaseline");
    return value == null ? null : DateTime.tryParse(value);
  }

  /// Records the warnings baseline. Set once, on the first warnings load.
  static Future setWarningsBaseline(DateTime baseline) async {
    await _preferences!
        .setString("warningsBaseline", baseline.toIso8601String());
  }

  /// Records the ids of the service warnings the user has seen.
  static Future setShownWarnings(List<String> warningIds) async {
    await _preferences!.setStringList("shownWarnings", warningIds);
  }

  /// The ids of the news items the user has already seen.
  static List<String> getShownNews() {
    return _preferences!.getStringList("shownNews") ?? [];
  }

  /// The moment news was first loaded on this install, or null before then.
  ///
  /// Only items published after this count as unread, so a fresh install does
  /// not flag the whole backlog the user was never around for.
  static DateTime? getNewsBaseline() {
    final value = _preferences!.getString("newsBaseline");
    return value == null ? null : DateTime.tryParse(value);
  }

  /// Records the news baseline. Set once, on the first news load.
  static Future setNewsBaseline(DateTime baseline) async {
    await _preferences!.setString("newsBaseline", baseline.toIso8601String());
  }

  /// Records the ids of the news items the user has seen.
  static Future setShownNews(List<String> newsIds) async {
    await _preferences!.setStringList("shownNews", newsIds);
  }

  /// Retrieves the list of favourite stations from the local storage.
  ///
  /// Returns a future that completes with a list of strings representing the favourite stations.
  static List<String> getFavoriteStations() {
    return _preferences!.getStringList("favouriteStations") ?? [];
  }

  /// Sets the list of favourite stations in the local storage.
  ///
  /// [favouriteStations] - A list of strings representing the favourite stations.
  static Future setFavoriteStations(List<String> favouriteStations) async {
    await _preferences!.setStringList("favouriteStations", favouriteStations);
  }

  /// Retrieves the list of favourite routes from the local storage.
  ///
  /// Returns a future that completes with a list of strings representing the favourite routes.
  /// If no favourite routes are stored, it returns an empty list.
  static List<String> getFavoriteRoutes() {
    return _preferences!.getStringList("favouriteRoutes") ?? [];
  }

  /// Sets the list of favourite routes in the local storage.
  ///
  /// The [favouriteRoutes] parameter is a list of strings representing the favourite routes.
  static Future setFavoriteRoutes(List<String> favouriteRoutes) async {
    await _preferences!.setStringList("favouriteRoutes", favouriteRoutes);
  }

  /// Whether to use inexact notifications.
  /// This is used only on Android
  static bool useInexactNotifications() {
    return _preferences!.getBool("useInexactNotifications") ?? false;
  }

  /// Sets whether to use inexact notifications.
  ///  This is used only on Android.
  static Future setUseInexactNotifications(bool useInexactNotifications) async {
    await _preferences!
        .setBool("useInexactNotifications", useInexactNotifications);
  }

  /// Retrieves the notification channel from the local storage.
  ///
  ///  Returns the notification channel as a string if it exists,
  /// otherwise returns null.
  static String? getNotificationChannel() {
    return _preferences!.getString("notificationChannel");
  }

  /// Sets the notification channel in the local storage.
  ///
  ///  The [channel] parameter specifies the notification channel to be set.
  static Future setNotificationChannel(String channel) async {
    await _preferences!.setString("notificationChannel", channel);
  }

  /// The units distances are shown in. Defaults to metric, as Mallorca is.
  static DistanceUnits getDistanceUnits() {
    final units = _preferences!.getString('distanceUnits');
    return DistanceUnits.values.firstWhere(
      (value) => value.name == units,
      orElse: () => DistanceUnits.metric,
    );
  }

  /// Sets the units distances are shown in.
  static Future setDistanceUnits(DistanceUnits units) async {
    await _preferences!.setString('distanceUnits', units.name);
  }

  /// The tab the app opens on, as an index into the bottom navigation bar.
  ///
  /// Clamped on read so a tab index saved by a version with more tabs cannot
  /// leave the app opening on a screen that no longer exists.
  static int getStartupTab(int tabCount) {
    final index = _preferences!.getInt('startupTab') ?? 0;
    return index.clamp(0, tabCount - 1);
  }

  /// Sets the tab the app opens on.
  static Future setStartupTab(int index) async {
    await _preferences!.setInt('startupTab', index);
  }

  /// How many stops the nearby screen lists.
  static int getNearbyStopCount() {
    return _preferences!.getInt('nearbyStopCount') ?? 5;
  }

  /// Sets how many stops the nearby screen lists.
  static Future setNearbyStopCount(int count) async {
    await _preferences!.setInt('nearbyStopCount', count);
  }

  /// How many minutes before a departure a reminder is scheduled by default.
  ///
  /// Only a starting point for the picker in the departure dialog, which
  /// narrows it to what the time left before that particular departure allows.
  static int getNotificationLeadTime() {
    return _preferences!.getInt('notificationLeadTime') ?? 5;
  }

  /// Sets the default number of minutes before a departure to be reminded.
  static Future setNotificationLeadTime(int minutes) async {
    await _preferences!.setInt('notificationLeadTime', minutes);
  }

  /// Whether to confirm before tracking a bus from a stop where it only lets
  /// passengers off.
  static bool showDischargeOnlyWarning() {
    return _preferences!.getBool('showDischargeOnlyWarning') ?? true;
  }

  /// Sets whether to confirm before tracking a drop-off only departure.
  static Future setShowDischargeOnlyWarning(bool show) async {
    await _preferences!.setBool('showDischargeOnlyWarning', show);
  }

  /// Whether to hold the screen awake while a bus is being tracked.
  static bool keepScreenOnWhileTracking() {
    return _preferences!.getBool('keepScreenOnWhileTracking') ?? false;
  }

  /// Sets whether to hold the screen awake while tracking.
  static Future setKeepScreenOnWhileTracking(bool keepOn) async {
    await _preferences!.setBool('keepScreenOnWhileTracking', keepOn);
  }

  /// Whether to show the unread count on the news and warnings buttons.
  static bool showServiceBadges() {
    return _preferences!.getBool('showServiceBadges') ?? true;
  }

  /// Sets whether the news and warnings buttons show an unread badge.
  static Future setShowServiceBadges(bool show) async {
    await _preferences!.setBool('showServiceBadges', show);
  }

  /// Whether to show the warnings summary above a stop's departures.
  static bool showDepartureWarnings() {
    return _preferences!.getBool('showDepartureWarnings') ?? true;
  }

  /// Sets whether the warnings summary is shown above departures.
  static Future setShowDepartureWarnings(bool show) async {
    await _preferences!.setBool('showDepartureWarnings', show);
  }

  /// Whether the leftovers of the map tile caches used before flutter_map's
  /// built-in caching have already been deleted.
  static bool legacyMapCachesCleared() {
    return _preferences!.getBool("legacyMapCachesCleared") ?? false;
  }

  /// Records whether the legacy map tile caches have been deleted.
  static Future setLegacyMapCachesCleared(bool cleared) async {
    await _preferences!.setBool("legacyMapCachesCleared", cleared);
  }

  static String? getEmtToken() {
    return _preferences!.getString("emtToken");
  }

  static Future setEmtToken(String token) async {
    await _preferences!.setString("emtToken", token);
  }
}
