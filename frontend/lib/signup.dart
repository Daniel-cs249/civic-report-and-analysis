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

  // Uses 127.0.0.1 for Chrome/Web/Windows, and 10.0.2.2 for Android Emulator
  String get baseUrl =>
      kIsWeb ? 'http://127.0.0.1:8000' : 'http://10.0.2.2:8000';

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

  void sendOtp() {
    final fullName = name.text.trim();
    final mail = email.text.trim().toLowerCase();
    final phoneNum = phone.text.trim();

    final error = fullName.isEmpty
        ? 'Enter your full name.'
        : !validEmail(mail)
            ? 'Enter a valid email address.'
            : !isStrongPassword(password.text)
                ? 'Password needs 6+ chars, 1 uppercase, 1 number & 1 special symbol.'
                : password.text != confirm.text
                    ? 'Passwords do not match.'
                    : !validPhone(phoneNum)
                        ? 'Enter a 10-digit mobile number.'
                        : null;

    if (error != null) {
      say(context, error);
      return;
    }

    setState(() {
      pending = (
        name: fullName,
        email: mail,
        password: password.text,
        phone: phoneNum,
      );
    });
    say(context, 'Demo OTP: $demoOtp');
  }

  Future<void> create() async {
    if (otp.text.trim() != demoOtp) {
      say(context, 'Incorrect OTP.');
      return;
    }
    if (pending == null) return;

    setState(() => isLoading = true);

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/signup'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'role_id': citizenRoleId,
          'name': pending!.name,
          'email': pending!.email,
          'phone_no': pending!.phone,
          'password': pending!.password,
        }),
      );

      if (!mounted) return;

      final data = jsonDecode(response.body);

      if (response.statusCode == 201) {
        say(context, 'Account created! Please log in.');
        Navigator.pop(context);
      } else {
        // FastAPI returns a list for validation errors (422) or a string for HTTPException
        final detail = data['detail'];
        final message = detail is List && detail.isNotEmpty
            ? detail.first['msg']?.toString() ?? 'Invalid input.'
            : detail?.toString() ?? 'Failed to create account.';
        say(context, message);
      }
    } catch (e) {
      if (!mounted) return;
      say(context, 'Cannot connect to server. Is FastAPI running?');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthFrame('Create account', [
        AuthField('Name', 'Enter your full name', name),
        AuthField('Email', 'Enter your email', email, email: true),
        AuthField('Password', 'Create a password', password, secret: true),
        AuthField('Confirm password', 'Re-enter password', confirm, secret: true),
        AuthField('Phone', 'Enter phone number', phone, digits: 10),
        if (pending != null) AuthField('OTP', 'Enter 6-digit OTP', otp, digits: 6),
        const SizedBox(height: 12),
        AuthButton(pending == null ? 'Send OTP' : 'Resend OTP', sendOtp, outline: true),
        if (pending != null)
          AuthButton(
            isLoading ? 'Creating account...' : 'Verify and create account',
            () {
              if (!isLoading) create();
            },
          ),
        authLink('Already have an account? Log in', () => Navigator.pop(context)),
      ]);
}