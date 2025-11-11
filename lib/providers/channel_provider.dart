// lib/providers/channel_provider.dart
import 'dart:async';
import 'dart:developer';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pems/models/app_user.dart';
import 'package:pems/models/channel_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Manages the state of available and selected poultry house channels.
class ChannelProvider with ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<ChannelConfig> _availableChannels = [];
  ChannelConfig? _selectedChannel;
  bool _isLoading = false;
  String? _userIdForPrefs;

  List<ChannelConfig> get availableChannels => _availableChannels;
  ChannelConfig? get selectedChannel => _selectedChannel;
  bool get isLoading => _isLoading;

  Map<String, List<ChannelConfig>> get channelsByBranch {
    final Map<String, List<ChannelConfig>> map = {};
    for (var channel in _availableChannels) {
      (map[channel.branchName] ??= []).add(channel);
    }
    return map;
  }

  static const String _selectedChannelDocIdKeyPrefix = 'selectedChannelDocId_';
  static const String _selectedChannelBranchKeyPrefix = 'selectedChannelBranch_';

  // Initializes the list of channels available to the user.
  Future<void> initializeUserChannels(AppUser user) async {
    if (_isLoading) return;
    _isLoading = true;
    _userIdForPrefs = user.id;
    notifyListeners();
    log("ChannelProvider: Initializing channels for user ${user.id} (Admin: ${user.isAdmin})");

    try {
      _availableChannels.clear();
      List<DocumentSnapshot<Map<String, dynamic>>> branchDocs = [];

      if (user.isAdmin) {
        final branchSnapshot = await _firestore.collection('poultryHouses').get();
        branchDocs.addAll(branchSnapshot.docs);
        log("ChannelProvider: Admin user, fetched ${branchDocs.length} branches.");
      } else {
        final workerDoc = await _firestore.collection('poultryWorkers').doc(user.id).get();
        if (workerDoc.exists && workerDoc.data() != null) {
          final List<dynamic> branchRefs = workerDoc.data()!['branch'] ?? [];
          for (final ref in branchRefs) {
            if (ref is DocumentReference<Map<String, dynamic>>) {
              final branchDoc = await ref.get();
              if (branchDoc.exists) {
                branchDocs.add(branchDoc);
              }
            }
          }
          log("ChannelProvider: Worker user, fetched ${branchDocs.length} assigned branches.");
        }
      }

      for (final branchDoc in branchDocs) {
        final branchName = branchDoc.id;
        final branchData = branchDoc.data();

        if (branchData == null || branchData['houses'] == null) continue;

        final housesMap = branchData['houses'] as Map<String, dynamic>;
        
        final withSensorMap = housesMap['withSensor'] as Map<String, dynamic>?;
        withSensorMap?.forEach((key, value) {
          if (value is Map<String, dynamic>) {
            _availableChannels.add(
              ChannelConfig.fromFirestore(branchName, key, value, true),
            );
          }
        });

        final withoutSensorMap = housesMap['withoutSensor'] as Map<String, dynamic>?;
        withoutSensorMap?.forEach((key, value) {
          if (value is Map<String, dynamic>) {
            _availableChannels.add(
              ChannelConfig.fromFirestore(branchName, key, value, false),
            );
          }
        });
      }
      log("ChannelProvider: Total channels found: ${_availableChannels.length}");
      _availableChannels.sort((a, b) => a.name.compareTo(b.name));

      if (_availableChannels.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final lastSelectedDocId = prefs.getString(_selectedChannelDocIdKeyPrefix + (_userIdForPrefs ?? ''));
        final lastSelectedBranch = prefs.getString(_selectedChannelBranchKeyPrefix + (_userIdForPrefs ?? ''));

        _selectedChannel = _availableChannels.firstWhere(
          (ch) => ch.docId == lastSelectedDocId && ch.branchName == lastSelectedBranch && ch.hasSensor,
          orElse: () {
            log("ChannelProvider: Last selected channel not found or has no sensor, defaulting to the first available with a sensor.");
            return _availableChannels.firstWhere((ch) => ch.hasSensor, orElse: () => _availableChannels.first);
          },
        );
        await _saveSelectedChannelPreference();
      } else {
        _selectedChannel = null;
        log("ChannelProvider: No channels available for user ${user.id}.");
      }

    } catch (e, s) {
      log("ChannelProvider: Error initializing user channels: $e", stackTrace: s);
      _selectedChannel = null;
      _availableChannels.clear();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Changes the currently selected channel.
  Future<void> changeSelectedChannel(ChannelConfig newChannel) async {
    if (_selectedChannel?.docId != newChannel.docId || _selectedChannel?.branchName != newChannel.branchName) {
      _selectedChannel = newChannel;
      await _saveSelectedChannelPreference();
      log("ChannelProvider: Selected channel changed to ${newChannel.name} in branch ${newChannel.branchName}.");
      notifyListeners();
    }
  }

  // Saves the selected channel to local storage.
  Future<void> _saveSelectedChannelPreference() async {
    if (_selectedChannel != null && _userIdForPrefs != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_selectedChannelDocIdKeyPrefix + _userIdForPrefs!, _selectedChannel!.docId);
      await prefs.setString(_selectedChannelBranchKeyPrefix + _userIdForPrefs!, _selectedChannel!.branchName);
      log("ChannelProvider: Saved selected channel preference: ${_selectedChannel!.name}");
    }
  }

  // Clears all session data.
  void clearUserSession() {
    _availableChannels.clear();
    _selectedChannel = null;
    _userIdForPrefs = null;
    _isLoading = false;
    log("ChannelProvider: User session cleared.");
    notifyListeners();
  }
}