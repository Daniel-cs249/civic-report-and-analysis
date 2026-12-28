import 'package:flutter/material.dart';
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
  final username = TextEditingController();
  final password = TextEditingController();

  @override
  void dispose() {
    username.dispose();
    password.dispose();
    super.dispose();
  }

  void open(Widget page) =>
      push(context, page);

  void logIn() {
    final account = accounts[username.text.trim()];
    if (account == null || account.password != password.text) {
      say(context, 'Wrong username or password.');
      return;
    }
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const Backdrop(child: Shell())));
  }

  @override
  Widget build(BuildContext context) => AuthFrame('CivicCare Connect', [
        const Text('Report civic issues and track them to resolution',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: textColor)),
        const SizedBox(height: 10),
        AuthField('Username', 'Enter username', username),
        AuthField('Password', 'Enter password', password, secret: true),
        AuthButton('Log in', logIn),
        AuthButton('Create account', () => open(const SignUpPage()), outline: true),
        authLink('Forgot password?', () => open(const ForgotPasswordPage())),
        const Text('One login page for users, supervisors, admins and super admins.',
            style: TextStyle(fontSize: 13, color: muted)),
        const SizedBox(height: 12),
        authLink('Preview staff workspaces',
            () => say(context, 'Staff workspaces are not built yet.')),
      ]);
}

