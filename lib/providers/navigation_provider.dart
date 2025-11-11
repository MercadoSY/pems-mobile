import 'package:flutter/material.dart';

// Manages the selected index for the main app navigation.
// Index Mapping: 0: HomePage, 1: SummaryPage, 2: AlertLogsPage, 3: SettingsPage
class NavigationProvider with ChangeNotifier {
  int _selectedIndex = 0;

  int get selectedIndex => _selectedIndex;

  void setIndex(int index) {
    if (_selectedIndex != index) {
      _selectedIndex = index;
      notifyListeners();
    }
  }
}