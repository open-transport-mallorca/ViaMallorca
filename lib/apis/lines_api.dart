import 'package:mallorca_transit_services/mallorca_transit_services.dart';
import 'package:via_mallorca/apis/transit.dart';
import 'package:via_mallorca/cache/cache_manager.dart';

/// Every operator's lines, from cache when it's still fresh.
class LinesApi {
  static Future<List<RouteLine>> tibLines() async {
    var lines = await CacheManager.getAllLines();
    if (lines.isEmpty) {
      lines = await tib.lines.all();
      await CacheManager.setAllLines(lines);
    }
    return lines;
  }

  static Future<List<EmtLine>> emtLines() async {
    var lines = await CacheManager.getEmtLines();
    if (lines.isEmpty) {
      lines = await emt.lines.all();
      await CacheManager.setEmtLines(lines);
    }
    return lines;
  }
}
