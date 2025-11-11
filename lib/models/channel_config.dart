// lib/models/channel_config.dart
// Represents the configuration for a single poultry house channel.
class ChannelConfig {
  final String docId;
  final String branchName;
  final String thingSpeakChannelId;
  final String readApiKey;
  final String name;
  final String ammoniaField;
  final String tempField;
  final bool hasSensor;
  final String? ammoniaHighThreshold;
  final String? tempHighThreshold;
  final String? tempLowThreshold;

  ChannelConfig({
    required this.docId,
    required this.branchName,
    required this.thingSpeakChannelId,
    required this.readApiKey,
    required this.name,
    this.ammoniaField = "field3",
    this.tempField = "field1",
    required this.hasSensor,
    this.ammoniaHighThreshold,
    this.tempHighThreshold,
    this.tempLowThreshold,
  });

  // Creates a ChannelConfig from Firestore data.
  factory ChannelConfig.fromFirestore(
    String branchName,
    String poultryHouseKey,
    Map<String, dynamic> data,
    bool sensorStatus,
  ) {
    final alertThresholds = data['alertThreshold'] as Map<String, dynamic>?;
    return ChannelConfig(
      docId: poultryHouseKey,
      branchName: branchName,
      name: poultryHouseKey,
      hasSensor: sensorStatus,
      thingSpeakChannelId: sensorStatus ? data['databaseID']?.toString() ?? '' : '',
      readApiKey: sensorStatus ? data['databaseReadAPI']?.toString() ?? '' : '',
      ammoniaField: data['AmmoniaField']?.toString() ?? "field3",
      tempField: data['TempField']?.toString() ?? "field1",
      ammoniaHighThreshold: alertThresholds?['ammoniaHigh']?.toString(),
      tempHighThreshold: alertThresholds?['tempHigh']?.toString(),
      tempLowThreshold: alertThresholds?['tempLow']?.toString(),
    );
  }

  int get ammoniaFieldIdNumeric => int.tryParse(ammoniaField.replaceAll('field', '')) ?? 3;
  int get tempFieldIdNumeric => int.tryParse(tempField.replaceAll('field', '')) ?? 1;
  int get statusFieldIdNumeric => 4;
}