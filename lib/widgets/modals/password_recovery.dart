import 'dart:developer' as developer;
import 'package:flutter/material.dart';
import 'package:pems/services/auth_service.dart';

/// Displays a modal dialog for admin password recovery, including a success confirmation step.
Future<void> passwordRecoveryModal(
  BuildContext context, {
  String title = "Password Recovery",
}) {
  final TextEditingController emailController = TextEditingController();
  String? errorText;
  bool isLoading = false;
  bool isSuccess = false;

  return showDialog(
    context: context,
    barrierDismissible: !isLoading, // Prevent dismissing while loading
    builder: (BuildContext dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          void setLoading(bool loading) {
            if (context.mounted) {
              setState(() => isLoading = loading);
            }
          }

          // Builds the initial view with the email input form.
          Widget buildInitialContent() {
            return SingleChildScrollView(
              key: const ValueKey('initial_content'),
              child: ListBody(
                children: <Widget>[
                  Text(
                    'This feature is for Admins only. Workers should contact their branch administrator for password assistance.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: "Enter your admin email",
                      prefixIcon: const Icon(Icons.email_outlined),
                      border: const OutlineInputBorder(),
                      errorText: errorText,
                    ),
                    onChanged: (_) {
                      if (errorText != null) {
                        setState(() => errorText = null);
                      }
                    },
                  ),
                ],
              ),
            );
          }

          // Builds the success view shown after the email is sent.
          Widget buildSuccessContent() {
            return Column(
              key: const ValueKey('success_content'),
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.mark_email_read_outlined,
                  color: Colors.green,
                  size: 60,
                ),
                const SizedBox(height: 16),
                Text(
                  "Check Your Inbox",
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  "We've sent a password recovery link to ${emailController.text.trim()}.",
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                Text(
                  "Please check your spam or junk folder if you don't see the email.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
            );
          }

          // Builds dialog actions based on the current state (initial, loading, or success).
          List<Widget> buildActions() {
            if (isSuccess) {
              return [
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text("Done"),
                )
              ];
            }

            return [
              TextButton(
                onPressed: isLoading
                    ? null
                    : () => Navigator.of(dialogContext).pop(),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onPressed: isLoading
                    ? null
                    : () async {
                        final email = emailController.text.trim();
                        developer.log('Password recovery initiated for email: $email');

                        final emailRegex = RegExp(r"^[a-zA-Z0-9.a-zA-Z0-9.!#$%&'*+-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+");
                        if (email.isEmpty) {
                          setState(() => errorText = "Email is required");
                          return;
                        }
                        if (!emailRegex.hasMatch(email)) {
                          setState(() => errorText = "Enter a valid email address");
                          return;
                        }

                        setState(() => errorText = null);
                        setLoading(true);

                        try {
                          final result = await resetPassword(email);

                          if (result['success']) {
                            developer.log('Password recovery email sent successfully to $email');
                            if (context.mounted) {
                              setState(() => isSuccess = true);
                            }
                          } else {
                            developer.log('Password recovery failed for $email: ${result['message']}');
                            setState(() => errorText = result['message']);
                          }
                        } catch (e) {
                          developer.log('An exception occurred during password recovery for $email: $e');
                          setState(() => errorText = 'An unexpected error occurred. Please try again.');
                        } finally {
                          setLoading(false);
                        }
                      },
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text("Send Reset Email"),
              ),
            ];
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: isSuccess ? null : Text(title),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: isSuccess ? buildSuccessContent() : buildInitialContent(),
              ),
            ),
            actions: buildActions(),
          );
        },
      );
    },
  );
}