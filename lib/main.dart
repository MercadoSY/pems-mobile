import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:pems/constants.dart';
import 'package:pems/models/app_user.dart';
import 'package:pems/providers/navigation_provider.dart';
import 'package:pems/providers/settings_provider.dart';
import 'package:pems/services/firebase.dart';
import 'package:pems/screens/splashscreen.dart';
import 'package:provider/provider.dart';
import 'package:pems/providers/summary_data_notifier.dart';
import 'package:pems/providers/channel_provider.dart';
import 'package:pems/services/auth_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';

// VAPID key for web push notifications.
const String webVapidKey = "BOVstEms9XaU_6UOsNjIv6por8NK65xpOtlI4Q-tpUtZJ5YefL4el-o1Vuxx5cDGaVyr--4CKTjTjcogOQz6v_g";

// Handles background messages for FCM. Must be a top-level function.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }
  log("Handling a background message: ${message.messageId}");
}

// Handles local notification taps. Must be a top-level function for release builds.
@pragma('vm:entry-point')
void _onDidReceiveNotificationResponse(NotificationResponse response) {
  log('Local notification tapped with payload: ${response.payload}');
  handleNotificationTap();
}

// Defines the Android notification channel for high-importance notifications.
const AndroidNotificationChannel channel = AndroidNotificationChannel(
  'high_importance_channel', // id
  'High Importance Notifications', // title
  description: 'This channel is used for important notifications.', // description
  importance: Importance.high,
);

// Global instance of the local notifications plugin.
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

// Global navigator key to access the navigator state from outside the widget tree.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// Main entry point of the application.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  await Hive.initFlutter();
  await Hive.openBox('appState'); // Open box for app state like pending registrations

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Set auth persistence for web to ensure session is saved across refreshes.
  if (kIsWeb) {
    await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
  }

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  if (!kIsWeb) {
    await setupLocalNotifications();
  }

  runApp(
    MultiProvider(
      providers: [
        Provider<AuthService>(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => NavigationProvider()),
        ChangeNotifierProvider(create: (_) => ChannelProvider()),
        ChangeNotifierProvider(create: (_) => SummaryDataNotifier()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

// Sets up local notifications for foreground messages.
Future<void> setupLocalNotifications() async {
  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  // Use the dedicated white/transparent notification icon.
  const AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings('ic_notification');

  const InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
  );

  await flutterLocalNotificationsPlugin.initialize(
    initializationSettings,
    onDidReceiveNotificationResponse: _onDidReceiveNotificationResponse,
    onDidReceiveBackgroundNotificationResponse: _onDidReceiveNotificationResponse,
  );
}

// Handles notification tap to navigate to the Alerts page.
void handleNotificationTap() {
  final context = navigatorKey.currentContext;
  if (context != null) {
    //TODO: Handle navigation for new registration notifications
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<NavigationProvider>(context, listen: false).setIndex(2);
    });
  } else {
    log("Navigator context is null, cannot navigate on tap.");
  }
}

// Sets up FCM listeners and token handling.
Future<void> setupFcm(AppUser user) async {
  FirebaseMessaging messaging = FirebaseMessaging.instance;

  // Listen for token refreshes regardless of initial permission status.
  messaging.onTokenRefresh.listen((token) => saveTokenToFirestore(token, user));

  try {
    // For web, we can check for support first.
    if (kIsWeb) {
      bool isSupported = await FirebaseMessaging.instance.isSupported();
      if (!isSupported) {
        log("FCM notifications are not supported on this browser.");
        // We can still set up listeners but token retrieval will fail.
        await _setupFcmMessageListeners();
        return;
      }
    }

    // This may not show a prompt if not from a user gesture on some browsers (e.g., iOS Safari)
    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    log('Notification permission status: ${settings.authorizationStatus}');

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      String? fcmToken = await messaging.getToken(vapidKey: kIsWeb ? webVapidKey : null);
      log("FirebaseMessaging token: $fcmToken");
      if (fcmToken != null) {
        await saveTokenToFirestore(fcmToken, user);
      }
    } else {
      log('User has not granted notification permission.');
    }
  } catch (e, s) {
    log("Error during FCM permission request or token retrieval: $e", stackTrace: s);
    // Gracefully fail. The user can grant permissions later in settings.
  }

  // Set up message listeners regardless of permissions.
  await _setupFcmMessageListeners();
}

// Helper function to set up message listeners.
Future<void> _setupFcmMessageListeners() async {
  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
    log('Notification tapped (onMessageOpenedApp)! Data: ${message.data}');
    handleNotificationTap();
  });

  RemoteMessage? initialMessage = await FirebaseMessaging.instance.getInitialMessage();
  if (initialMessage != null) {
    log('App opened from terminated state via notification! Data: ${initialMessage.data}');
    handleNotificationTap();
  }

  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    log('Got a message whilst in the foreground!');
    log('Message data: ${message.data}');
    RemoteNotification? notification = message.notification;
    AndroidNotification? android = message.notification?.android;

    if (notification != null && android != null && !kIsWeb) {
      log('Displaying foreground notification: ${notification.title}');
      flutterLocalNotificationsPlugin.show(
        notification.hashCode,
        notification.title,
        notification.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            channel.id,
            channel.name,
            channelDescription: channel.description,
            // Use the dedicated white/transparent notification icon here as well.
            icon: 'ic_notification',
          ),
        ),
      );
    } else if (message.notification != null) {
      log('Message also contained a notification: ${message.notification}');
    }
  });
}

// Saves the FCM token to the correct document in Firestore.
Future<void> saveTokenToFirestore(String token, AppUser user) async {
  if (token.isEmpty) {
    log("FCM token is empty, not saving.");
    return;
  }

  if (user.id.isEmpty) {
    log("User ID is empty, cannot save FCM token.");
    return;
  }

  try {
    DocumentReference userDocRef;
    Map<String, dynamic> updateData;

    if (user.isAdmin) {
      String encodedEmail = user.id.replaceAll('.', ',');
      userDocRef = FirebaseFirestore.instance.collection('poultryWorkers').doc('Admins');
      updateData = {
        encodedEmail: {
          'deviceTokens': FieldValue.arrayUnion([token])
        }
      };
    } else {
      userDocRef = FirebaseFirestore.instance.collection('poultryWorkers').doc(user.id);
      updateData = {'deviceTokens': FieldValue.arrayUnion([token])};
    }

    await userDocRef.set(updateData, SetOptions(merge: true));
    log("FCM token saved for ${user.isAdmin ? 'Admin' : 'Worker'}: ${user.id}");
  } catch (e, s) {
    log("Error saving FCM token to Firestore: $e", stackTrace: s);
  }
}

// Removes a specific FCM token from the user's document in Firestore upon logout.
Future<void> removeDeviceTokenFromFirestore(String? tokenToRemove, AppUser user) async {
  if (tokenToRemove == null || tokenToRemove.isEmpty) {
    log("FCM token to remove is null or empty, nothing to do.");
    return;
  }

  if (user.id.isEmpty) {
    log("User ID is empty, cannot remove FCM token.");
    return;
  }

  try {
    DocumentReference userDocRef;
    Map<String, dynamic> updateData;

    if (user.isAdmin) {
      String encodedEmail = user.id.replaceAll('.', ',');
      userDocRef = FirebaseFirestore.instance.collection('poultryWorkers').doc('Admins');
      updateData = {'$encodedEmail.deviceTokens': FieldValue.arrayRemove([tokenToRemove])};
    } else {
      userDocRef = FirebaseFirestore.instance.collection('poultryWorkers').doc(user.id);
      updateData = {'deviceTokens': FieldValue.arrayRemove([tokenToRemove])};
    }

    await userDocRef.update(updateData);
    log("FCM token removed for ${user.isAdmin ? 'Admin' : 'Worker'}: ${user.id}");
  } catch (e, s) {
    log("Error removing FCM token from Firestore for user '${user.id}': $e", stackTrace: s);
  }
}

// The root widget of the application.
class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'PEMS-Mobile',
      theme: ThemeData(
        fontFamily: 'Poppins',
        colorScheme: ColorScheme.fromSeed(seedColor: AppColor.PRIMARY),
        scaffoldBackgroundColor: Colors.white,
        useMaterial3: true,
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
      ),
      home: const SplashScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}