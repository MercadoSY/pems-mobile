import 'package:flutter/material.dart';

class SettingsProvider extends ChangeNotifier {
  bool _isCelsius = true;

  bool get isCelsius => _isCelsius;

  void setTemperatureUnit(bool isCelsius) {
    _isCelsius = isCelsius;
    notifyListeners();
  }

  /// Convert raw Celsius → user preference
  double convertTemperature(double rawCelsius) {
    if (_isCelsius) return rawCelsius;
    return (rawCelsius * 9 / 5) + 32;
  }

  /// Return the unit symbol
  String get tempUnit => _isCelsius ? "°C" : "°F";
}
