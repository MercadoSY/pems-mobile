import 'dart:developer';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:pems/constants.dart';
import 'package:pems/models/app_user.dart';
import 'package:pems/providers/channel_provider.dart';
import 'package:pems/providers/navigation_provider.dart';
import 'package:pems/providers/settings_provider.dart';
import 'package:pems/providers/summary_data_notifier.dart';
import 'package:pems/screens/loginpage.dart';
import 'package:pems/services/auth_service.dart';
import 'package:pems/services/thinkspeakapi.dart';
import 'package:pems/widgets/loading_indicator.dart';
import 'package:pems/widgets/settingspage/toggleSwitchButton.dart';
import 'package:pems/widgets/titlewithbutton.dart';
import 'package:provider/provider.dart';
import 'package:pems/main.dart' show removeDeviceTokenFromFirestore, saveTokenToFirestore, webVapidKey;
import 'package:flutter/foundation.dart' show kIsWeb;

// Manages user settings and provides the logout functionality.
class SettingsPage extends StatefulWidget {
  const SettingsPage({Key? key}) : super(key: key);

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _isNotificationsEnabled = false;

  @override
  void initState() {
    super.initState();
    _initNotificationStatus();
  }

  // Checks the current notification permission status on page load.
  Future<void> _initNotificationStatus() async {
    if (!mounted) return;
    try {
      NotificationSettings settings = await FirebaseMessaging.instance.getNotificationSettings();
      if (mounted) {
        setState(() {
          _isNotificationsEnabled = settings.authorizationStatus == AuthorizationStatus.authorized;
        });
      }
    } catch (e) {
      log("Error checking notification status: $e");
    }
  }

  // Handles toggling push notification permissions.
  Future<void> _handleNotificationToggle(bool enable) async {
    if (!mounted) return;

    final authService = Provider.of<AuthService>(context, listen: false);
    final AppUser? user = authService.currentAppUser;
    if (user == null) {
      log("Cannot toggle notifications: current user is null.");
      return;
    }

    FirebaseMessaging messaging = FirebaseMessaging.instance;

    if (enable) {
      NotificationSettings settings = await messaging.requestPermission();
      final bool isAuthorized = settings.authorizationStatus == AuthorizationStatus.authorized;

      if (mounted) {
        setState(() {
          _isNotificationsEnabled = isAuthorized;
        });
      }

      if (isAuthorized) {
        log('Notification permission granted.');
        String? fcmToken = await messaging.getToken(vapidKey: kIsWeb ? webVapidKey : null);
        if (fcmToken != null) {
          await saveTokenToFirestore(fcmToken, user);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Push notifications have been enabled.')),
            );
          }
        }
      } else {
        log('User declined or has not accepted notification permission');
      }
    } else {
      // Unsubscribe the device by removing its token from Firestore.
      try {
        String? fcmToken = await messaging.getToken(vapidKey: kIsWeb ? webVapidKey : null);
        if (fcmToken != null) {
          await removeDeviceTokenFromFirestore(fcmToken, user);
        }
        // Note: This does not revoke the OS permission, but it stops our server from sending pushes.
        if (mounted) {
          setState(() {
            _isNotificationsEnabled = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('You have been unsubscribed from push notifications.'),
            ),
          );
        }
      } catch (e, s) {
        log("Error unsubscribing from notifications: $e", stackTrace: s);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not unsubscribe: $e')),
          );
        }
      }
    }
  }

  // Handles the complete logout process for the user.
  Future<void> _logout() async {
    if (!mounted) return;

    // Show a loading overlay immediately to mask the UI transition
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const Scaffold(
          body: LoadingIndicator(text: "Logging out..."),
        ),
        transitionDuration: Duration.zero,
      ),
    );

    // Delay slightly to allow the loading screen to render
    await Future.delayed(const Duration(milliseconds: 50));

    final authService = Provider.of<AuthService>(context, listen: false);
    final channelProvider = Provider.of<ChannelProvider>(context, listen: false);
    final summaryNotifier = Provider.of<SummaryDataNotifier>(context, listen: false);
    final AppUser? currentUser = authService.currentAppUser;

    if (currentUser != null) {
      try {
        log("SettingsPage: Attempting to remove FCM token for ${currentUser.id} on logout.");
        String? fcmToken = await FirebaseMessaging.instance.getToken(vapidKey: kIsWeb ? webVapidKey : null);

        if (fcmToken != null) {
          await removeDeviceTokenFromFirestore(fcmToken, currentUser);
        }
      } catch (e) {
        log("SettingsPage: Error retrieving or removing FCM token during logout: $e");
      }
    }

    log("SettingsPage: Clearing all Hive caches for user's channels on logout.");
    for (var chConfig in channelProvider.availableChannels) {
      await ThingSpeakService.clearAllCachesForChannel(chConfig.thingSpeakChannelId);
    }

    // Reset providers before signing out
    channelProvider.clearUserSession();
    summaryNotifier.resetState();
    Provider.of<NavigationProvider>(context, listen: false).setIndex(0);

    await authService.signOut();

    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const SignInPage()),
        (Route<dynamic> route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TitleWithBackButton(
          title: 'Settings',
          buttonColor: AppColor.PRIMARY,
          onPressed: () => Provider.of<NavigationProvider>(context, listen: false).setIndex(0),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40.0),
            child: ListView(
              children: <Widget>[
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 10.0),
                  leading: const Icon(Icons.thermostat_auto_rounded, color: AppColor.PRIMARY, size: 32),
                  title: const Text(
                    'Temperature Unit',
                    style: TextStyle(fontSize: 16, fontFamily: 'Poppins', fontWeight: FontWeight.w400),
                  ),
                  trailing: Consumer<SettingsProvider>(
                    builder: (context, settingsProvider, _) {
                      return CustomToggleSwitch(
                        width: 95,
                        height: 38,
                        value: settingsProvider.isCelsius,
                        textLeft: "°F",
                        colorLeft: Colors.orange.shade600,
                        textRight: "°C",
                        colorRight: AppColor.PRIMARY,
                        onChanged: (isRight) {
                          settingsProvider.setTemperatureUnit(isRight);
                          log("Temperature unit changed to: ${isRight ? 'Celsius' : 'Fahrenheit'}");
                        },
                      );
                    },
                  ),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 10.0),
                  leading: const Icon(Icons.notifications_active_rounded, color: AppColor.PRIMARY, size: 32),
                  title: const Text('Push Notifications', style: TextStyle(fontSize: 16, fontFamily: 'Poppins', fontWeight: FontWeight.w400)),
                  trailing: CustomToggleSwitch(
                    width: 95,
                    height: 38,
                    value: _isNotificationsEnabled,
                    textLeft: "OFF",
                    colorLeft: Colors.grey.shade500,
                    textRight: "ON",
                    colorRight: Colors.green.shade600,
                    onChanged: (isRight) {
                      _handleNotificationToggle(isRight);
                    },
                  ),
                ),
                const SizedBox(height: 50),
                const Divider(height: 20),
                const SizedBox(height: 30),
                Center(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.logout_rounded, color: Colors.white, size: 26),
                    label: const Text('Logout', style: TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.w600, fontFamily: 'Poppins')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent.shade400,
                      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                      fixedSize: Size.fromWidth(MediaQuery.of(context).size.width * 0.65),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.red.shade700, width: 4),
                      ),
                      elevation: 4,
                    ),
                    onPressed: () async {
                      bool? confirmLogout = await showDialog<bool>(
                        context: context,
                        builder: (BuildContext dialogContext) {
                          return AlertDialog(
                            title: const Text('Confirm Logout', style: TextStyle(fontWeight: FontWeight.bold)),
                            content: const Text('Are you sure you want to log out from PEMS?', style: TextStyle(fontSize: 16)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                            actionsAlignment: MainAxisAlignment.end,
                            actions: <Widget>[
                              TextButton(
                                child: const Text('Cancel', style: TextStyle(fontSize: 15, color: Colors.grey)),
                                onPressed: () => Navigator.of(dialogContext).pop(false),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
                                child: const Text('Logout', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                onPressed: () => Navigator.of(dialogContext).pop(true),
                              ),
                            ],
                          );
                        },
                      );
                      if (confirmLogout == true) {
                        await _logout();
                      }
                    },
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ],
    );
  }
}