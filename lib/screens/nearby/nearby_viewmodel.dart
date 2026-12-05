import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:via_mallorca/apis/location.dart';
import 'package:via_mallorca/apis/stops_api.dart';
import 'package:via_mallorca/models/stop.dart';
import 'package:via_mallorca/utils/station_sort.dart';

class NearbyStopsViewModel extends ChangeNotifier {
  LocationPermission _locationPermission = LocationPermission.denied;
  List<Stop> _stationsByDistance = [];

  /// `null` for every operator.
  TransitOperator? operator;
  Position? _currentLocation;
  bool _isLoading = false;
  String? _errorMessage;

  LocationPermission get locationPermission => _locationPermission;

  /// Every known stop of [operator], nearest first.
  ///
  /// Not truncated here: how many of these to show is a user preference, and
  /// slicing at the point of display means changing it re-renders the list
  /// without refetching and re-sorting everything.
  Iterable<Stop> get stationsByDistance => operator == null
      ? _stationsByDistance
      : _stationsByDistance.where((stop) => stop.operator == operator);
  Position? get currentLocation => _currentLocation;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    notifyListeners();

    _locationPermission = await LocationApi.permissionStatus();
    if (_locationPermission == LocationPermission.always ||
        _locationPermission == LocationPermission.whileInUse) {
      await loadStations();
    }

    notifyListeners();
  }

  Future<void> loadStations() async {
    if (_locationPermission == LocationPermission.denied ||
        _locationPermission == LocationPermission.deniedForever) {
      return;
    }
    _isLoading = true;
    notifyListeners();
    try {
      final stops = await StopsApi.all();

      _currentLocation = await LocationApi.getCurrentLocation();
      _stationsByDistance =
          StationSort.sortByDistance(stops, _currentLocation!).toList();
    } catch (e) {
      _errorMessage = e.toString();
    }
    _isLoading = false;
    notifyListeners();
  }

  void setOperator(TransitOperator? value) {
    operator = value;
    notifyListeners();
  }

  Future<void> requestLocationPermission() async {
    _locationPermission = await LocationApi.requestPermission();
    notifyListeners();

    if (_locationPermission == LocationPermission.always ||
        _locationPermission == LocationPermission.whileInUse) {
      await loadStations();
    }
  }
}
