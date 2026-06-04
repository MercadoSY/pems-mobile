import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';

/// A service to log system actions to the history collection, replicating
/// the web system's `history.js` behavior.
class HistoryService {
  HistoryService._();

  static String _formatHistoryDocId(DateTime dateObj) {
    const months = [
      "Jan", "Feb", "Mar", "Apr", "May", "Jun",
      "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
    ];
    final month = months[dateObj.month - 1];
    final day = dateObj.day.toString().padLeft(2, '0');
    final year = dateObj.year;

    int hours = dateObj.hour;
    final ampm = hours >= 12 ? 'PM' : 'AM';
    hours = hours % 12;
    hours = hours == 0 ? 12 : hours;
    final strHours = hours.toString().padLeft(2, '0');
    final strMinutes = dateObj.minute.toString().padLeft(2, '0');

    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    final randomSuffix = List.generate(4, (index) => chars[random.nextInt(chars.length)]).join();

    return '$month-$day-$year-$strHours:$strMinutes$ampm-$randomSuffix';
  }

  static String _inferActionType(String description) {
    final lowerDesc = description.toLowerCase();
    if (lowerDesc.contains('creat') || lowerDesc.contains('add')) return 'Add';
    if (lowerDesc.contains('updat') || lowerDesc.contains('chang') || lowerDesc.contains('approv') || lowerDesc.contains('acknowledg')) return 'Update';
    if (lowerDesc.contains('delet') || lowerDesc.contains('remov') || lowerDesc.contains('reject') || lowerDesc.contains('clear')) return 'Delete';
    return 'System';
  }

  /// Logs an action to Firestore
  static Future<void> logAction(String actionDesc, String userId, {String? type}) async {
    try {
      final now = DateTime.now();
      final docId = _formatHistoryDocId(now);
      final actionType = type ?? _inferActionType(actionDesc);
      
      // Pointing to the workers collection as per web architecture fallback
      final userRef = FirebaseFirestore.instance.collection('workers').doc(userId);

      await FirebaseFirestore.instance.collection('history').doc(docId).set({
        'action': actionDesc,
        'type': actionType,
        'date': Timestamp.fromDate(now),
        'user': userRef,
      });
    } catch (error) {
      // Silent failure to avoid disrupting the main user flow if logging fails
    }
  }
}