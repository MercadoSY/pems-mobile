import 'dart:developer';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:pems/screens/waitingpage.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:pems/constants.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:country_code_picker/country_code_picker.dart';
import 'package:url_launcher/url_launcher.dart';

// VAPID key for web push notifications, same as in main.dart.
const String webVapidKey = "BOVstEms9XaU_6UOsNjIv6por8NK65xpOtlI4Q-tpUtZJ5YefL4el-o1Vuxx5cDGaVyr--4CKTjTjcogOQz6v_g";

// Represents a branch for the registration dropdown.
class Branch {
  final String id;
  final String name;
  Branch({required this.id, required this.name});
}

// A screen for new workers to register for an account with OTP verification.
class RegisterPage extends StatefulWidget {
  const RegisterPage({Key? key}) : super(key: key);

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _keyController = TextEditingController();
  final _otpController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  String? _verificationId;
  ConfirmationResult? _confirmationResult;

  bool _isLoading = false;
  bool _isLoadingBranches = true;
  bool _isKeyObscured = true;
  List<Branch> _branches = [];
  String? _selectedBranchId;
  String _selectedCountryCode = '+63';
  String? _branchError;

  final _inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide(color: Colors.grey.shade400),
  );

  @override
  void initState() {
    super.initState();
    _fetchBranches();
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _keyController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  // Fetches the list of branches from Firestore to populate the dropdown.
  Future<void> _fetchBranches() async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('poultryHouses').get();
      final branches = snapshot.docs.map((doc) => Branch(id: doc.id, name: doc.id)).toList();
      if (mounted) {
        setState(() {
          _branches = branches;
          _isLoadingBranches = false;
        });
      }
    } catch (e) {
      log("Error fetching branches: $e");
      if (mounted) {
        setState(() {
          _isLoadingBranches = false;
          _branchError = "Could not load branches.";
        });
      }
    }
  }

  // Displays a dialog for the user to enter the received OTP code.
  Future<void> _showOtpDialog(String phoneNumberForDisplay) async {
    _otpController.clear();
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        bool isDialogLoading = false;
        String? dialogError;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            verifyAndRegisterAction() async {
              if (_otpController.text.trim().length != 6) {
                setDialogState(() => dialogError = 'Please enter the 6-digit OTP');
                return;
              }
              setDialogState(() {
                isDialogLoading = true;
                dialogError = null;
              });

              try {
                if (kIsWeb) {
                  if (_confirmationResult == null) throw Exception("Confirmation result not available.");
                  await _confirmationResult!.confirm(_otpController.text.trim());
                  log("Phone number successfully verified (web). Submitting registration.");
                  await _performRegistration();
                } else {
                  if (_verificationId == null) throw Exception("Verification ID not available.");
                  final credential = PhoneAuthProvider.credential(
                    verificationId: _verificationId!,
                    smsCode: _otpController.text.trim(),
                  );
                  await _verifyAndRegister(credential);
                }
              } catch (e) {
                log("Error verifying OTP from dialog: $e");
                String errorMessage = 'An unexpected error occurred. Please try again.';
                if (e is FirebaseFunctionsException) {
                  errorMessage = e.message ?? 'Registration failed.';
                } else if (e is FirebaseAuthException) {
                  errorMessage = (e.code == 'invalid-verification-code')
                      ? 'Invalid OTP. Please try again.'
                      : (e.message ?? 'Failed to verify OTP.');
                }
                setDialogState(() {
                  isDialogLoading = false;
                  dialogError = errorMessage;
                });
                if (mounted) setState(() => _isLoading = false);
              }
            }

            return AlertDialog(
              title: const Text("Enter Verification Code"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Enter the 6-digit code sent to $phoneNumberForDisplay."),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _otpController,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                    decoration: InputDecoration(
                      labelText: "OTP Code",
                      errorText: dialogError,
                    ),
                    onSubmitted: (_) => verifyAndRegisterAction(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isDialogLoading
                      ? null
                      : () {
                          Navigator.of(dialogContext).pop();
                          if (mounted) setState(() => _isLoading = false);
                        },
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: isDialogLoading ? null : verifyAndRegisterAction,
                  child: isDialogLoading
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text("Verify & Register"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Checks if a phone number is already registered or pending before sending an OTP.
  Future<bool> _checkIfUserExists(String phoneNumberWithSpace) async {
    try {
      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('checkUserExists');
      final result = await callable.call<Map<String, dynamic>>({
        'phoneNumber': phoneNumberWithSpace,
      });

      final bool exists = result.data['exists'] as bool? ?? false;
      if (exists && mounted) {
        final String message = result.data['message'] as String? ?? 'This phone number is already in use.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
        log("User existence check positive: $message");
      }
      return exists;
    } on FirebaseFunctionsException catch (e, s) {
      log("Error checking user existence via cloud function: ${e.code} - ${e.message}", stackTrace: s);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Could not verify phone number. Please try again.')),
        );
      }
      return true; // Assume exists on error to prevent OTP send
    } catch (e, s) {
      log("An unexpected error occurred during user existence check: $e", stackTrace: s);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('An error occurred. Please check your connection and try again.')),
        );
      }
      return true; // Assume exists on error to prevent OTP send
    }
  }

  // Initiates phone number verification and sends an OTP using platform-specific methods.
  Future<void> _sendOtp() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedBranchId == null) {
      setState(() => _branchError = 'Please select a branch');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    log("Initiating OTP send process for ${_phoneController.text.trim()}.");

    String rawPhoneNumber = _phoneController.text.trim();
    String sanitizedPhoneNumber = rawPhoneNumber;

    // For PH numbers (+63), remove the leading '0' if present, as it's not part of the E.164 standard.
    if (_selectedCountryCode == '+63' && rawPhoneNumber.startsWith('0')) {
      sanitizedPhoneNumber = rawPhoneNumber.substring(1);
    }

    // Phone number format for our custom Cloud Function (with space), used for DB checks
    final phoneNumberForCheck = '$_selectedCountryCode $sanitizedPhoneNumber';

    // Check if user already exists BEFORE sending OTP to prevent unnecessary costs and user friction.
    log("Checking if phone number '$phoneNumberForCheck' already exists.");
    final bool userExists = await _checkIfUserExists(phoneNumberForCheck);
    if (userExists) {
      if (mounted) setState(() => _isLoading = false);
      log("Pre-OTP check failed: User already exists or an error occurred.");
      return;
    }
    log("Phone number is available. Proceeding with OTP verification.");

    // Phone number format for Firebase Auth OTP (E.164 format, no space)
    final phoneNumberForOtp = "$_selectedCountryCode$sanitizedPhoneNumber";

    try {
      if (kIsWeb) {
        _confirmationResult = await _auth.signInWithPhoneNumber(
          phoneNumberForOtp,
          RecaptchaVerifier(
            auth: FirebaseAuthPlatform.instance,
            onSuccess: () => log('reCAPTCHA Completed!'),
            onError: (e) {
              log('reCAPTCHA Error: $e');
              if (mounted) {
                setState(() => _isLoading = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('reCAPTCHA check failed. Please try again. Error: ${e.message}')),
                );
              }
            },
            onExpired: () {
              if (mounted) {
                setState(() => _isLoading = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('reCAPTCHA verification expired. Please send the OTP again.')),
                );
              }
            },
          ),
        );
        log("OTP code sent to phone (web).");
        if (mounted) await _showOtpDialog(phoneNumberForOtp);
      } else {
        await _auth.verifyPhoneNumber(
          phoneNumber: phoneNumberForOtp,
          verificationCompleted: (PhoneAuthCredential credential) async {
            log("Phone verification completed automatically.");
            if (mounted) setState(() => _isLoading = true);
            _otpController.text = credential.smsCode ?? '';
            try {
              await _verifyAndRegister(credential);
            } catch (e) {
              log("Auto-verification failed: $e");
              if (!mounted) return;
              String errorMessage = "Automatic verification failed.";
              if (e is FirebaseFunctionsException) {
                errorMessage = e.message ?? errorMessage;
              } else if (e is FirebaseAuthException) {
                errorMessage = e.message ?? errorMessage;
              }
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage)));
              setState(() => _isLoading = false);
            }
          },
          verificationFailed: (e) => throw e,
          codeSent: (String verificationId, int? resendToken) {
            log("OTP code sent to phone.");
            if (mounted) {
              _verificationId = verificationId;
              _showOtpDialog(phoneNumberForOtp);
            }
          },
          codeAutoRetrievalTimeout: (String verificationId) {
            log("Code auto-retrieval timeout.");
            if (mounted) _verificationId = verificationId;
          },
        );
      }
    } on FirebaseAuthException catch (e) {
      log("Phone verification failed: ${e.code} - ${e.message}");
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Phone verification failed: ${e.message ?? "An unknown error occurred."}')),
        );
      }
    } catch (e) {
      log("An unexpected error occurred during OTP sending: $e");
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('An unexpected error occurred. Please try again.')),
        );
      }
    }
  }

  // Verifies credential and calls the registration function (for mobile flow).
  Future<void> _verifyAndRegister(PhoneAuthCredential credential) async {
    await _auth.signInWithCredential(credential);
    log("Phone number successfully verified. Submitting registration.");
    await _performRegistration();
  }

  // Calls the cloud function to register a new worker after OTP verification.
  Future<void> _performRegistration() async {
    try {
      String? deviceToken;
      try {
        // Attempt to get the FCM token, but don't let it block registration
        // if permissions are denied or the platform doesn't support it.
        if (kIsWeb) {
          bool isSupported = await FirebaseMessaging.instance.isSupported();
          if (isSupported) {
            log("Attempting to get FCM token for web.");
            deviceToken = await FirebaseMessaging.instance.getToken(vapidKey: webVapidKey);
          } else {
            log("FCM not supported on this browser, proceeding without a token.");
          }
        } else {
          log("Attempting to get FCM token for mobile.");
          await FirebaseMessaging.instance.requestPermission();
          deviceToken = await FirebaseMessaging.instance.getToken();
        }

        if (deviceToken != null) {
          log("Obtained device token for registration.");
        } else {
          log("Could not obtain device token. This is expected if permissions were denied or the browser isn't supported. Proceeding without it.");
        }
      } catch (e, s) {
        log("Error getting device token during registration, proceeding without it: $e", stackTrace: s);
        deviceToken = null; // Ensure token is null on any error
      }

      final functions = FirebaseFunctions.instance;
      final callable = functions.httpsCallable('registerWorker');

      // Sanitize phone number again to ensure consistency, regardless of call path.
      String rawPhoneNumber = _phoneController.text.trim();
      String sanitizedPhoneNumber = rawPhoneNumber;
      if (_selectedCountryCode == '+63' && rawPhoneNumber.startsWith('0')) {
        sanitizedPhoneNumber = rawPhoneNumber.substring(1);
      }
      final fullPhoneNumber = '$_selectedCountryCode $sanitizedPhoneNumber';

      await callable.call<Map<String, dynamic>>({
        'name': '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}',
        'phoneNumber': fullPhoneNumber,
        'registerKey': _keyController.text.trim(),
        'branchId': _selectedBranchId,
        'deviceToken': deviceToken, // Pass the nullable token
      });

      log("Registration submitted successfully to cloud function.");
      await Hive.box('appState').put('pendingPhoneNumber', fullPhoneNumber);

      if (_auth.currentUser != null) {
        await _auth.signOut();
        log("Temporary auth user signed out.");
      }

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const WaitingPage()),
        (Route<dynamic> route) => false,
      );
    } catch (e) {
      log("An error occurred during registration submission: $e");
      rethrow; // Rethrow so it can be caught by the OTP dialog's error handler
    }
  }

  // Validates name fields, ensuring they are not empty and contain only letters and spaces.
  String? _validateName(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) return 'Please enter your $fieldName';
    if (!RegExp(r'^[a-zA-Z\s]+$').hasMatch(value.trim())) return 'Please enter only letters';
    return null;
  }

  // Launches a URL.
  Future<void> _launchURL(String url) async {
    final Uri uri = Uri.parse(url);
    if (!await launchUrl(uri)) {
      log('Could not launch $url');
    }
  }

  // Creates a consistent InputDecoration for text fields.
  InputDecoration _buildInputDecoration({
    required String hintText,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      prefixIcon: Icon(icon, size: 18, color: Colors.black54),
      suffixIcon: suffixIcon,
      hintText: hintText,
      hintStyle: const TextStyle(color: Colors.black38, fontSize: 14),
      border: _inputBorder,
      enabledBorder: _inputBorder,
      focusedBorder: _inputBorder.copyWith(borderSide: const BorderSide(color: AppColor.PRIMARY)),
      disabledBorder: _inputBorder,
      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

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
                      height: screenHeight * 0.22,
                      decoration: const BoxDecoration(
                        image: DecorationImage(
                          image: AssetImage('assets/loginDesign.png'),
                          fit: BoxFit.fill,
                        ),
                      ),
                      alignment: Alignment.topLeft,
                      child: SafeArea(
                        child: Padding(
                          padding: EdgeInsets.only(left: screenWidth * 0.05, top: screenHeight * 0.015),
                          child: InkWell(
                            onTap: () => Navigator.of(context).pop(),
                            splashColor: Colors.transparent,
                            highlightColor: Colors.transparent,
                            child: Container(
                              width: screenWidth * 0.1,
                              height: screenWidth * 0.1,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColor.PRIMARY,
                                border: Border.all(color: Colors.white, width: 2.0),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 1,
                                    spreadRadius: 0.5,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Icon(
                                Icons.keyboard_arrow_left_rounded,
                                color: Colors.white,
                                size: screenWidth * 0.08,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Register',
                            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w500, color: Colors.black.withOpacity(0.85)),
                          ),
                          const SizedBox(height: 10),
                          Container(width: 70, height: 3.5, color: AppColor.PRIMARY),
                          const SizedBox(height: 25),
                          const Text('First Name', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black54)),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _firstNameController,
                            enabled: !_isLoading,
                            decoration: _buildInputDecoration(hintText: 'Enter your first name', icon: Icons.person_outline),
                            keyboardType: TextInputType.name,
                            validator: (value) => _validateName(value, 'first name'),
                          ),
                          const SizedBox(height: 20),
                          const Text('Last Name', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black54)),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _lastNameController,
                            enabled: !_isLoading,
                            decoration: _buildInputDecoration(hintText: 'Enter your last name', icon: Icons.person_outline),
                            keyboardType: TextInputType.name,
                            validator: (value) => _validateName(value, 'last name'),
                          ),
                          const SizedBox(height: 20),
                          const Text('Phone Number', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black54)),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _phoneController,
                            enabled: !_isLoading,
                            decoration: InputDecoration(
                              hintText: 'e.g. 9123456789',
                              hintStyle: const TextStyle(color: Colors.black38, fontSize: 14),
                              border: _inputBorder,
                              enabledBorder: _inputBorder,
                              focusedBorder: _inputBorder.copyWith(borderSide: const BorderSide(color: AppColor.PRIMARY)),
                              disabledBorder: _inputBorder,
                              contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                              prefixIcon: CountryCodePicker(
                                onChanged: (country) => setState(() => _selectedCountryCode = country.dialCode ?? '+63'),
                                initialSelection: 'PH',
                                favorite: const ['+63'],
                                textStyle: const TextStyle(color: Colors.black87, fontSize: 15),
                                showCountryOnly: false,
                                showOnlyCountryWhenClosed: false,
                                alignLeft: false,
                                flagWidth: 20,
                                padding: const EdgeInsets.only(left: 8.0, right: 0),
                              ),
                            ),
                            keyboardType: TextInputType.phone,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your phone number';
                              }
                              if (_selectedCountryCode == '+63') {
                                if (value.startsWith('0')) {
                                  if (value.length != 11) return 'A number starting with 0 must be 11 digits.';
                                } else {
                                  if (value.length != 10) return 'The number must be 10 digits (e.g., 9123456789).';
                                }
                              } else {
                                // Generic validation for other countries
                                if (value.length < 7 || value.length > 12) return 'Enter a valid phone number';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
                          const Text('Branch', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black54)),
                          const SizedBox(height: 8),
                          _isLoadingBranches
                              ? const Center(child: CircularProgressIndicator())
                              : DropdownMenu<String>(
                                  enabled: !_isLoading,
                                  width: screenWidth - 40.0,
                                  initialSelection: _selectedBranchId,
                                  onSelected: (String? newValue) {
                                    setState(() {
                                      _selectedBranchId = newValue;
                                      if (newValue != null) _branchError = null;
                                    });
                                  },
                                  dropdownMenuEntries: _branches.map<DropdownMenuEntry<String>>((Branch branch) {
                                    return DropdownMenuEntry<String>(value: branch.id, label: branch.name);
                                  }).toList(),
                                  leadingIcon: const Icon(Icons.home_work_outlined, size: 18, color: Colors.black54),
                                  hintText: 'Select your branch',
                                  errorText: _branchError,
                                  textStyle: const TextStyle(color: Colors.black87, fontSize: 15, fontWeight: FontWeight.w400, fontFamily: 'Poppins'),
                                  inputDecorationTheme: InputDecorationTheme(
                                    border: _inputBorder,
                                    enabledBorder: _inputBorder,
                                    focusedBorder: _inputBorder.copyWith(borderSide: const BorderSide(color: AppColor.PRIMARY)),
                                    disabledBorder: _inputBorder,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                                  ),
                                  menuStyle: MenuStyle(
                                    backgroundColor: MaterialStateProperty.all(const Color(0xFFEFF3EF)),
                                    shape: MaterialStateProperty.all(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                                    elevation: MaterialStateProperty.all(4),
                                  ),
                                ),
                          const SizedBox(height: 20),
                          const Text('Register Key', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.black54)),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _keyController,
                            obscureText: _isKeyObscured,
                            enabled: !_isLoading,
                            decoration: _buildInputDecoration(
                              hintText: 'Enter the key from your admin',
                              icon: Icons.vpn_key_outlined,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _isKeyObscured ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                  size: 18,
                                  color: Colors.black54,
                                ),
                                onPressed: () => setState(() => _isKeyObscured = !_isKeyObscured),
                              ),
                            ),
                            keyboardType: TextInputType.text,
                            validator: (value) => (value == null || value.isEmpty) ? 'Please enter the register key' : null,
                          ),
                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (kIsWeb)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                  children: [
                    const TextSpan(text: 'This site is protected by reCAPTCHA and the Google '),
                    TextSpan(
                      text: 'Privacy Policy',
                      style: const TextStyle(color: Colors.blue, decoration: TextDecoration.underline),
                      recognizer: TapGestureRecognizer()..onTap = () => _launchURL('https://policies.google.com/privacy'),
                    ),
                    const TextSpan(text: ' and '),
                    TextSpan(
                      text: 'Terms of Service',
                      style: const TextStyle(color: Colors.blue, decoration: TextDecoration.underline),
                      recognizer: TapGestureRecognizer()..onTap = () => _launchURL('https://policies.google.com/terms'),
                    ),
                    const TextSpan(text: ' apply.'),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20.0, 0, 20.0, 28.0),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _sendOtp,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColor.PRIMARY,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  disabledBackgroundColor: AppColor.PRIMARY.withOpacity(0.6),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                      )
                    : const Text('Send OTP', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: Colors.white)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}