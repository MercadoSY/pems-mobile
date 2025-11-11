import 'dart:developer';
import 'package:country_code_picker/country_code_picker.dart';
import 'package:flutter/material.dart';
import 'package:pems/constants.dart';
import 'package:pems/main.dart' show setupFcm;
import 'package:pems/models/app_user.dart';
import 'package:pems/screens/main_screen.dart';
import 'package:pems/screens/registerpage.dart';
import 'package:provider/provider.dart';
import 'package:pems/services/auth_service.dart';
import 'package:pems/providers/channel_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pems/widgets/modals/password_recovery.dart';

// The sign-in screen for both admin (email) and worker (phone) users.
class SignInPage extends StatefulWidget {
  const SignInPage({Key? key}) : super(key: key);

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  bool _isPasswordObscured = true;
  bool _isLoading = false;
  final _emailOrPhoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String _selectedCountryCode = '+63';

  @override
  void dispose() {
    _emailOrPhoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Handles the user login process.
  Future<void> _performLogin() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
    });

    final authService = Provider.of<AuthService>(context, listen: false);
    final channelProvider = Provider.of<ChannelProvider>(context, listen: false);

    String loginId = _emailOrPhoneController.text.trim();
    final String password = _passwordController.text.trim();
    final bool isEmailLogin = loginId.contains('@') && loginId.contains('.');

    try {
      if (isEmailLogin) {
        await authService.signInWithEmailPassword(loginId, password);
      } else {
        String processedLoginId = loginId.replaceAll(RegExp(r'[\s-]'), '');

        if (processedLoginId.startsWith('+')) {
          // User entered a full number with country code. Re-format to match the DB standard "+XXX XXXXX".
          final RegExp e164Regex = RegExp(r'^\+(\d{1,4})(\d{6,})$');
          final match = e164Regex.firstMatch(processedLoginId);
          if (match != null) {
            processedLoginId = '+${match.group(1)} ${match.group(2)}';
          }
        } else {
          // Assumes a local number. Prepend the selected country code.
          // Remove a leading trunk '0' if present.
          if (processedLoginId.startsWith('0')) {
            processedLoginId = processedLoginId.substring(1);
          }
          processedLoginId = '$_selectedCountryCode $processedLoginId';
        }

        await authService.signInWithPhoneNumber(processedLoginId, password);
      }

      final AppUser? user = authService.currentAppUser;

      if (user != null) {
        log("SignInPage: Login successful for ${user.id}. Initializing user session.");
        await channelProvider.initializeUserChannels(user);
        await setupFcm(user);

        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const MainScreen()),
          );
        }
      } else {
        throw Exception("Login failed: User session not created.");
      }
    } catch (e) {
      log("SignInPage: Login failed - $e");
      String errorMessage = 'Login failed. Please check your credentials and connection.';
      if (e is FirebaseAuthException) {
        if (e.code == 'user-not-found' || e.code == 'wrong-password' || e.code == 'invalid-credential' || e.code == 'INVALID_LOGIN_CREDENTIALS') {
          errorMessage = 'Incorrect email or password.';
        } else if (e.code == 'too-many-requests') {
          errorMessage = 'Too many login attempts. Please try again later.';
        } else if (e.code == 'network-request-failed') {
          errorMessage = 'Network error. Please check your internet connection.';
        } else if (e.code == 'invalid-email') {
          errorMessage = 'The email address is not valid.';
        }
      } else if (e.toString().contains('Invalid branch key')) {
        errorMessage = 'Incorrect password (branch key).';
      } else if (e.toString().contains('User with this phone number not found')) {
        errorMessage = 'User with this phone number not found.';
      } else if (e.toString().contains('not associated with any branch')) {
        errorMessage = 'This worker account is not set up correctly. Please contact an administrator.';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage)),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: Colors.grey.shade400),
    );

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: screenHeight * 0.35,
                      decoration: const BoxDecoration(
                        image: DecorationImage(
                          image: AssetImage('assets/loginDesign.png'),
                          fit: BoxFit.fill,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sign in',
                            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w500, color: Colors.black.withOpacity(0.85)),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: 70,
                            height: 3.5,
                            color: AppColor.PRIMARY,
                          ),
                          const SizedBox(height: 25),
                          const Text('Email or Phone Number', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black54)),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _emailOrPhoneController,
                            decoration: InputDecoration(
                              prefixIcon: CountryCodePicker(
                                onChanged: (country) {
                                  setState(() {
                                    _selectedCountryCode = country.dialCode ?? '+63';
                                  });
                                },
                                initialSelection: 'PH',
                                favorite: const ['+63', '+1'],
                                textStyle: const TextStyle(color: Colors.black87, fontSize: 15),
                                showCountryOnly: false,
                                showOnlyCountryWhenClosed: false,
                                alignLeft: false,
                                flagWidth: 20,
                                padding: const EdgeInsets.only(left: 8.0, right: 0),
                              ),
                              hintText: 'Email or Phone Number',
                              hintStyle: const TextStyle(color: Colors.black38, fontSize: 14),
                              border: inputBorder,
                              enabledBorder: inputBorder,
                              focusedBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColor.PRIMARY)),
                              contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                            ),
                            textAlignVertical: TextAlignVertical.center,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: Colors.black87),
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your email or phone number';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
                          const Text('Password', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black54)),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _passwordController,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.lock_outline, size: 18, color: Colors.black54),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _isPasswordObscured ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  size: 18,
                                  color: Colors.black54,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _isPasswordObscured = !_isPasswordObscured;
                                  });
                                },
                              ),
                              hintText: 'Enter your password',
                              hintStyle: const TextStyle(color: Colors.black38, fontSize: 14),
                              border: inputBorder,
                              enabledBorder: inputBorder,
                              focusedBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColor.PRIMARY)),
                              contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                            ),
                            textAlignVertical: TextAlignVertical.center,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: Colors.black87),
                            obscureText: _isPasswordObscured,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your password';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(50, 30),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    alignment: Alignment.centerLeft),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (context) => const RegisterPage()),
                                  );
                                },
                                child: const Text(
                                  ' Register as Worker?',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColor.PRIMARY),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  passwordRecoveryModal(
                                    context,
                                    title: "Password Recovery",
                                  );
                                },
                                child: const Text(
                                  'Forgot Password?',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColor.PRIMARY),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 28.0),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _performLogin,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColor.PRIMARY,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  disabledBackgroundColor: AppColor.PRIMARY.withOpacity(0.6),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Text(
                        'Login',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: Colors.white),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}