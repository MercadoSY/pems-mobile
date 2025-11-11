// lib/utils/diagnostic_analysis.dart
import 'package:flutter/foundation.dart';
import 'package:pems/screens/alertlogspage.dart' show UserAlert;

/// Analyzes historical alerts to find patterns for a given alert.
Map<String, dynamic> _analyzeHistoricalPatterns(UserAlert currentAlert, List<UserAlert> allAlerts) {
  final thirtyDaysAgo = currentAlert.dateTime.subtract(const Duration(days: 30));

  final similarAlerts = allAlerts.where((a) =>
      a.poultryHouseId == currentAlert.poultryHouseId &&
      a.type == currentAlert.type &&
      a.dateTime.isBefore(currentAlert.dateTime) &&
      !a.dateTime.isBefore(thirtyDaysAgo)
  ).toList()
    ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

  final recurrence = {
    'isRecurrent': similarAlerts.isNotEmpty,
    'count': similarAlerts.length,
    'lastOccurrence': similarAlerts.isNotEmpty ? similarAlerts.first.dateTime : null,
  };

  final ineffectiveActions = <String>{};
  if (recurrence['isRecurrent'] as bool) {
    // Check last 3 similar alerts
    for (var alert in similarAlerts.take(3)) {
      if (alert.actionTaken != null && alert.actionTaken!.isNotEmpty) {
        ineffectiveActions.addAll(alert.actionTaken!);
      }
    }
  }

  return {'recurrence': recurrence, 'ineffectiveActions': ineffectiveActions.toList()};
}

/// Generates a diagnostic analysis for a given alert.
Map<String, dynamic> generateDiagnosticAnalysis(UserAlert alert, List<UserAlert> allUserAlerts) {
  if (kDebugMode) {
    // Log key information for debugging diagnostic generation. Avoid logging PII.
    print('Generating diagnostic for alert type: ${alert.type} in house: ${alert.poultryHouseId}');
  }

  final historicalAlerts = allUserAlerts.where((a) => a.poultryHouseId == alert.poultryHouseId).toList();
  final patterns = _analyzeHistoricalPatterns(alert, historicalAlerts);
  final recurrence = patterns['recurrence'] as Map<String, dynamic>;
  final ineffectiveActions = patterns['ineffectiveActions'] as List<String>;

  List<String> insights = [];
  final alertValueMatch = RegExp(r'(\d+\.?\d*)').firstMatch(alert.message);
  final alertValue = double.tryParse(alertValueMatch?.group(1) ?? '0') ?? 0;
  final hour = alert.dateTime.hour;

  String title = '${alert.type[0].toUpperCase()}${alert.type.substring(1)} Alert';

  if (recurrence['isRecurrent'] as bool) {
    insights.add('This is a **repeated alert**. It happened ${recurrence['count']} time(s) in the past 30 days.');
  }
  final alertTypeLower = alert.type.toLowerCase();

  if (alertTypeLower.contains('ammonia')) {
    insights.add('High ammonia (**${alertValue.toStringAsFixed(1)} PPM**) is often caused by animal waste or poor airflow.');
    if (hour >= 20 || hour <= 6) {
      insights.add('Happened at night. Cool air and less fan activity can trap ammonia.');
    }
    if (ineffectiveActions.contains('Improved airflow')) {
      insights.add('Just improving airflow didn\'t fix this before. The problem might be **animal waste** or **too many animals**.');
    }
  } else if (alertTypeLower.contains('temperature')) {
    final isHighTemp = alert.message.toLowerCase().contains('high');
    title = '${isHighTemp ? 'High' : 'Low'} Temperature Alert';
    
    if (isHighTemp) {
      insights.add('High temperature (**${alertValue.toStringAsFixed(1)}°C**) suggests a cooling problem or very hot weather outside.');
      if (hour >= 12 && hour <= 16) {
        insights.add('Happened in the afternoon, the hottest time of day.');
      }
      if (ineffectiveActions.contains('Activated cooling system')) {
        insights.add('Using the cooling system didn\'t prevent this alert before. The system may be **weak** or the airflow is poor.');
      }
    } else { // Low Temp
      insights.add('Low temperature (**${alertValue.toStringAsFixed(1)}°C**) points to a heater problem or cold drafts.');
      if (hour >= 22 || hour <= 5) {
        insights.add('Happened overnight when it\'s naturally colder.');
      }
      if (ineffectiveActions.contains('Activated heating system')) {
        insights.add('Using the heater didn\'t prevent this alert before. It may need a **check-up or repair**.');
      }
    }
  } else {
    insights.add('General alert. Check all systems.');
  }

  return {'title': title, 'insights': insights};
}