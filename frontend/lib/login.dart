import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'auth_common.dart';
import 'forgot_password.dart';
import 'main.dart';
import 'signup.dart';
import 'theme.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool isLoading = false;

  // Uses 127.0.0.1 for Chrome/Web/Windows, and 10.0.2.2 for Android Emulator
  String get baseUrl =>
      kIsWeb ? 'http://127.0.0.1:8001' : 'http://10.0.2.2:8001';

  bool isStrongPassword(String value) {
    final regex = RegExp(
      r'^(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*(),.?":{}|<>\-_+=]).{6,}$',
    );
    return regex.hasMatch(value);
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  void open(Widget page) => push(context, page);

  Future<void> logIn() async {
    final userEmail = email.text.trim();
    final userPassword = password.text;

    if (userEmail.isEmpty || userPassword.isEmpty) {
      say(context, 'Please enter both email and password.');
      return;
    }

    if (!isStrongPassword(userPassword)) {
      say(
        context,
        'Password needs 6+ chars, 1 uppercase, 1 number & 1 special symbol.',
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': userEmail,
          'password': userPassword,
        }),
      );

      if (!mounted) return;

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final role = data['user']?['role'] ?? 'citizen';
        final token = data['token'] ?? '';
        // TODO: Save token/role using shared_preferences if needed later
        debugPrint('Logged in as $role | token: $token');

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const Backdrop(child: Shell())),
        );
      } else {
        say(context, data['detail'] ?? 'Invalid email or password.');
      }
    } catch (e) {
      if (!mounted) return;
      say(context, 'Cannot connect to server. Is FastAPI running?');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthFrame('CivicCare Connect', [
        const Text('Report civic issues and track them to resolution',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: textColor)),
        const SizedBox(height: 10),
        AuthField('Email', 'Enter email', email),
        AuthField('Password', 'Enter password', password, secret: true),
        AuthButton(isLoading ? 'Logging in...' : 'Log in', () {
          if (!isLoading) logIn();
        }),
        AuthButton('Create account', () => open(const SignUpPage()), outline: true),
        authLink('Forgot password?', () => open(const ForgotPasswordPage())),
        const Text('One login page for users, supervisors, admins and super admins.',
            style: TextStyle(fontSize: 13, color: muted)),
        const SizedBox(height: 12),
        authLink('Preview staff workspaces',
            () => say(context, 'Staff workspaces are not built yet.')),
      ]);
}