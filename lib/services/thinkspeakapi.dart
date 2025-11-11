// lib\services\thinkspeakapi.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'dart:developer';
import 'dart:convert';
import 'package:pems/models/channel_config.dart';

// Service for interacting with the ThingSpeak API and managing data caching.
class ThingSpeakService {
  static const String chartDataBoxNamePrefix = 'thingSpeakChartData_';
  static const String latestDataCacheBoxPrefix = 'latestDataCache_';

  static const Duration chartDataTTL = Duration(minutes: 5);
  static const Duration latestDataTTL = Duration(seconds: 15);

  // Generates an empty list for the monthly data structure.
  static List<Map<String, dynamic>> generateEmptyMonthlyDataList() {
    final int currentYear = DateTime.now().year;
    return List.generate(12, (index) {
      String monthName = DateFormat.MMMM().format(DateTime(currentYear, index + 1));
      return {'month': monthName, 'max': null, 'min': null, 'avg': null};
    });
  }

  // Fetches the most recent data point from a ThingSpeak channel, with caching.
  static Future<Map<String, String>> fetchLatestData({
    required String channelId,
    required String readApiKey,
    bool forceRefresh = false,
  }) async {
    if (channelId.isEmpty || readApiKey.isEmpty) {
      log('fetchLatestData: Channel ID or API Key is empty. Aborting.');
      return {};
    }

    final String boxName = latestDataCacheBoxPrefix + channelId;
    final box = await Hive.openBox(boxName);
    const String dataKey = 'latestFeedData';
    const String timestampKey = 'latestFeedTimestamp';

    if (!forceRefresh) {
      final cachedTimestampStr = box.get(timestampKey) as String?;
      if (cachedTimestampStr != null) {
        final cachedTimestamp = DateTime.tryParse(cachedTimestampStr);
        if (cachedTimestamp != null && DateTime.now().difference(cachedTimestamp) < latestDataTTL) {
          final cachedData = box.get(dataKey);
          if (cachedData is Map) {
            log('fetchLatestData (Channel: $channelId): Using valid cache.');
            return Map<String, String>.from(cachedData.map((k, v) => MapEntry(k.toString(), v.toString())));
          }
        }
      }
    }

    final url = Uri.https('api.thingspeak.com', '/channels/$channelId/feeds/last.json', {'api_key': readApiKey, 'round': '2'});

    try {
      log('fetchLatestData (Channel: $channelId): Fetching from API.');
      final response = await http.get(url).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final result = <String, String>{};
        if (data is Map) {
          data.forEach((key, value) {
            if (key.startsWith('field') && value != null) {
              result[key] = value.toString();
            }
          });
        }
        await box.put(dataKey, result);
        await box.put(timestampKey, DateTime.now().toIso8601String());
        return result;
      }
      return {};
    } catch (e) {
      log('Exception in fetchLatestData (Channel: $channelId)', error: e);
      return {};
    }
  }

  // Fetches and processes data points for charts from ThingSpeak, with caching.
  static Future<List<Map<String, dynamic>>> fetchDataForChart(
    int fieldId,
    String days, {
    required String channelId,
    required String readApiKey,
    bool forceRefresh = false,
  }) async {
    if (channelId.isEmpty || readApiKey.isEmpty) return [];

    final String boxName = chartDataBoxNamePrefix + channelId;
    final box = await Hive.openBox(boxName);
    final dataKey = 'field_${fieldId}_day_${days}_data';
    final timestampKey = 'field_${fieldId}_day_${days}_timestamp';

    if (!forceRefresh) {
      final cachedTimestampStr = box.get(timestampKey) as String?;
      if (cachedTimestampStr != null) {
        final cachedTimestamp = DateTime.tryParse(cachedTimestampStr);
        if (cachedTimestamp != null && DateTime.now().difference(cachedTimestamp) < chartDataTTL) {
          final cachedData = box.get(dataKey);
          if (cachedData is List) {
            log('fetchDataForChart (Channel: $channelId, Field: $fieldId, Days: $days): Using valid cache.');
            return List<Map<String, dynamic>>.from(cachedData.map((item) => Map<String, dynamic>.from(item as Map)));
          }
        }
      }
    }

    Map<String, String> queryParams = {'api_key': readApiKey, 'round': '2'};
    DateTime nowLocal = DateTime.now();
    DateTime startOfTodayUtc = DateTime(nowLocal.year, nowLocal.month, nowLocal.day).toUtc();

    if (days == '1') {
      queryParams['start'] = DateFormat("yyyy-MM-dd HH:mm:ss").format(startOfTodayUtc);
      queryParams['end'] = DateFormat("yyyy-MM-dd HH:mm:ss").format(nowLocal.toUtc());
      queryParams['average'] = '10';
    } else {
      queryParams['days'] = days;
      queryParams['average'] = (days == '7') ? '240' : 'daily';
    }

    final url = Uri.https('api.thingspeak.com', '/channels/$channelId/fields/$fieldId.json', queryParams);

    try {
      final response = await http.get(url).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> feeds = data['feeds'] ?? [];
        List<Map<String, dynamic>> fieldData = feeds
            .map<Map<String, dynamic>?>((e) => (e is Map && e['field$fieldId'] != null && e['created_at'] != null) ? {'value': e['field$fieldId'], 'timestamp': e['created_at']} : null)
            .whereType<Map<String, dynamic>>()
            .toList();

        await box.put(dataKey, fieldData);
        await box.put(timestampKey, DateTime.now().toIso8601String());
        return fieldData;
      }
      return [];
    } catch (e) {
      log('Exception in fetchDataForChart (Channel: $channelId, Field $fieldId): $e');
      return [];
    }
  }

  // Fetches the most recent raw feeds from a ThingSpeak channel for analysis.
  static Future<List<dynamic>> fetchRecentFeeds({
    required String channelId,
    required String readApiKey,
    int results = 800,
  }) async {
    if (channelId.isEmpty || readApiKey.isEmpty) {
      log('fetchRecentFeeds: Channel ID or API Key is empty.');
      return [];
    }

    final url = Uri.https('api.thingspeak.com', '/channels/$channelId/feeds.json', {
      'api_key': readApiKey,
      'results': results.toString(),
    });

    try {
      log('fetchRecentFeeds (Channel: $channelId): Fetching last $results feeds from API.');
      final response = await http.get(url).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['feeds'] as List<dynamic>? ?? [];
      }
      log('fetchRecentFeeds (Channel: $channelId): API request failed with status ${response.statusCode}');
      return [];
    } catch (e) {
      log('Exception in fetchRecentFeeds (Channel: $channelId)', error: e);
      return [];
    }
  }

  // Fetches an entire year of daily averages and processes it locally.
  static Future<Map<int, Map<String, String>>> _fetchAndProcessYearlyData({
    required String channelId,
    required String readApiKey,
    required int fieldId,
    required int year,
  }) async {
    final String startDate = "$year-01-01T00:00:00Z";
    final String endDate = "$year-12-31T23:59:59Z";

    final url = Uri.https('api.thingspeak.com', '/channels/$channelId/fields/$fieldId.json', {
      'api_key': readApiKey,
      'start': startDate,
      'end': endDate,
      'round': '2',
      'average': 'daily',
    });

    log("Fetching yearly data for field $fieldId, year $year...");
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) {
        log("API Error for yearly data (Field $fieldId): ${response.statusCode}");
        return {};
      }

      final data = json.decode(response.body);
      final List<dynamic> feeds = data['feeds'] ?? [];
      if (feeds.isEmpty) return {};

      Map<int, List<double>> monthlyValues = {};
      for (var entry in feeds) {
        final value = double.tryParse(entry['field$fieldId']?.toString() ?? '');
        final timestamp = DateTime.tryParse(entry['created_at']?.toString() ?? '');
        if (value != null && timestamp != null) {
          monthlyValues.putIfAbsent(timestamp.month, () => []).add(value);
        }
      }

      Map<int, Map<String, String>> monthlyAggregates = {};
      monthlyValues.forEach((month, values) {
        double minVal = values.reduce((a, b) => a < b ? a : b);
        double maxVal = values.reduce((a, b) => a > b ? a : b);
        double avgVal = values.reduce((a, b) => a + b) / values.length;
        monthlyAggregates[month] = {
          'min': minVal.toStringAsFixed(2),
          'max': maxVal.toStringAsFixed(2),
          'avg': avgVal.toStringAsFixed(2),
        };
      });
      return monthlyAggregates;
    } catch (e) {
      log("Exception fetching yearly data for field $fieldId: $e");
      return {};
    }
  }

  // Fetches daily averages for a specific month and processes it locally.
  static Future<Map<String, String>> _fetchAndProcessMonthlyData({
    required String channelId,
    required String readApiKey,
    required int fieldId,
    required int year,
    required int month,
  }) async {
    final String startDate = DateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'").format(DateTime.utc(year, month, 1));
    final String endDate = DateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'").format(DateTime.utc(year, month + 1, 1).subtract(const Duration(seconds: 1)));

    final url = Uri.https('api.thingspeak.com', '/channels/$channelId/fields/$fieldId.json', {
      'api_key': readApiKey,
      'start': startDate,
      'end': endDate,
      'round': '2',
      'average': 'daily',
    });

    log("Fetching monthly data for field $fieldId, $year-$month...");
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        log("API Error for monthly data (Field $fieldId): ${response.statusCode}");
        return {};
      }

      final data = json.decode(response.body);
      final List<dynamic> feeds = data['feeds'] ?? [];
      if (feeds.isEmpty) return {};

      List<double> values = [];
      for (var entry in feeds) {
        final value = double.tryParse(entry['field$fieldId']?.toString() ?? '');
        if (value != null) {
          values.add(value);
        }
      }

      if (values.isEmpty) return {};

      double minVal = values.reduce((a, b) => a < b ? a : b);
      double maxVal = values.reduce((a, b) => a > b ? a : b);
      double avgVal = values.reduce((a, b) => a + b) / values.length;

      return {
        'min': minVal.toStringAsFixed(2),
        'max': maxVal.toStringAsFixed(2),
        'avg': avgVal.toStringAsFixed(2),
      };
    } catch (e) {
      log("Exception fetching monthly data for field $fieldId: $e");
      return {};
    }
  }

  // Retrieves annual report data from Firestore, updating it with ThingSpeak data if necessary.
  static Future<List<Map<String, dynamic>>> getOrUpdateAnnualReportData({
    required ChannelConfig channelConfig,
  }) async {
    final firestore = FirebaseFirestore.instance;
    final now = DateTime.now();
    final int year = now.year;
    final int currentMonth = now.month;
    final docRef = firestore.collection('poultryHouses').doc(channelConfig.branchName);

    try {
      final docSnapshot = await docRef.get();
      if (!docSnapshot.exists) return generateEmptyMonthlyDataList();

      final data = docSnapshot.data()!;
      final houseData = data['houses']?['withSensor']?[channelConfig.docId];
      if (houseData == null) return generateEmptyMonthlyDataList();

      final Map<String, dynamic> annualReport = Map<String, dynamic>.from(houseData['annualReport']?[year.toString()] as Map? ?? {});

      if (annualReport.isEmpty) {
        log("No annual report for ${channelConfig.name} for $year. Creating new report...");

        final results = await Future.wait([
          _fetchAndProcessYearlyData(channelId: channelConfig.thingSpeakChannelId, readApiKey: channelConfig.readApiKey, fieldId: channelConfig.ammoniaFieldIdNumeric, year: year),
          _fetchAndProcessYearlyData(channelId: channelConfig.thingSpeakChannelId, readApiKey: channelConfig.readApiKey, fieldId: channelConfig.tempFieldIdNumeric, year: year),
        ]);

        final ammoniaData = results[0];
        final tempData = results[1];
        Map<String, dynamic> firestoreUpdatePayload = {};

        for (int m = 1; m <= currentMonth; m++) {
          final monthName = DateFormat.MMMM().format(DateTime(year, m));
          final monthKey = "${m.toString().padLeft(2, '0')}-${monthName.toLowerCase()}";
          firestoreUpdatePayload[monthKey] = {
            'ammoniaMin': ammoniaData[m]?['min'] ?? "",
            'ammoniaMax': ammoniaData[m]?['max'] ?? "",
            'ammoniaAvg': ammoniaData[m]?['avg'] ?? "",
            'tempMin': tempData[m]?['min'] ?? "",
            'tempMax': tempData[m]?['max'] ?? "",
            'tempAvg': tempData[m]?['avg'] ?? "",
          };
        }

        await docRef.set({'houses': {'withSensor': {channelConfig.docId: {'annualReport': {year.toString(): firestoreUpdatePayload}}}}}, SetOptions(merge: true));
        log("Firestore updated with new annual report for ${channelConfig.name}.");
        return _formatFirestoreReportForDisplay(firestoreUpdatePayload, year);
      } else {
        log("Annual report for ${channelConfig.name} exists. Updating current month ($currentMonth/$year)...");

        final results = await Future.wait([
          _fetchAndProcessMonthlyData(channelId: channelConfig.thingSpeakChannelId, readApiKey: channelConfig.readApiKey, fieldId: channelConfig.ammoniaFieldIdNumeric, year: year, month: currentMonth),
          _fetchAndProcessMonthlyData(channelId: channelConfig.thingSpeakChannelId, readApiKey: channelConfig.readApiKey, fieldId: channelConfig.tempFieldIdNumeric, year: year, month: currentMonth),
        ]);

        final ammoniaMonthData = results[0];
        final tempMonthData = results[1];
        final currentMonthName = DateFormat.MMMM().format(now);
        final currentMonthKey = "${currentMonth.toString().padLeft(2, '0')}-${currentMonthName.toLowerCase()}";
        final Map<String, dynamic> currentMonthPayload = {
          'ammoniaMin': ammoniaMonthData['min'] ?? "",
          'ammoniaMax': ammoniaMonthData['max'] ?? "",
          'ammoniaAvg': ammoniaMonthData['avg'] ?? "",
          'tempMin': tempMonthData['min'] ?? "",
          'tempMax': tempMonthData['max'] ?? "",
          'tempAvg': tempMonthData['avg'] ?? "",
        };

        await docRef.update({'houses.withSensor.${channelConfig.docId}.annualReport.$year.$currentMonthKey': currentMonthPayload});
        log("Firestore updated with current month data for ${channelConfig.name}.");

        final Map<String, dynamic> updatedAnnualReport = Map.from(annualReport);
        updatedAnnualReport[currentMonthKey] = currentMonthPayload;
        return _formatFirestoreReportForDisplay(updatedAnnualReport, year);
      }
    } catch (e, s) {
      log("Error in getOrUpdateAnnualReportData: $e", stackTrace: s);
      return generateEmptyMonthlyDataList();
    }
  }

  // Helper to format the firestore map into the list required by the UI.
  static List<Map<String, dynamic>> _formatFirestoreReportForDisplay(Map<String, dynamic> reportData, int year) {
    return List.generate(12, (i) {
      final monthName = DateFormat.MMMM().format(DateTime(year, i + 1));
      final monthKey = "${(i + 1).toString().padLeft(2, '0')}-${monthName.toLowerCase()}";
      final Map<String, dynamic> monthData = reportData[monthKey] as Map<String, dynamic>? ?? {};
      return {'month': monthName, ...monthData};
    });
  }

  // Clears all local Hive caches for a specific ThingSpeak channel.
  static Future<void> clearAllCachesForChannel(String channelId) async {
    if (channelId.isEmpty) return;

    Future<void> clearOrDeleteBox(String boxName) async {
      if (kIsWeb) {
        // On web, deleteBoxFromDisk is not supported. We must open and clear the box.
        if (await Hive.boxExists(boxName)) {
          final box = await Hive.openBox(boxName);
          await box.clear();
        }
      } else {
        // On mobile/desktop, deleting the file from disk is more thorough.
        await Hive.deleteBoxFromDisk(boxName);
      }
    }

    try {
      await clearOrDeleteBox(latestDataCacheBoxPrefix + channelId);
      await clearOrDeleteBox(chartDataBoxNamePrefix + channelId);
      log('All caches cleared for channel $channelId.');
    } catch (e) {
      log('Error clearing caches for channel $channelId: $e');
    }
  }
}