// lib/utils/prescriptive_analysis.dart
import 'dart:developer';
import 'package:pems/models/channel_config.dart';
import 'package:pems/screens/alertlogspage.dart' show UserAlert;
import 'package:pems/services/thinkspeakapi.dart';
import 'package:pems/utils/predictive_analysis.dart';

/// Recommendation object for sorting by priority.
class Recommendation {
  final String text;
  final String priority;

  Recommendation({required this.text, required this.priority});
}

/// Fetches recent data from ThingSpeak for predictive analysis.
Future<Map<String, List<Map<String, dynamic>>?>> _fetchPredictionData(ChannelConfig channelConfig) async {
  try {
    final feeds = await ThingSpeakService.fetchRecentFeeds(
      channelId: channelConfig.thingSpeakChannelId,
      readApiKey: channelConfig.readApiKey,
      results: 800,
    );

    if (feeds.isEmpty) return {'ammonia': null, 'temp': null};

    final String ammoniaField = 'field${channelConfig.ammoniaFieldIdNumeric}';
    final String tempField = 'field${channelConfig.tempFieldIdNumeric}';
    
    final List<Map<String, dynamic>> ammoniaData = [];
    final List<Map<String, dynamic>> tempData = [];

    for (var feed in feeds) {
      if (feed is Map<String, dynamic>) {
        if (feed[ammoniaField] != null) {
          ammoniaData.add({'created_at': feed['created_at'], 'value': feed[ammoniaField]});
        }
        if (feed[tempField] != null) {
          tempData.add({'created_at': feed['created_at'], 'value': feed[tempField]});
        }
      }
    }
    return {'ammonia': ammoniaData, 'temp': tempData};
  } catch (error) {
    log("Error fetching data for prediction:", error: error);
    return {'ammonia': null, 'temp': null};
  }
}

/// Generates a prescriptive analysis with recommended actions.
Future<Map<String, dynamic>> generatePrescriptiveAnalysis(UserAlert alert, ChannelConfig channelConfig, Map<String, dynamic> diagnostic) async {
  final predictionData = await _fetchPredictionData(channelConfig);
  List<Recommendation> recommendations = [];
  final String type = alert.type.toLowerCase();

  final isAmmoniaAlert = type.contains('ammonia');
  final isTempAlert = type.contains('temperature');

  if (isAmmoniaAlert && predictionData['ammonia'] != null) {
    final prediction = predictNext24Hours(predictionData['ammonia']!);
    if (prediction != null && prediction['trend'] == 'increasing') {
      recommendations.add(Recommendation(text: 'Improve airflow immediately.', priority: 'high'));
      recommendations.add(Recommendation(text: 'Check and clean animal waste.', priority: 'high'));
    }
  }

  if (isTempAlert && predictionData['temp'] != null) {
    final prediction = predictNext24Hours(predictionData['temp']!);
    final isHighTemp = alert.message.toLowerCase().contains('high');
    if (prediction != null) {
      if (prediction['trend'] == 'increasing' && isHighTemp) {
        recommendations.add(Recommendation(text: 'Activate cooling systems now.', priority: 'high'));
        recommendations.add(Recommendation(text: 'Ensure water sources are full and accessible.', priority: 'high'));
      } else if (prediction['trend'] == 'decreasing' && !isHighTemp) {
        recommendations.add(Recommendation(text: 'Activate heating systems.', priority: 'high'));
        recommendations.add(Recommendation(text: 'Check for and seal any drafts.', priority: 'high'));
      }
    }
  }

  if (isAmmoniaAlert) {
    recommendations.add(Recommendation(text: 'Clean animal waste.', priority: 'medium'));
    recommendations.add(Recommendation(text: 'Check feed and water quality.', priority: 'low'));
  }

  if (isTempAlert) {
    final isHighTemp = alert.message.toLowerCase().contains('high');
    if (isHighTemp) {
      recommendations.add(Recommendation(text: 'Improve airflow.', priority: 'medium'));
      recommendations.add(Recommendation(text: 'Increase water supply.', priority: 'medium'));
    } else {
      recommendations.add(Recommendation(text: 'Activate heating system.', priority: 'medium'));
    }
  }
  
  if ((diagnostic['insights'] as List<String>).any((i) => i.contains('recurring'))) {
    if(isAmmoniaAlert) recommendations.add(Recommendation(text: 'Review and improve animal waste management schedule.', priority: 'long-term'));
    if(isTempAlert) recommendations.add(Recommendation(text: 'Schedule climate control system maintenance.', priority: 'long-term'));
  }

  final uniqueRecs = { for (var r in recommendations) r.text: r };
  final sortedRecs = uniqueRecs.values.toList();
  const priorityOrder = {'high': 1, 'medium': 2, 'low': 3, 'long-term': 4};
  sortedRecs.sort((a, b) => priorityOrder[a.priority]!.compareTo(priorityOrder[b.priority]!));
  
  return {'recommendations': sortedRecs.map((r) => r.text).toList()};
}