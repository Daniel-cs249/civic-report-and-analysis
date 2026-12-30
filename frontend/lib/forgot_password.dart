import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'auth_common.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});
  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final email = TextEditingController();
  final otp = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();

  bool isLoading = false;
  String? pending; // email the OTP was requested for

  // Uses 127.0.0.1 for Chrome/Web/Windows, and 10.0.2.2 for Android Emulator
  String get baseUrl =>
      kIsWeb ? 'http://127.0.0.1:8000' : 'http://10.0.2.2:8000';

  bool isStrongPassword(String value) {
    final regex = RegExp(
      r'^(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*(),.?":{}|<>\-_+=]).{6,}$',
    );
    return regex.hasMatch(value);
  }

  @override
  void dispose() {
    for (final c in [email, otp, password, confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void sendOtp() {
    final mail = email.text.trim().toLowerCase();
    if (!validEmail(mail)) {
      say(context, 'Enter a valid email address.');
      return;
    }
    setState(() => pending = mail);
    say(context, 'Demo OTP: $demoOtp');
  }

  Future<void> reset() async {
    final error = otp.text.trim() != demoOtp
        ? 'Incorrect OTP.'
        : !isStrongPassword(password.text)
            ? 'Password needs 6+ chars, 1 uppercase, 1 number & 1 special symbol.'
            : password.text != confirm.text
                ? 'Passwords do not match.'
                : null;

    if (error != null) {
      say(context, error);
      return;
    }
    if (pending == null) return;

    setState(() => isLoading = true);

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/forgot-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': pending,
          'new_password': password.text,
        }),
      );

      if (!mounted) return;

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        say(context, 'Password changed. Please log in.');
        Navigator.pop(context);
      } else {
        say(context, data['detail'] ?? 'Failed to reset password.');
      }
    } catch (e) {
      if (!mounted) return;
      say(context, 'Cannot connect to server. Is FastAPI running?');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthFrame('Forgot password', [
        AuthField('Email', 'Enter your registered email', email, email: true),
        if (pending != null) ...[
          AuthField('OTP', 'Enter 6-digit OTP', otp, digits: 6),
          AuthField('New password', 'Create a new password', password, secret: true),
          AuthField('Confirm password', 'Re-enter password', confirm, secret: true),
        ],
        const SizedBox(height: 12),
        AuthButton(pending == null ? 'Send OTP' : 'Resend OTP', sendOtp, outline: true),
        if (pending != null)
          AuthButton(
            isLoading ? 'Resetting...' : 'Reset password',
            () {
              if (!isLoading) reset();
            },
          ),
        authLink('Back to Log in', () => Navigator.pop(context)),
      ]);
}