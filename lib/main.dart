import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:provider/provider.dart';
import 'package:via_mallorca/apis/local_storage.dart';
import 'package:via_mallorca/apis/notification.dart';
import 'package:via_mallorca/app_wrapper.dart';
import 'package:via_mallorca/cache/cache_manager.dart';
import 'package:via_mallorca/providers/favorites_provider.dart';
import 'package:via_mallorca/providers/locale_provider.dart';
import 'package:via_mallorca/providers/map_provider.dart';
import 'package:via_mallorca/providers/navigation_provider.dart';
import 'package:via_mallorca/providers/notifications_provider.dart';
import 'package:via_mallorca/providers/theme_provider.dart';
import 'package:via_mallorca/providers/tracking_provider.dart';
import 'package:via_mallorca/localization/generated/app_localizations.dart';
import 'package:via_mallorca/providers/settings_provider.dart';
import 'package:via_mallorca/providers/news_provider.dart';
import 'package:via_mallorca/providers/warnings_provider.dart';
import 'package:via_mallorca/utils/legacy_map_cache_cleanup.dart';
import 'package:via_mallorca/utils/map_tile_cache.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalStorageApi.init();
  await CacheManager.init();
  await NotificationApi.init();

  final details = await NotificationApi.notificationsPlugin
      .getNotificationAppLaunchDetails();
  if (details?.didNotificationLaunchApp ?? false) {
    final payload = details!.notificationResponse?.payload;
    if (payload != null) {
      NotificationApi.pendingPayload = payload;
    }
  }

  configureMapTileCache();

  unawaited(clearLegacyMapCaches());

  runApp(ViaMallorca());
}

class ViaMallorca extends StatelessWidget {
  const ViaMallorca({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => NavigationProvider()),
        ChangeNotifierProvider(create: (context) => FavoritesProvider()),
        ChangeNotifierProvider(create: (context) => MapProvider()),
        ChangeNotifierProvider(
            create: (context) => TrackingProvider(
                onStoppedFromNotification: () =>
                    context.read<MapProvider>().clearRoute(),
                trackedRoute: (stationId) =>
                    context.read<MapProvider>().trackedRoute(stationId))),
        ChangeNotifierProvider(create: (context) => ThemeProvider()),
        ChangeNotifierProvider(create: (context) => LocaleProvider()),
        ChangeNotifierProvider(create: (context) => NotificationsProvider()),
        ChangeNotifierProvider(create: (context) => SettingsProvider()),
        ChangeNotifierProvider(create: (context) => WarningsProvider()),
        ChangeNotifierProvider(create: (context) => NewsProvider()),
      ],
      child: DynamicColorBuilder(builder: (lightDynamic, darkDynamic) {
        return Consumer2<ThemeProvider, LocaleProvider>(
          builder: (context, themeProvider, localeProvider, _) => MaterialApp(
              navigatorKey: navigatorKey,
              debugShowCheckedModeBanner: false,

              /// Not using dynamic schemes directly because of an issue with the
              /// dynamicColor package.
              /// https://github.com/material-foundation/flutter-packages/issues/649
              theme: ThemeData(
                  colorScheme: ColorScheme.fromSeed(
                      seedColor: lightDynamic?.primary ?? Colors.cyan)),
              darkTheme: ThemeData(
                  colorScheme: ColorScheme.fromSeed(
                      seedColor: darkDynamic?.primary ?? Colors.cyan,
                      brightness: Brightness.dark),
                  brightness: Brightness.dark),
              themeMode: themeProvider.themeMode,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              locale: localeProvider.locale,
              home: AppWrapper()),
        );
      }),
    );
  }
}
