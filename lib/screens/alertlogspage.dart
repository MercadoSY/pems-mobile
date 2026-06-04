import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:pems/models/app_user.dart';
import 'package:pems/models/channel_config.dart';
import 'package:pems/providers/channel_provider.dart';
import 'package:pems/providers/navigation_provider.dart';
import 'package:pems/services/auth_service.dart';
import 'package:pems/services/history_service.dart';
import 'package:pems/widgets/modals/alert_analysis_modal.dart';
import 'package:pems/widgets/titlewithbutton.dart';
import 'package:pems/widgets/alerts.dart';
import 'package:pems/constants.dart';
import 'package:provider/provider.dart';
import 'dart:developer' as dev_log;

// Represents a user-specific alert object.
class UserAlert {
  final String branchId;
  final String poultryHouseId;
  final Map<String, dynamic> alertData;
  final String message;
  final Timestamp timestamp;
  final String type;
  final bool isAcknowledge;
  final List<String>? actionTaken;
  final String? acknowledgedBy;
  final List<UserAlert> olderAlerts;

  UserAlert({
    required this.branchId,
    required this.poultryHouseId,
    required this.alertData,
    required this.message,
    required this.timestamp,
    required this.type,
    required this.isAcknowledge,
    this.actionTaken,
    this.acknowledgedBy,
    this.olderAlerts = const [],
  });

  factory UserAlert.fromMap(String branchDocId, String poultryHouseKey, Map<String, dynamic> data) {
    return UserAlert(
      branchId: branchDocId,
      poultryHouseId: poultryHouseKey,
      alertData: data,
      message: data['message']?.toString() ?? 'Message not available',
      timestamp: data['timestamp'] as Timestamp? ?? Timestamp.now(),
      type: data['type']?.toString() ?? data['warning']?.toString() ?? 'unknown',
      isAcknowledge: data['isAcknowledge'] as bool? ?? false,
      actionTaken: data['actionTaken'] != null ? List<String>.from(data['actionTaken']) : null,
      acknowledgedBy: data['acknowledgedBy']?.toString(),
    );
  }

  UserAlert copyWith({
    List<UserAlert>? olderAlerts,
  }) {
    return UserAlert(
      branchId: branchId,
      poultryHouseId: poultryHouseId,
      alertData: alertData,
      message: message,
      timestamp: timestamp,
      type: type,
      isAcknowledge: isAcknowledge,
      actionTaken: actionTaken,
      acknowledgedBy: acknowledgedBy,
      olderAlerts: olderAlerts ?? this.olderAlerts,
    );
  }

  DateTime get dateTime => timestamp.toDate();
  String get formattedDate => DateFormat('MMM d, yyyy hh:mm a').format(dateTime);
  String get uniqueId => '$branchId-$poultryHouseId-${timestamp.microsecondsSinceEpoch}';
}

// Displays a log of all alerts for the user.
class AlertLogsPage extends StatefulWidget {
  const AlertLogsPage({Key? key}) : super(key: key);

  @override
  State<AlertLogsPage> createState() => _AlertLogsPageState();
}

class _AlertLogsPageState extends State<AlertLogsPage> {
  Stream<List<UserAlert>>? _alertsStream;
  AppUser? _currentUser;
  final Set<String> _acknowledgingAlerts = {};
  List<UserAlert> _allUserAlerts = [];

  static const List<String> _ammoniaActions = [
    'Cleaned animal waste',
    'Improved airflow',
    'Reduced animal capacity',
    'Checked feed and water quality',
  ];

  static const List<String> _temperatureActions = [
    'Activated cooling system',
    'Activated heating system',
    'Improved airflow',
    'Increased insulation',
  ];

  @override
  void initState() {
    super.initState();
    _currentUser = Provider.of<AuthService>(context, listen: false).currentAppUser;
    if (_currentUser != null) {
      _setupAlertsStream();
    } else {
      dev_log.log("AlertLogsPage: User not logged in.", name: 'AuthCheck');
    }
  }

  // Sets up the stream to listen for alerts from Firestore.
  void _setupAlertsStream() {
    if (_currentUser == null) return;

    final AppUser user = _currentUser!;
    Query<Map<String, dynamic>> query;

    if (user.isAdmin) {
      query = FirebaseFirestore.instance.collection('poultryHouses');
    } else {
      if (user.branches == null || user.branches!.isEmpty) {
        _alertsStream = Stream.value([]);
        return;
      }
      final branchDocIds = user.branches!.map((ref) => ref.id).toList();
      query = FirebaseFirestore.instance.collection('poultryHouses').where(FieldPath.documentId, whereIn: branchDocIds);
    }

    _alertsStream = query.snapshots().map((branchSnapshot) {
      List<UserAlert> allUserAlerts = [];
      for (var branchDoc in branchSnapshot.docs) {
        final branchData = branchDoc.data();
        final housesMap = branchData['houses'] as Map<String, dynamic>?;
        final withSensorMap = housesMap?['withSensor'] as Map<String, dynamic>?;

        withSensorMap?.forEach((poultryHouseId, poultryHouseData) {
          if (poultryHouseData is Map<String, dynamic>) {
            final List<dynamic>? alertsArray = poultryHouseData['alerts'] as List<dynamic>?;
            alertsArray?.forEach((alertMapItem) {
              if (alertMapItem is Map<String, dynamic> && alertMapItem['message'] != null && alertMapItem['timestamp'] != null) {
                allUserAlerts.add(UserAlert.fromMap(branchDoc.id, poultryHouseId, alertMapItem));
              }
            });
          }
        });
      }
      
      _allUserAlerts = allUserAlerts;

      final unacknowledgedAlerts = allUserAlerts.where((a) => !a.isAcknowledge).toList();
      final acknowledgedAlerts = allUserAlerts.where((a) => a.isAcknowledge).toList();

      // Sort unacknowledged by newest first
      unacknowledgedAlerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      acknowledgedAlerts.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      // Group unacknowledged alerts to auto-supersede similar ones
      final Map<String, UserAlert> groupedActiveAlerts = {};
      final List<UserAlert> unacknowledgedGroupedList = [];

      for (var alert in unacknowledgedAlerts) {
        final key = '${alert.branchId}-${alert.poultryHouseId}-${alert.type}';
        if (!groupedActiveAlerts.containsKey(key)) {
          // First one is the newest (since it's sorted descending)
          final groupedAlert = alert.copyWith(olderAlerts: <UserAlert>[]);
          groupedActiveAlerts[key] = groupedAlert;
          unacknowledgedGroupedList.add(groupedAlert);
        } else {
          // Add to the newest alert's olderAlerts list
          groupedActiveAlerts[key]!.olderAlerts.add(alert);
        }
      }

      final limitedAcknowledged = acknowledgedAlerts.take(10).toList();

      return [...unacknowledgedGroupedList, ...limitedAcknowledged];
    }).handleError((error, stackTrace) {
      dev_log.log("AlertLogsPage: Error in _alertsStream: $error", error: error, stackTrace: stackTrace, name: 'FirestoreStream');
      return <UserAlert>[];
    });
  }

  // Displays a styled SnackBar for feedback.
  void _showSnackBar(BuildContext context, String message, {bool isError = false}) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF00642B),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // Shows a dialog for the user to select the actions taken to resolve an alert.
  Future<List<String>?> _showAcknowledgeDialog(BuildContext context, UserAlert alert) async {
    List<String> actions;
    final String alertType = alert.type.toLowerCase();

    if (alertType == 'ammonia') {
      actions = _ammoniaActions;
    } else if (alertType == 'temperature') {
      actions = _temperatureActions;
    } else if (alertType == 'both') {
      actions = {..._ammoniaActions, ..._temperatureActions}.toList();
    } else {
      actions = ['Checked System', 'General Inspection']; // Fallback
    }

    final Set<String> selectedActions = {};

    return showDialog<List<String>>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Acknowledge Alert'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (alert.olderAlerts.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.amber.shade300),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_outline, color: Colors.amber.shade900, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Acknowledging this alert will automatically close ${alert.olderAlerts.length} older pending ${alert.type} alert(s) for this house.',
                                style: TextStyle(color: Colors.amber.shade900, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const Text('Select all actions taken to resolve this issue:'),
                    const SizedBox(height: 16),
                    ...actions.map((action) => CheckboxListTile(
                          title: Text(action),
                          value: selectedActions.contains(action),
                          onChanged: (bool? isChecked) {
                            setState(() {
                              if (isChecked == true) {
                                selectedActions.add(action);
                              } else {
                                selectedActions.remove(action);
                              }
                            });
                          },
                        )),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  child: const Text('Cancel'),
                  onPressed: () => Navigator.of(dialogContext).pop(null),
                ),
                ElevatedButton(
                  child: const Text('Confirm'),
                  onPressed: selectedActions.isEmpty ? null : () => Navigator.of(dialogContext).pop(selectedActions.toList()),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Prompts for action and marks a specific alert (and similar older alerts) as acknowledged.
  Future<void> _promptForAcknowledgeAction(BuildContext context, UserAlert alertToAcknowledge) async {
    if (!context.mounted) return;
    final alertId = alertToAcknowledge.uniqueId;
    if (_acknowledgingAlerts.contains(alertId)) return; // Prevent double taps

    final List<String>? selectedActions = await _showAcknowledgeDialog(context, alertToAcknowledge);

    if (selectedActions == null || selectedActions.isEmpty) {
      dev_log.log("Acknowledge cancelled by user or no action selected.", name: 'AcknowledgeAlert');
      return;
    }

    setState(() {
      _acknowledgingAlerts.add(alertId);
    });

    dev_log.log("Acknowledging alert for branch ${alertToAcknowledge.branchId} with actions: ${selectedActions.join(', ')}", name: 'AcknowledgeAlert');
    final DocumentReference branchDocRef = FirebaseFirestore.instance.collection('poultryHouses').doc(alertToAcknowledge.branchId);
    
    final currentUserName = _currentUser?.name ?? _currentUser?.id ?? 'Unknown User';
    final currentUserId = _currentUser?.id ?? 'System';

    int supersededCount = 0;

    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final DocumentSnapshot branchSnapshot = await transaction.get(branchDocRef);
        if (!branchSnapshot.exists) throw Exception("Branch document not found.");

        final data = branchSnapshot.data() as Map<String, dynamic>;
        final houses = data['houses'] as Map<String, dynamic>? ?? {};
        final withSensor = houses['withSensor'] as Map<String, dynamic>? ?? {};
        final poultryHouse = withSensor[alertToAcknowledge.poultryHouseId] as Map<String, dynamic>? ?? {};
        final List<dynamic> alerts = List<dynamic>.from(poultryHouse['alerts'] as List<dynamic>? ?? []);

        bool alertFoundAndUpdated = false;
        supersededCount = 0;

        final List<Map<String, dynamic>> updatedAlerts = alerts.map((alert) {
          if (alert is Map<String, dynamic>) {
            // Is exact match?
            if (alert['timestamp'] == alertToAcknowledge.timestamp && alert['message'] == alertToAcknowledge.message) {
              if (alert['isAcknowledge'] != true) {
                final updatedAlert = Map<String, dynamic>.from(alert);
                updatedAlert['isAcknowledge'] = true;
                updatedAlert['actionTaken'] = selectedActions;
                updatedAlert['acknowledgedBy'] = currentUserName;
                alertFoundAndUpdated = true;
                return updatedAlert;
              }
              return alert;
            }

            // Is older unacknowledged match of the same type? (Auto supersede)
            String alertType = alert['type']?.toString() ?? alert['warning']?.toString() ?? 'unknown';
            if (alert['isAcknowledge'] != true && alertType == alertToAcknowledge.type) {
              supersededCount++;
              final updatedAlert = Map<String, dynamic>.from(alert);
              updatedAlert['isAcknowledge'] = true;
              updatedAlert['actionTaken'] = ["No actions taken"];
              updatedAlert['acknowledgedBy'] = "$currentUserName (Auto)";
              return updatedAlert;
            }
          }
          return alert as Map<String, dynamic>;
        }).toList();

        if (alertFoundAndUpdated) {
          final String fieldPath = 'houses.withSensor.${alertToAcknowledge.poultryHouseId}.alerts';
          transaction.update(branchDocRef, {fieldPath: updatedAlerts});
        } else {
          dev_log.log("Alert to acknowledge not found in transaction.", name: 'AcknowledgeAlert');
        }
      });

      // History Logging
      String actionsString = selectedActions.join(', ');
      String historyLog = 'Acknowledged ${alertToAcknowledge.type} alert ("${alertToAcknowledge.message}") for house "${alertToAcknowledge.poultryHouseId}" in branch "${alertToAcknowledge.branchId}". Actions taken: $actionsString';
      if (supersededCount > 0) {
        historyLog += ' (Automatically superseded $supersededCount older ${alertToAcknowledge.type} alert(s)).';
      }
      await HistoryService.logAction(historyLog, currentUserId, type: 'Update');

      if (context.mounted) {
        _showSnackBar(context, 'Alert acknowledged successfully!');
      }
    } catch (e, s) {
      dev_log.log("Error acknowledging alert: $e", error: e, stackTrace: s, name: 'AcknowledgeAlert');
      if (context.mounted) {
        _showSnackBar(context, 'Failed to acknowledge alert. Please try again.', isError: true);
      }
    } finally {
      if (context.mounted) {
        setState(() {
          _acknowledgingAlerts.remove(alertId);
        });
      }
    }
  }

  // Shows the alert analysis modal dialog.
  Future<void> _showAnalysisModal(BuildContext context, UserAlert alert) async {
    final channelProvider = Provider.of<ChannelProvider>(context, listen: false);
    final allChannels = channelProvider.availableChannels;
    
    ChannelConfig? channelConfig;
    try {
      channelConfig = allChannels.firstWhere(
        (ch) => ch.docId == alert.poultryHouseId && ch.branchName == alert.branchId
      );
    } catch (e) {
      dev_log.log("Could not find channel config for alert analysis.", error: e);
      _showSnackBar(context, "Could not load analysis: poultry house data not found.", isError: true);
      return;
    }

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertAnalysisModal(
          alert: alert,
          allUserAlerts: _allUserAlerts,
          channelConfig: channelConfig!,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = Provider.of<AuthService>(context, listen: false).currentAppUser;

    return Column(
      children: [
        TitleWithBackButton(
          title: 'Alerts',
          buttonColor: AppColor.PRIMARY,
          onPressed: () => Provider.of<NavigationProvider>(context, listen: false).setIndex(0),
        ),
        if (currentUser == null)
          const Expanded(child: Center(child: Text("Please log in to view alerts.")))
        else
          Expanded(
            child: StreamBuilder<List<UserAlert>>(
              stream: _alertsStream,
              builder: (BuildContext context, AsyncSnapshot<List<UserAlert>> snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: AppColor.PRIMARY));
                }
                if (snapshot.hasError) {
                  dev_log.log("AlertLogsPage StreamBuilder Error: ${snapshot.error}", name: 'StreamBuilder');
                  return Center(child: Text('Error loading alerts. Details: ${snapshot.error}'));
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(
                    child: Text('No alerts recorded yet.', style: TextStyle(fontSize: 18, color: Colors.grey)),
                  );
                }

                final displayedAlerts = snapshot.data!;
                final unacknowledgedAlerts = displayedAlerts.where((a) => !a.isAcknowledge).toList();
                final acknowledgedAlerts = displayedAlerts.where((a) => a.isAcknowledge).toList();

                return CustomScrollView(
                  slivers: [
                    if (unacknowledgedAlerts.isEmpty && acknowledgedAlerts.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40.0),
                            child: Text(
                              'No new alerts',
                              style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                            ),
                          ),
                        ),
                      ),
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final userAlert = unacknowledgedAlerts[index];
                          final isAcknowledging = _acknowledgingAlerts.contains(userAlert.uniqueId);
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 15),
                            child: AlertWidget(
                              branchName: userAlert.branchId,
                              alertMessage: userAlert.message,
                              alertDate: userAlert.formattedDate,
                              alertType: userAlert.type,
                              isAcknowledged: userAlert.isAcknowledge,
                              olderAlertsCount: userAlert.olderAlerts.length,
                              onAcknowledge: () => _promptForAcknowledgeAction(context, userAlert),
                              onAnalyze: () => _showAnalysisModal(context, userAlert),
                              isAcknowledging: isAcknowledging,
                            ),
                          );
                        },
                        childCount: unacknowledgedAlerts.length,
                      ),
                    ),
                    if (acknowledgedAlerts.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 20.0),
                          child: Row(
                            children: [
                              const Expanded(child: Divider(thickness: 1)),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12.0),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.check_circle_outline, color: Colors.grey.shade600, size: 16),
                                    const SizedBox(width: 8),
                                    Text("Acknowledged", style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ),
                              const Expanded(child: Divider(thickness: 1)),
                            ],
                          ),
                        ),
                      ),
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final userAlert = acknowledgedAlerts[index];
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 15),
                            child: AlertWidget(
                              branchName: userAlert.branchId,
                              alertMessage: userAlert.message,
                              alertDate: userAlert.formattedDate,
                              alertType: userAlert.type,
                              isAcknowledged: userAlert.isAcknowledge,
                              actionTaken: userAlert.actionTaken,
                              acknowledgedBy: userAlert.acknowledgedBy,
                              // No onAnalyze callback passed here to make it non-clickable
                            ),
                          );
                        },
                        childCount: acknowledgedAlerts.length,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}