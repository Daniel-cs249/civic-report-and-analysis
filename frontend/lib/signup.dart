
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'auth_common.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  final phone = TextEditingController();
  final otp = TextEditingController();

  bool isLoading = false;

  // Backend URL for Chrome/Web and Android Emulator
  String get baseUrl =>
      kIsWeb ? 'http://127.0.0.1:8000' : 'http://10.0.2.2:8000';

  // Registration details temporarily held in Flutter
  ({String name, String email, String password, String phone})? pending;

  // ==========================================
  // PASSWORD STRENGTH VALIDATION
  // ==========================================

  bool isStrongPassword(String value) {
    final regex = RegExp(
      r'^(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*(),.?":{}|<>\-_+=]).{8,}$',
    );

    return regex.hasMatch(value);
  }

  // ==========================================
  // DISPOSE CONTROLLERS
  // ==========================================

  @override
  void dispose() {
    for (final c in [
      name,
      email,
      password,
      confirm,
      phone,
      otp
    ]) {
  // Matches your roles table: 1=superadmin, 2=admin, 3=supervisor, 4=citizen
  static const int citizenRoleId = 4;

  // Details checked when OTP was requested
  ({String name, String email, String password, String phone})? pending;

  bool isStrongPassword(String value) {
    final regex = RegExp(
      r'^(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*(),.?":{}|<>\-_+=]).{6,}$',
    );
    return regex.hasMatch(value);
  }

  @override
  void dispose() {
    for (final c in [name, email, password, confirm, phone, otp]) {
      c.dispose();
    }

    super.dispose();
  }

  // ==========================================
  // REQUEST REGISTRATION OTP
  // ==========================================

  Future<void> sendOtp() async {
    final fullName = name.text.trim();
    final mail = email.text.trim().toLowerCase();
    final phoneNum = phone.text.trim();

    final error = fullName.isEmpty
        ? 'Enter your full name.'
        : !validEmail(mail)
            ? 'Enter a valid email address.'
            : !isStrongPassword(password.text)
                ? 'Password must have at least 8 characters, 1 uppercase letter, 1 number and 1 special symbol.'
                ? 'Password needs 6+ chars, 1 uppercase, 1 number & 1 special symbol.'
                : password.text != confirm.text
                    ? 'Passwords do not match.'
                    : !validPhone(phoneNum)
                        ? 'Enter a valid 10-digit mobile number.'
                        : null;

    if (error != null) {
      say(context, error);
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/signup/request-otp'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'name': fullName,
          'email': mail,
          'phone_no': phoneNum,
          'password': password.text,
        }),
      );

      if (!mounted) return;

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        setState(() {
          pending = (
            name: fullName,
            email: mail,
            password: password.text,
            phone: phoneNum,
          );

          otp.clear();
        });

        say(
          context,
          data['message'] ?? 'OTP sent to your email.',
        );
      } else {
        final detail = data['detail'];

        final message = detail is List && detail.isNotEmpty
            ? detail.first['msg']?.toString() ?? 'Invalid input.'
            : detail?.toString() ?? 'Failed to send OTP.';

        say(context, message);
      }
    } catch (e) {
      if (!mounted) return;

      say(
        context,
        'Cannot connect to server. Check whether FastAPI is running.',
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ==========================================
  // VERIFY OTP AND CREATE ACCOUNT
  // ==========================================

  Future<void> create() async {
    if (pending == null) {
      say(context, 'Please request an OTP first.');
      return;
    }

    if (otp.text.trim().length != 6) {
      say(context, 'Enter the 6-digit OTP.');
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/signup/verify-otp'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': pending!.email,
          'otp': otp.text.trim(),
        }),
      );

      if (!mounted) return;

      final data = jsonDecode(response.body);

      if (response.statusCode == 201) {
        say(
          context,
          'Account created successfully! Await admin approval.',
        );

        Navigator.pop(context);
      } else {
        final detail = data['detail'];

        final message = detail is List && detail.isNotEmpty
            ? detail.first['msg']?.toString() ?? 'Invalid input.'
            : detail?.toString() ?? 'OTP verification failed.';

        // FastAPI returns a list for validation errors (422) or a string for HTTPException
        final detail = data['detail'];
        final message = detail is List && detail.isNotEmpty
            ? detail.first['msg']?.toString() ?? 'Invalid input.'
            : detail?.toString() ?? 'Failed to create account.';
        say(context, message);
      }
    } catch (e) {
      if (!mounted) return;

      say(
        context,
        'Cannot connect to server. Check your backend.',
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ==========================================
  // REGISTRATION UI
  // ==========================================

  @override
  Widget build(BuildContext context) => AuthFrame(
        'Create account',
        [
          AuthField(
            'Name',
            'Enter your full name',
            name,
          ),

          AuthField(
            'Email',
            'Enter your email',
            email,
            email: true,
          ),

          AuthField(
            'Password',
            'Create a password',
            password,
            secret: true,
          ),

          AuthField(
            'Confirm password',
            'Re-enter password',
            confirm,
            secret: true,
          ),

          AuthField(
            'Phone',
            'Enter phone number',
            phone,
            digits: 10,
          ),

          if (pending != null)
            AuthField(
              'OTP',
              'Enter 6-digit OTP',
              otp,
              digits: 6,
            ),

          const SizedBox(height: 12),

          AuthButton(
            isLoading
                ? 'Please wait...'
                : pending == null
                    ? 'Send OTP'
                    : 'Resend OTP',
            () {
              if (!isLoading) {
                sendOtp();
              }
            },
            outline: true,
          ),

          if (pending != null)
            AuthButton(
              isLoading
                  ? 'Verifying...'
                  : 'Verify and create account',
              () {
                if (!isLoading) {
                  create();
                }
              },
            ),

          authLink(
            'Already have an account? Log in',
            () => Navigator.pop(context),
          ),
        ],
      );
}
