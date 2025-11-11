// lib/screens/homepage.dart
import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pems/constants.dart';
import 'package:pems/models/channel_config.dart';
import 'package:pems/providers/channel_provider.dart';
import 'package:pems/providers/navigation_provider.dart';
import 'package:pems/providers/settings_provider.dart';
import 'package:pems/providers/summary_data_notifier.dart';
import 'package:pems/screens/loginpage.dart';
import 'package:pems/services/auth_service.dart';
import 'package:pems/services/thinkspeakapi.dart';
import 'package:pems/widgets/homepage/livetracker.dart';
import 'package:pems/widgets/homepage/buttons.dart';
import 'package:pems/widgets/loading_indicator.dart';
import 'package:provider/provider.dart';
import 'package:rxdart/rxdart.dart';

// The main screen of the application, showing live data and navigation.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  late TabController _tabController;
  Timer? _dataRefreshTimer;
  StreamSubscription? _authSubscription;
  StreamSubscription? _unreadAlertsSubscription;
  ChannelProvider? _channelProviderInstance;

  String _temperature = HomeTabContent.loadingText;
  String _ammonia = HomeTabContent.loadingText;
  // ignore: unused_field
  String _deviceStatus = HomeTabContent.loadingText;
  bool _isLoadingData = true;
  bool _isChangingChannel = false; // New state for channel change loading

  final BehaviorSubject<int> _unreadAlertsCountSubject = BehaviorSubject.seeded(0);
  Stream<int> get _unreadAlertsCountStream => _unreadAlertsCountSubject.stream;

  static const String ammoniaTabTitle = 'Ammonia';
  static const String climateTabTitle = 'Temperature';
  static const String ammoniaLabel = 'Ammonia';
  static const String climateLabel = 'Temperature';
  static const String ammoniaUnit = ' ppm';
  static const String summaryButtonText = 'Environment Data';
  static const String alertsButtonText = 'Alerts Logs';
  static const String ammoniaIconPath = 'assets/icon_ammonia.png';
  static const String climateIconPath = 'assets/icon_climate.png';
  static const int dataRefreshIntervalSeconds = 15;

  final List<Tab> _tabs = const [
    Tab(text: ammoniaTabTitle),
    Tab(text: climateTabTitle),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final authService = Provider.of<AuthService>(context, listen: false);
      _authSubscription = authService.appUserStream.listen((user) {
        if (!mounted) return;
        if (user == null) {
          developer.log("HomePage: Auth state changed to null, navigating to SignInPage.");
          _unreadAlertsCountSubject.add(0);
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const SignInPage()),
            (route) => false,
          );
        } else {
          _setupUnreadAlertsStream();
        }
      });

      _channelProviderInstance = Provider.of<ChannelProvider>(context, listen: false);
      _channelProviderInstance!.addListener(_handleChannelChange);

      if (authService.currentAppUser != null) {
        _setupUnreadAlertsStream();
      }

      if (_channelProviderInstance!.selectedChannel != null) {
        _loadThingSpeakData(_channelProviderInstance!.selectedChannel!, forceNewChannel: true);
      } else if (!_channelProviderInstance!.isLoading) {
        developer.log("HomePage initState: No channel selected.");
        if (mounted) {
          setState(() {
            _temperature = HomeTabContent.notAvailableText;
            _ammonia = HomeTabContent.notAvailableText;
            _deviceStatus = HomeTabContent.notAvailableText;
            _isLoadingData = false;
          });
        }
      }
      _startDataRefreshTimer();
    });
  }

  // Sets up the stream to listen for unread alerts from Firestore.
  void _setupUnreadAlertsStream() {
    _unreadAlertsSubscription?.cancel();

    final channelProvider = Provider.of<ChannelProvider>(context, listen: false);
    final branches = channelProvider.channelsByBranch.keys.toSet();

    if (branches.isEmpty) {
      _unreadAlertsCountSubject.add(0);
      return;
    }

    developer.log("HomePage: Setting up unread alerts stream for branches: $branches");

    List<Stream<DocumentSnapshot<Map<String, dynamic>>>> streamList =
        branches.map((branchName) => FirebaseFirestore.instance.collection('poultryHouses').doc(branchName).snapshots()).toList();

    _unreadAlertsSubscription = Rx.combineLatest(streamList, (List<DocumentSnapshot> snapshots) {
      int totalUnreadCount = 0;
      for (final snapshot in snapshots) {
        if (snapshot.exists) {
          final branchData = snapshot.data() as Map<String, dynamic>;
          final housesMap = branchData['houses'] as Map<String, dynamic>?;
          final withSensorMap = housesMap?['withSensor'] as Map<String, dynamic>?;

          withSensorMap?.forEach((_, poultryHouseData) {
            if (poultryHouseData is Map<String, dynamic>) {
              final List<dynamic>? alertsArray = poultryHouseData['alerts'] as List<dynamic>?;
              if (alertsArray != null) {
                totalUnreadCount += alertsArray.where((alert) => alert is Map && (alert['isAcknowledge'] as bool? ?? false) == false).length;
              }
            }
          });
        }
      }
      return totalUnreadCount;
    }).listen((count) {
      if (mounted) {
        _unreadAlertsCountSubject.add(count);
        developer.log("HomePage: Unread alerts count updated: $count");
      }
    }, onError: (error, stackTrace) {
      developer.log("HomePage: Error in _unreadAlertsCountStream: $error", error: error, stackTrace: stackTrace);
      if (mounted) _unreadAlertsCountSubject.add(0);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _dataRefreshTimer?.cancel();
    _channelProviderInstance?.removeListener(_handleChannelChange);
    _authSubscription?.cancel();
    _unreadAlertsSubscription?.cancel();
    _unreadAlertsCountSubject.close();
    super.dispose();
  }

  // Handles changes to the selected channel by reloading data.
  void _handleChannelChange() {
    if (!mounted) return;
    final channelProvider = _channelProviderInstance ?? Provider.of<ChannelProvider>(context, listen: false);
    developer.log("HomePage: ChannelProvider notified a change. Selected: ${channelProvider.selectedChannel?.name}. Reloading live data.");

    setState(() {
      _isChangingChannel = true; // Show loading indicator
    });

    _setupUnreadAlertsStream();

    if (channelProvider.selectedChannel != null) {
      _loadThingSpeakData(channelProvider.selectedChannel!, forceNewChannel: true);
    } else {
      if (mounted) {
        setState(() {
          _temperature = HomeTabContent.notAvailableText;
          _ammonia = HomeTabContent.notAvailableText;
          _deviceStatus = HomeTabContent.notAvailableText;
          _isLoadingData = false;
          _isChangingChannel = false;
        });
      }
    }
  }

  // Starts a timer to periodically refresh live data.
  void _startDataRefreshTimer() {
    _dataRefreshTimer?.cancel();
    _dataRefreshTimer = Timer.periodic(const Duration(seconds: dataRefreshIntervalSeconds), (timer) async {
      if (mounted && !_isChangingChannel) { // Don't refresh if already changing channel
        final channelProvider = _channelProviderInstance ?? Provider.of<ChannelProvider>(context, listen: false);
        if (channelProvider.selectedChannel != null) {
          await _loadThingSpeakData(channelProvider.selectedChannel!);
        }
      } else if (!mounted) {
        timer.cancel();
      }
    });
  }

  // Fetches the latest data from ThingSpeak for the selected channel.
  Future<void> _loadThingSpeakData(ChannelConfig channelConfig, {bool forceNewChannel = false}) async {
    if (!mounted) return;

    if (forceNewChannel) {
      if (mounted) {
        setState(() {
          _isLoadingData = true;
        });
      }
    } else if (_isLoadingData) {
      return;
    }

    developer.log("HomePage: Loading ThingSpeak data for ${channelConfig.name}");

    try {
      final data = await ThingSpeakService.fetchLatestData(
        channelId: channelConfig.thingSpeakChannelId,
        readApiKey: channelConfig.readApiKey,
        forceRefresh: forceNewChannel,
      );

      if (!mounted) return;

      final String fetchedDeviceStatus = data['field${channelConfig.statusFieldIdNumeric}'] ?? HomeTabContent.notAvailableText;
      String newTemperature = HomeTabContent.notAvailableText;
      String newAmmonia = HomeTabContent.notAvailableText;

      if (fetchedDeviceStatus == '0.00') {
        newTemperature = HomeTabContent.offlineText;
        newAmmonia = HomeTabContent.offlineText;
      } else {
        newTemperature = data['field${channelConfig.tempFieldIdNumeric}'] ?? HomeTabContent.notAvailableText;
        newAmmonia = data['field${channelConfig.ammoniaFieldIdNumeric}'] ?? HomeTabContent.notAvailableText;
      }

      setState(() {
        _deviceStatus = fetchedDeviceStatus;
        _temperature = newTemperature;
        _ammonia = newAmmonia;
        _isLoadingData = false;
        _isChangingChannel = false; // Hide loading indicator
      });
    } catch (e, s) {
      developer.log("HomePage: Error loading ThingSpeak data for ${channelConfig.name}: $e", stackTrace: s);
      if (mounted) {
        setState(() {
          _deviceStatus = HomeTabContent.errorText;
          _temperature = HomeTabContent.errorText;
          _ammonia = HomeTabContent.errorText;
          _isLoadingData = false;
          _isChangingChannel = false; // Hide loading indicator
        });
      }
    }
  }

  // Initiates data load for summary and navigates to the summary page.
  void _navigateToSummary() {
    final summaryNotifier = Provider.of<SummaryDataNotifier>(context, listen: false);
    final channelProvider = Provider.of<ChannelProvider>(context, listen: false);
    final navProvider = Provider.of<NavigationProvider>(context, listen: false);

    final ChannelConfig? currentChannel = channelProvider.selectedChannel;
    if (currentChannel != null) {
      summaryNotifier.loadInitialSummaryData(channelConfig: currentChannel, forceApiRefresh: true);
      navProvider.setIndex(1); // Navigate to SummaryPage
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select a poultry house first.")), 
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final buttonWidth = min(screenWidth * 0.85, 500.0);

    return Consumer2<ChannelProvider, SettingsProvider>(
      builder: (context, channelProvider, settingsProvider, child) {
        final selectedChannel = channelProvider.selectedChannel;

        if (channelProvider.isLoading) {
          return const Center(child: CircularProgressIndicator(color: AppColor.PRIMARY));
        }

        if (!channelProvider.isLoading && channelProvider.availableChannels.isEmpty) {
          return Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.info_outline, size: screenWidth * 0.15, color: Colors.grey.shade700),
                  SizedBox(height: screenHeight * 0.03),
                  Text(
                    "No Poultry Houses Found",
                    style: TextStyle(fontSize: screenWidth * 0.055, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: screenHeight * 0.015),
                  Text(
                    "No poultry houses are assigned to your account. Please contact an administrator for assistance.",
                    style: TextStyle(fontSize: screenWidth * 0.04, color: Colors.grey.shade800),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        if (selectedChannel == null) {
          return Center(
              child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(color: AppColor.PRIMARY),
              SizedBox(height: screenHeight * 0.02),
              const Text("Finalizing setup..."),
            ],
          ));
        }

        if (_isChangingChannel) {
          return LoadingIndicator(text: "Loading data for\n${selectedChannel.name}");
        }


        String displayTemperature = _temperature;
        if (double.tryParse(_temperature) != null) {
          double rawTemp = double.parse(_temperature);
          double convertedTemp = settingsProvider.isCelsius
              ? rawTemp
              : (rawTemp * 9 / 5) + 32; // convert to °F if needed
          displayTemperature = convertedTemp.toStringAsFixed(1);
        }

        return _isLoadingData
            ? const Center(child: CircularProgressIndicator(color: AppColor.PRIMARY))
            : Column(
                children: [
                  SizedBox(height: screenHeight * 0.04),
                  HomeTabBar(tabController: _tabController, tabs: _tabs),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      physics: const BouncingScrollPhysics(),
                      children: [
                        HomeTabContent(
                          iconPath: ammoniaIconPath,
                          rawValue: _ammonia,
                          unit: ammoniaUnit,
                          label: ammoniaLabel,
                          highThreshold: selectedChannel.ammoniaHighThreshold,
                        ),
                        HomeTabContent(
                          iconPath: climateIconPath,
                          rawValue: displayTemperature,
                          unit: settingsProvider.isCelsius ? "°C" : "°F", 
                          label: climateLabel,
                          highThreshold: selectedChannel.tempHighThreshold,
                          lowThreshold: selectedChannel.tempLowThreshold,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(screenWidth * 0.04, 10.0, screenWidth * 0.04, screenHeight * 0.05),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        HomePageActionButton(
                          width: buttonWidth,
                          onPressed: _navigateToSummary,
                          icon: Icons.insights_rounded,
                          label: summaryButtonText,
                        ),
                        SizedBox(height: screenHeight * 0.025),
                        HomePageActionButton(
                          width: buttonWidth,
                          onPressed: () => Provider.of<NavigationProvider>(context, listen: false).setIndex(2),
                          icon: Icons.notifications_active_rounded,
                          label: alertsButtonText,
                          badge: UnreadAlertBadge(stream: _unreadAlertsCountStream),
                        ),
                      ],
                    ),
                  ),
                ],
              );
      },
    );
  }
}