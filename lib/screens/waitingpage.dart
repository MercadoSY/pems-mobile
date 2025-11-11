import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:pems/constants.dart';
import 'package:pems/screens/loginpage.dart';

// A screen shown to users whose registration is pending admin approval.
class WaitingPage extends StatelessWidget {
  const WaitingPage({Key? key}) : super(key: key);

  // Clears the pending state and navigates back to the login screen.
  Future<void> _goBackToLogin(BuildContext context) async {
    final appStateBox = Hive.box('appState');
    await appStateBox.delete('pendingPhoneNumber');
    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const SignInPage()),
        (Route<dynamic> route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.hourglass_top_rounded,
                size: 80,
                color: AppColor.PRIMARY,
              ),
              const SizedBox(height: 24),
              const Text(
                'Registration Submitted',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Your registration is now pending for approval. You will receive a notification once your account has been approved.',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.black54,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),
              ElevatedButton(
                onPressed: () => _goBackToLogin(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColor.PRIMARY,
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Back to Login',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}