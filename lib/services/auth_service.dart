import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pems/models/app_user.dart';
import 'package:rxdart/rxdart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer';

// Handles all authentication logic for both Admins and Workers.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final BehaviorSubject<AppUser?> _appUserSubject = BehaviorSubject<AppUser?>.seeded(null);
  Stream<AppUser?> get appUserStream => _appUserSubject.stream;
  AppUser? get currentAppUser => _appUserSubject.value;

  static const String _workerPhoneKey = 'worker_phone';
  static const String _workerNameKey = 'worker_name';

  // Initializes the service and listens for Firebase auth state changes.
  AuthService() {
    _auth.authStateChanges().listen(_onFirebaseUserChanged);
  }

  // Handles Firebase user state changes, creating an admin AppUser if valid.
  Future<void> _onFirebaseUserChanged(User? firebaseUser) async {
    if (firebaseUser != null) {
      // Check if the user signed in with an email/password provider. This identifies admins.
      final isEmailProvider = firebaseUser.providerData.any((userInfo) => userInfo.providerId == 'password');

      if (isEmailProvider) {
        if (firebaseUser.email == null || firebaseUser.email!.isEmpty) {
          log("AuthService: Critical error - Admin user authenticated but has no email. Signing out.");
          await _auth.signOut();
          _appUserSubject.add(null);
          return;
        }
        final appUser = AppUser(id: firebaseUser.email!, isAdmin: true);
        _appUserSubject.add(appUser);
        log("AuthService: Admin user signed in via Firebase: ${appUser.id}");
      } else {
        // This is a temporary user from another auth method (e.g., phone auth during registration).
        // The AuthService should ignore this user as it's not a persistent app session.
        // The registration flow is responsible for signing this temporary user out.
        log("AuthService: Ignoring auth state change for non-email provider user (e.g., phone auth).");
      }
    } else {
      // This handles sign-out events. If our current app user is an admin, clear them.
      if (_appUserSubject.value?.isAdmin == true) {
        _appUserSubject.add(null);
        log("AuthService: Admin user signed out.");
      }
    }
  }

  // Loads a persisted worker session from local storage.
  Future<void> loadWorkerSession() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString(_workerPhoneKey);

    if (phone != null) {
      try {
        final workerDoc = await _firestore.collection('poultryWorkers').doc(phone).get();
        if (workerDoc.exists) {
          final workerData = workerDoc.data()!;
          final workerName = workerData['name'] as String? ?? 'Worker';
          final List<dynamic>? branchRefsDynamic = workerData['branch'] as List<dynamic>?;
          final List<DocumentReference> branchRefs = branchRefsDynamic?.cast<DocumentReference>() ?? [];

          final appUser = AppUser(
            id: phone,
            name: workerName,
            isAdmin: false,
            branches: branchRefs,
          );
          _appUserSubject.add(appUser);
          log("AuthService: Loaded and refreshed persisted worker session for $phone");
        } else {
          await signOut();
        }
      } catch (e) {
        log("AuthService: Failed to refresh worker session for $phone. Clearing session. Error: $e");
        await signOut();
      }
    }
  }

  // Signs in an Admin using email and password.
  Future<void> signInWithEmailPassword(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
    } catch (e) {
      log("AuthService: Admin signIn failed: $e");
      rethrow;
    }
  }

  // Signs in a Worker using phone number and branch key.
  Future<void> signInWithPhoneNumber(String phoneNumber, String branchKey) async {
    try {
      final workerDocRef = _firestore.collection('poultryWorkers').doc(phoneNumber);
      final workerDoc = await workerDocRef.get();

      if (!workerDoc.exists) {
        throw Exception('User with this phone number not found.');
      }

      final workerData = workerDoc.data();
      final workerName = workerData?['name'] as String? ?? 'Worker';
      final List<dynamic>? branchRefsDynamic = workerData?['branch'] as List<dynamic>?;

      if (branchRefsDynamic == null || branchRefsDynamic.isEmpty) {
        throw Exception('Worker is not associated with any branch.');
      }

      final List<DocumentReference> branchRefs = branchRefsDynamic.cast<DocumentReference>();
      final branchIds = branchRefs.map((ref) => ref.id).toList();

      if (branchIds.isEmpty) {
        throw Exception('Worker is not associated with any branch.');
      }

      // Performance Optimization: Fetch all branch documents in a single batch request.
      final branchesSnapshot = await _firestore
          .collection('poultryHouses')
          .where(FieldPath.documentId, whereIn: branchIds)
          .get();

      final bool isKeyValid = branchesSnapshot.docs.any((doc) {
        final branchData = doc.data();
        return branchData['key'] == branchKey;
      });

      if (!isKeyValid) {
        throw Exception('Invalid branch key.');
      }

      final appUser = AppUser(
        id: phoneNumber,
        name: workerName,
        isAdmin: false,
        branches: branchRefs,
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_workerPhoneKey, phoneNumber);
      await prefs.setString(_workerNameKey, workerName);

      _appUserSubject.add(appUser);
      log("AuthService: Worker signed in: $phoneNumber");
    } catch (e) {
      log("AuthService: Worker signIn failed: $e");
      rethrow;
    }
  }

  // Signs out the current user, whether Admin or Worker.
  Future<void> signOut() async {
    try {
      if (_appUserSubject.value?.isAdmin == true) {
        await _auth.signOut();
      } else {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_workerPhoneKey);
        await prefs.remove(_workerNameKey);
        _appUserSubject.add(null);
        log("AuthService: Worker signed out and session cleared.");
      }
    } catch (e) {
      log("AuthService: Error on signOut: $e");
      // Ensure user state is cleared even if other steps fail.
      _appUserSubject.add(null);
    }
  }

  // Disposes the user stream controller.
  void dispose() {
    _appUserSubject.close();
  }
}

// Sends a password reset email to the given address.
Future<Map<String, dynamic>> resetPassword(String email) async {
  try {
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
    return {
      "success": true,
      "message": "If an account exists, a password reset email has been sent."
    };
  } on FirebaseAuthException catch (e) {
    return {
      "success": false,
      "message": e.message ?? "An error occurred. Please try again."
    };
  }
}