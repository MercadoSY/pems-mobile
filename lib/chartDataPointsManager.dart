// lib\chartDataPointsManager.dart
import 'package:pems/services/thinkspeakapi.dart'; // For ThingSpeakService.fetchDataForChart
import 'package:fl_chart/fl_chart.dart';       // For FlSpot
import 'package:intl/intl.dart';               // For date formatting
import 'dart:developer';                       // For log messages

class ChartDataService {
  static Future<Map<String, dynamic>> fetchChartData({
    required int fieldId,        // Numeric field ID (e.g., 1 for field1, 3 for field3)
    required String chartDays,    // '1', '7', '30', '90'
    required String channelId,    // ThingSpeak Channel ID from ChannelConfig
    required String readApiKey,   // ThingSpeak Read API Key from ChannelConfig
    bool forceRefresh = false,
  }) async {
    log("ChartDataService: Fetching chart data for Channel: $channelId, Field: $fieldId, Days: $chartDays. ForceRefresh: $forceRefresh");

    if (channelId.isEmpty || readApiKey.isEmpty) {
      log("ChartDataService: Channel ID or API Key is empty. Returning empty chart result.");
      return _emptyResult(chartDays);
    }
    if (fieldId <= 0) {
      log("ChartDataService: Invalid Field ID ($fieldId). Returning empty chart result.");
      return _emptyResult(chartDays);
    }

    try {
      List<Map<String, dynamic>> rawData =
          await ThingSpeakService.fetchDataForChart(
        fieldId, // Pass the numeric fieldId
        chartDays,
        channelId: channelId,   // Pass through to ThingSpeakService
        readApiKey: readApiKey, // Pass through to ThingSpeakService
        forceRefresh: forceRefresh,
      );

      if (rawData.isEmpty) {
        log("ChartDataService: No raw data received from ThingSpeak for Channel: $channelId, Field: $fieldId, Days: $chartDays.");
        return _emptyResult(chartDays);
      }

      List<FlSpot> dataPoints = [];
      List<String> tooltipTimestamps = [];
      DateTime? minDataTimestamp;
      DateTime? maxDataTimestamp;

      for (int i = 0; i < rawData.length; i++) {
        final entry = rawData[i];
        final String? valueStr = entry['value']?.toString();
        final String? timestampStr = entry['timestamp']?.toString();

        if (valueStr != null && timestampStr != null) {
          final double? value = double.tryParse(valueStr);
          final DateTime? timestamp = DateTime.tryParse(timestampStr)?.toLocal(); // Convert to local time for display

          if (value != null && timestamp != null) {
            dataPoints.add(FlSpot(i.toDouble(), value)); // Use index for x-axis of FlSpot
            
            // Determine tooltip format based on the 'days' range
            if (chartDays == '1') { // For 'Today', show HH:mm
              tooltipTimestamps.add(DateFormat('HH:mm').format(timestamp));
            } else { // For '7', '30', '90' days, show MMM dd
              tooltipTimestamps.add(DateFormat('MMM dd').format(timestamp));
            }
            
            // Update min/max timestamps
            if (minDataTimestamp == null || timestamp.isBefore(minDataTimestamp)) {
              minDataTimestamp = timestamp;
            }
            if (maxDataTimestamp == null || timestamp.isAfter(maxDataTimestamp)) {
              maxDataTimestamp = timestamp;
            }
          } else {
             log("ChartDataService: Failed to parse value or timestamp. Value: '$valueStr', Timestamp: '$timestampStr'");
          }
        } else {
          log("ChartDataService: Entry missing value or timestamp. Entry: $entry");
        }
      }

      // Determine xAxisLabelType based on 'days'
      String xAxisLabelType = (chartDays == '1') ? 'hourly' : 'daily';

      log("ChartDataService: Processed ${dataPoints.length} data points for Channel: $channelId, Field: $fieldId, Days: $chartDays.");
      if (dataPoints.isNotEmpty) {
        log("ChartDataService: Min Timestamp: $minDataTimestamp, Max Timestamp: $maxDataTimestamp");
      }
      
      return {
        'dataPoints': dataPoints,
        'tooltipTimestamps': tooltipTimestamps,
        'minDataTimestamp': minDataTimestamp,
        'maxDataTimestamp': maxDataTimestamp,
        'xAxisLabelType': xAxisLabelType,
      };

    } catch (e, s) {
      log("ChartDataService: Error processing chart data for Channel: $channelId, Field: $fieldId, Days: $chartDays: $e", stackTrace: s);
      return _emptyResult(chartDays); // Return an empty structure on error
    }
  }

  // Helper to return a consistent empty result structure
  static Map<String, dynamic> _emptyResult(String days) {
    return {
      'dataPoints': <FlSpot>[],
      'tooltipTimestamps': <String>[],
      'minDataTimestamp': null,
      'maxDataTimestamp': null,
      'xAxisLabelType': (days == '1') ? 'hourly' : 'daily', // Default based on days
    };
  }
}