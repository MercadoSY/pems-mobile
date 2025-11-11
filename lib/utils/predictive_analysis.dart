// lib/utils/predictive_analysis.dart
import 'dart:math';

/// Custom linear regression implementation to avoid adding external dependencies.
Map<String, double> _linearRegression(List<List<double>> points) {
  if (points.isEmpty) return {'slope': 0, 'intercept': 0};

  double sumX = 0, sumY = 0, sumXY = 0, sumX2 = 0;
  int n = points.length;

  for (var point in points) {
    double x = point[0];
    double y = point[1];
    sumX += x;
    sumY += y;
    sumXY += x * y;
    sumX2 += x * x;
  }

  double denominator = n * sumX2 - sumX * sumX;
  if (denominator == 0) return {'slope': 0, 'intercept': sumY / n};

  double slope = (n * sumXY - sumX * sumY) / denominator;
  double intercept = (sumY - slope * sumX) / n;

  return {'slope': slope, 'intercept': intercept};
}

/// Predicts the next value in a time series using linear regression for the next 24 hours.
Map<String, dynamic>? predictNext24Hours(List<Map<String, dynamic>> dataPoints) {
  if (dataPoints.length < 10) {
    return null; // Not enough data for a meaningful prediction
  }

  // Use up to the last 168 data points (approx. 7 days of hourly-averaged data) to focus on recent trends.
  final relevantPoints = dataPoints.sublist(max(0, dataPoints.length - 168));

  final formattedPoints = relevantPoints
      .map((p) {
        final timestamp = DateTime.tryParse(p['created_at'] as String? ?? '');
        final value = p['value'] is num ? p['value'] as num : double.tryParse(p['value']?.toString() ?? '');
        if (timestamp != null && value != null && value.isFinite) {
          return {
            'timestamp': timestamp.millisecondsSinceEpoch / (1000 * 3600), // Hours since epoch
            'value': value.toDouble(),
          };
        }
        return null;
      })
      .whereType<Map<String, dynamic>>()
      .toList();
      
  if (formattedPoints.length < 10) return null;

  final regressionPoints = formattedPoints.map((p) => [p['timestamp'] as double, p['value'] as double]).toList();
  final regressionResult = _linearRegression(regressionPoints);
  final slope = regressionResult['slope']!;
  final intercept = regressionResult['intercept']!;

  final lastTimestamp = regressionPoints.last[0];
  final nextTimestamp = lastTimestamp + 24;
  final predictedValue = max(0, slope * nextTimestamp + intercept);

  String trend = 'stable';
  final twentyFourHourChange = slope * 24;
  if (twentyFourHourChange > 0.5) trend = 'increasing';
  if (twentyFourHourChange < -0.5) trend = 'decreasing';

  return {'predictedValue': predictedValue, 'trend': trend};
}

/// Predicts the next value in a time series using linear regression for the next 7 days.
Map<String, dynamic>? predictNext7Days(List<Map<String, dynamic>> dataPoints) {
  if (dataPoints.length < 20) {
    return null; // Not enough data for a longer-term prediction
  }

  // Use up to the last 720 data points (approx. 30 days of hourly-averaged data) for weekly prediction.
  final relevantPoints = dataPoints.sublist(max(0, dataPoints.length - 720));

  final formattedPoints = relevantPoints
      .map((p) {
        final timestamp = DateTime.tryParse(p['created_at'] as String? ?? '');
        final value = p['value'] is num ? p['value'] as num : double.tryParse(p['value']?.toString() ?? '');
        if (timestamp != null && value != null && value.isFinite) {
          return {
            'timestamp': timestamp.millisecondsSinceEpoch / (1000 * 3600), // Hours since epoch
            'value': value.toDouble(),
          };
        }
        return null;
      })
      .whereType<Map<String, dynamic>>()
      .toList();

  if (formattedPoints.length < 20) return null;

  final regressionPoints = formattedPoints.map((p) => [p['timestamp'] as double, p['value'] as double]).toList();
  final regressionResult = _linearRegression(regressionPoints);
  final slope = regressionResult['slope']!;
  final intercept = regressionResult['intercept']!;
  
  // Predict the value 7 days (168 hours) from the last data point's timestamp
  final lastTimestamp = regressionPoints.last[0];
  final nextTimestamp = lastTimestamp + 168;
  final predictedValue = max(0, slope * nextTimestamp + intercept);

  // Determine the trend based on the weekly change.
  String trend = 'stable';
  final weeklyChange = slope * 168;
  if (weeklyChange > 1.0) trend = 'increasing';
  if (weeklyChange < -1.0) trend = 'decreasing';

  return {'predictedValue': predictedValue, 'trend': trend};
}