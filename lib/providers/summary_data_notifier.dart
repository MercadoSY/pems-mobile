// lib/providers/summary_data_notifier.dart
import 'dart:developer';
import 'package:flutter/foundation.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:pems/chartDataPointsManager.dart';
import 'package:pems/models/channel_config.dart';
import 'package:pems/services/thinkspeakapi.dart';

// Manages state for summary data, now with efficient on-demand loading.
class SummaryDataNotifier extends ChangeNotifier {
  Map<int, Map<String, Map<String, dynamic>>> _allChartData = {};
  Map<int, List<Map<String, dynamic>>> _allMonthlyData = {};
  Set<String> _inFlightRequests = {};

  Map<int, Map<String, Map<String, dynamic>>> get allChartData => _allChartData;
  Map<int, List<Map<String, dynamic>>> get allMonthlyData => _allMonthlyData;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _hasError = false;
  bool get hasError => _hasError;

  String _errorMessage = "";
  String get errorMessage => _errorMessage;

  // Resets the notifier state.
  void resetState() {
    _allChartData.clear();
    _allMonthlyData.clear();
    _inFlightRequests.clear();
    _isLoading = false;
    _hasError = false;
    _errorMessage = "";
  }

  // Loads only the essential data needed for the initial summary page view.
  Future<void> loadInitialSummaryData({
    required ChannelConfig channelConfig,
    bool forceApiRefresh = false,
  }) async {
    resetState();
    _isLoading = true;
    notifyListeners();

    final int ammoniaFieldId = channelConfig.ammoniaFieldIdNumeric;
    final int temperatureFieldId = channelConfig.tempFieldIdNumeric;
    final List<int> fieldIds = [ammoniaFieldId, temperatureFieldId].where((id) => id > 0).toSet().toList();

    if (fieldIds.isEmpty) {
      _isLoading = false;
      _hasError = true;
      _errorMessage = "No valid sensor fields configured for ${channelConfig.name}.";
      notifyListeners();
      return;
    }

    List<Future> dataFetchingTasks = [];
    final Map<int, List<Map<String, dynamic>>> tempMonthlyData = {};
    final Map<int, Map<String, Map<String, dynamic>>> tempChartData = {};

    try {
      dataFetchingTasks.add(ThingSpeakService.getOrUpdateAnnualReportData(channelConfig: channelConfig).then((data) {
        // ... (processing logic remains the same)
        List<Map<String, dynamic>> ammoniaMonthly = [];
        List<Map<String, dynamic>> tempMonthly = [];
        for (var monthEntry in data) {
          ammoniaMonthly.add({
            'month': monthEntry['month'],
            'max': double.tryParse(monthEntry['ammoniaMax']?.toString() ?? ''),
            'min': double.tryParse(monthEntry['ammoniaMin']?.toString() ?? ''),
            'avg': double.tryParse(monthEntry['ammoniaAvg']?.toString() ?? ''),
          });
          tempMonthly.add({
            'month': monthEntry['month'],
            'max': double.tryParse(monthEntry['tempMax']?.toString() ?? ''),
            'min': double.tryParse(monthEntry['tempMin']?.toString() ?? ''),
            'avg': double.tryParse(monthEntry['tempAvg']?.toString() ?? ''),
          });
        }
        tempMonthlyData[ammoniaFieldId] = ammoniaMonthly;
        tempMonthlyData[temperatureFieldId] = tempMonthly;
      }));

      // Only fetch the default '1' day chart data for both fields initially
      const String defaultDays = '1';
      for (int fieldId in fieldIds) {
        tempChartData[fieldId] = {};
        dataFetchingTasks.add(
          ChartDataService.fetchChartData(
            fieldId: fieldId,
            chartDays: defaultDays,
            channelId: channelConfig.thingSpeakChannelId,
            readApiKey: channelConfig.readApiKey,
            forceRefresh: forceApiRefresh,
          ).then((data) {
            tempChartData[fieldId]![defaultDays] = data;
          }).catchError((e) {
            tempChartData[fieldId]![defaultDays] = _emptyChartResult(defaultDays);
          }),
        );
      }

      await Future.wait(dataFetchingTasks);

      _allMonthlyData = tempMonthlyData;
      _allChartData = tempChartData;
      _isLoading = false;
      _hasError = false;
      _errorMessage = "";
      log("Notifier: Essential summary data loaded for ${channelConfig.name}.");
    } catch (e, s) {
      log("Notifier: Critical error during loadInitialSummaryData for ${channelConfig.name}: $e", stackTrace: s);
      _isLoading = false;
      _hasError = true;
      _errorMessage = "A critical error occurred while loading summary data: ${e.toString()}";
    } finally {
      notifyListeners();
    }
  }

  // Fetches specific chart data on-demand if it's not already loaded.
  Future<void> ensureChartDataIsLoaded({
    required int fieldId,
    required String chartDays,
    required ChannelConfig channelConfig,
    bool forceRefresh = false,
  }) async {
    final requestKey = "${fieldId}_$chartDays";
    if (_inFlightRequests.contains(requestKey)) return;
    if (!forceRefresh && _allChartData[fieldId]?[chartDays] != null) return;

    _inFlightRequests.add(requestKey);

    try {
      final chartResult = await ChartDataService.fetchChartData(
        fieldId: fieldId,
        chartDays: chartDays,
        channelId: channelConfig.thingSpeakChannelId,
        readApiKey: channelConfig.readApiKey,
        forceRefresh: forceRefresh,
      );

      _allChartData.putIfAbsent(fieldId, () => {})[chartDays] = chartResult;
      log("Notifier: On-demand data loaded for ${channelConfig.name}, field $fieldId, days $chartDays.");
    } catch (e, s) {
      log("Notifier: Error in on-demand load for field $fieldId, days $chartDays: $e", stackTrace: s);
      _allChartData.putIfAbsent(fieldId, () => {})[chartDays] = _emptyChartResult(chartDays);
    } finally {
      _inFlightRequests.remove(requestKey);
      notifyListeners();
    }
  }

  // Generates a standard empty result for chart data.
  Map<String, dynamic> _emptyChartResult(String days) {
    return {
      'dataPoints': <FlSpot>[],
      'tooltipTimestamps': <String>[],
      'minDataTimestamp': null,
      'maxDataTimestamp': null,
      'xAxisLabelType': days == '1' ? 'hourly' : 'daily',
    };
  }

  // Sets an error state from outside the notifier.
  void setError(String message) {
    resetState();
    _isLoading = false;
    _hasError = true;
    _errorMessage = message;
    notifyListeners();
  }
}