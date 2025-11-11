import 'dart:async';
import 'dart:developer';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:pems/screens/registerpage.dart';
import 'package:pems/screens/waitingpage.dart';
import 'package:provider/provider.dart';
import 'package:pems/constants.dart';
import 'package:pems/models/app_user.dart';
import 'package:pems/screens/main_screen.dart';
import 'package:pems/screens/loginpage.dart';
import 'package:pems/services/auth_service.dart';
import 'package:pems/providers/channel_provider.dart';
import 'package:pems/main.dart' show navigatorKey, setupFcm;

// The initial screen of the app that handles onboarding and authentication checks.
class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;
  bool _showOnboardingUI = false;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(duration: const Duration(milliseconds: 1200), vsync: this);
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeIn));

    _scaleController = AnimationController(duration: const Duration(milliseconds: 1500), vsync: this);
    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(CurvedAnimation(parent: _scaleController, curve: Curves.elasticOut));

    _fadeController.forward();
    _scaleController.forward();

    _initializeApp();
  }

  // Decides whether to show onboarding or proceed to auth checks.
  Future<void> _initializeApp() async {
    final stopwatch = Stopwatch()..start();
    final appStateBox = Hive.box('appState');
    final hasSeenOnboarding = appStateBox.get('hasSeenOnboarding', defaultValue: false) as bool;

    // Ensure the splash screen is visible for a minimum duration for better UX.
    const minSplashDuration = Duration(seconds: 2);
    final elapsed = stopwatch.elapsed;
    if (elapsed < minSplashDuration) {
      await Future.delayed(minSplashDuration - elapsed);
    }
    if (!mounted) return;

    if (!hasSeenOnboarding) {
      log("SplashScreen: First launch detected. Displaying onboarding options.");
      setState(() {
        _showOnboardingUI = true;
      });
    } else {
      log("SplashScreen: Onboarding already seen. Proceeding with authentication check.");
      final destination = await _getDestination();
      if (mounted) {
        _navigate(destination);
      }
    }
  }

  // Determines the destination widget based on auth state, handling async session restoration.
  Future<Widget> _getDestination() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);

      // The Firebase auth state stream is the source of truth for web/admin sessions on startup.
      // We must await its first result to know if a user session is being restored.
      final firebaseUser = await FirebaseAuth.instance.userChanges().first;

      // Case 1: A Firebase user session is found.
      if (firebaseUser != null) {
        log("SplashScreen: Found active Firebase session for ${firebaseUser.uid}. Waiting for AuthService to initialize AppUser.");

        // The AuthService listens to the same stream and creates the AppUser, which may be async (e.g., Firestore fetch).
        // We poll for the AppUser object to resolve the race condition without modifying AuthService.
        AppUser? appUser;
        for (int i = 0; i < 15; i++) { // Poll for up to 3 seconds.
          appUser = authService.currentAppUser;
          if (appUser != null) break;
          await Future.delayed(const Duration(milliseconds: 200));
        }

        if (appUser != null) {
          log("SplashScreen: AppUser '${appUser.id}' initialized. Proceeding to main screen.");
          final channelProvider = Provider.of<ChannelProvider>(context, listen: false);
          await channelProvider.initializeUserChannels(appUser);
          await setupFcm(appUser);
          return const MainScreen();
        } else {
          log("SplashScreen: Timed out waiting for AppUser profile. A Firebase session exists but data could not be loaded. Signing out for safety.");
          await authService.signOut();
          return const SignInPage();
        }
      }

      // Case 2: No Firebase user. Check for a custom persisted worker session.
      await authService.loadWorkerSession();
      if (!mounted) return const SignInPage(); // Re-check mount status

      final AppUser? workerUser = authService.currentAppUser;
      if (workerUser != null) {
        log("SplashScreen: Found active worker session for ${workerUser.id}. Proceeding to main screen.");
        final channelProvider = Provider.of<ChannelProvider>(context, listen: false);
        await channelProvider.initializeUserChannels(workerUser);
        await setupFcm(workerUser);
        return const MainScreen();
      }

      // Case 3: No active session. Check for a pending registration.
      final appStateBox = Hive.box('appState');
      final pendingPhoneNumber = appStateBox.get('pendingPhoneNumber');

      if (pendingPhoneNumber != null) {
        log("SplashScreen: Found pending registration for $pendingPhoneNumber. Verifying status...");
        final workerDoc = await FirebaseFirestore.instance.collection('poultryWorkers').doc(pendingPhoneNumber).get();
        if (workerDoc.exists) {
          log("SplashScreen: User $pendingPhoneNumber has been approved. Clearing pending state.");
          await appStateBox.delete('pendingPhoneNumber');
          // Show a snackbar after navigation to the login page.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (navigatorKey.currentContext != null) {
              ScaffoldMessenger.of(navigatorKey.currentContext!).showSnackBar(
                const SnackBar(content: Text('Your registration has been approved! Please log in.')),
              );
            }
          });
          return const SignInPage();
        } else {
          log("SplashScreen: User $pendingPhoneNumber is still pending. Navigating to WaitingPage.");
          return const WaitingPage();
        }
      }

      // Case 4: No sessions, no pending registration. Navigate to login.
      log("SplashScreen: No user session or pending registration. Navigating to SignInPage.");
      Provider.of<ChannelProvider>(context, listen: false).clearUserSession();
      return const SignInPage();
    } catch (e, s) {
      log("SplashScreen: Error during auth check, defaulting to login page. Error: $e", stackTrace: s);
      if (mounted) {
        // Ensure a clean state on error.
        await Provider.of<AuthService>(context, listen: false).signOut();
        Provider.of<ChannelProvider>(context, listen: false).clearUserSession();
      }
      return const SignInPage();
    }
  }

  // Handles navigation for a new worker, ensuring a proper back stack.
  Future<void> _navigateToRegister() async {
    final box = Hive.box('appState');
    await box.put('hasSeenOnboarding', true);
    if (!mounted) return;

    // Replace splash with login, then push register. This makes login the "home" if user backs out of registration.
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const SignInPage(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) => FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 700),
      ),
    );
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const RegisterPage()),
    );
  }

  // Handles navigation for an existing user.
  Future<void> _navigateToLogin() async {
    final box = Hive.box('appState');
    await box.put('hasSeenOnboarding', true);
    if (!mounted) return;
    _navigate(const SignInPage());
  }

  // Helper method to handle navigation with a fade transition.
  void _navigate(Widget destination) {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => destination,
        transitionsBuilder: (context, animation, secondaryAnimation, child) => FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 700),
      ),
    );
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColor.PRIMARY,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: _showOnboardingUI ? _buildOnboardingUI() : _buildSplashUI(),
      ),
    );
  }

  // Builds the initial splash animation UI.
  Widget _buildSplashUI() {
    return Stack(
      key: const ValueKey('splash'),
      fit: StackFit.expand,
      children: <Widget>[
        SvgPicture.asset('assets/background_pattern.svg', fit: BoxFit.cover),
        Container(color: Colors.black.withOpacity(0.2)),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              ScaleTransition(
                scale: _scaleAnimation,
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: Image.asset('assets/appIcon.png', height: 120.0, width: 120.0),
                ),
              ),
              const SizedBox(height: 24.0),
              FadeTransition(
                opacity: _fadeAnimation,
                child: Text(
                  'P.E.M.S',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 55.0,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 2.5,
                    shadows: [
                      Shadow(blurRadius: 6.0, color: Colors.black.withOpacity(0.35), offset: const Offset(2.0, 2.0)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Builds the UI for first-time user role selection.
  Widget _buildOnboardingUI() {
    return Stack(
      key: const ValueKey('onboarding'),
      fit: StackFit.expand,
      children: <Widget>[
        SvgPicture.asset('assets/background_pattern.svg', fit: BoxFit.cover),
        Container(color: Colors.black.withOpacity(0.2)),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset('assets/appIcon.png', height: 100.0, width: 100.0),
                const SizedBox(height: 20.0),
                Text(
                  'Welcome to P.E.M.S',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 32.0,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    shadows: [
                      Shadow(blurRadius: 4.0, color: Colors.black.withOpacity(0.25), offset: const Offset(1.0, 1.0)),
                    ],
                  ),
                ),
                const SizedBox(height: 50.0),
                Text(
                  'Please select your status to continue',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 16.0,
                  ),
                ),
                const SizedBox(height: 30.0),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _navigateToRegister,
                    style: ElevatedButton.styleFrom(
                      foregroundColor: AppColor.PRIMARY,
                      backgroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'I\'m a New Worker',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 20.0),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton(
                    onPressed: _navigateToLogin,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white, width: 2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'I\'m an Existing User',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}