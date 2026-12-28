import 'package:flutter/material.dart';
import 'auth_common.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});
  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final name = TextEditingController();
  final username = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final otp = TextEditingController();
  // The details that were checked when the OTP was requested.
  ({String username, String email, String password, String phone})? pending;

  @override
  void dispose() {
    for (final c in [name, username, password, confirm, email, phone, otp]) {
      c.dispose();
    }
    super.dispose();
  }

  void sendOtp() {
    final u = username.text.trim();
    final mail = email.text.trim().toLowerCase();
    final error = name.text.trim().isEmpty
        ? 'Enter your full name.'
        : u.isEmpty
            ? 'Choose a username.'
            : accounts.containsKey(u)
                ? 'That username is taken.'
                : !validEmail(mail)
                    ? 'Enter a valid email address.'
                    : accounts.values.any((a) => a.email == mail)
                        ? 'That email is already registered.'
                        : password.text.length < 6
                    ? 'Password needs 6 or more characters.'
                    : password.text != confirm.text
                        ? 'Passwords do not match.'
                        : !validPhone(phone.text)
                            ? 'Enter a 10-digit mobile number.'
                            : null;
    if (error != null) {
      say(context, error);
      return;
    }
    setState(() => pending = (username: u, email: mail, password: password.text, phone: phone.text));
    say(context, 'Demo OTP: $demoOtp');
  }

  void create() {
    if (otp.text != demoOtp) {
      say(context, 'Incorrect OTP.');
      return;
    }
    accounts[pending!.username] = (password: pending!.password, email: pending!.email, phone: pending!.phone);
    say(context, 'Account created. Please log in.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AuthFrame('Create account', [
        AuthField('Name', 'Enter your full name', name),
        AuthField('Username', 'Choose a username', username),
        AuthField('Email', 'Enter your email', email, email: true),
        AuthField('Password', 'Create a password', password, secret: true),
        AuthField('Confirm password', 'Re-enter password', confirm, secret: true),
        AuthField('Phone', 'Enter phone number', phone, digits: 10),
        if (pending != null) AuthField('OTP', 'Enter 6-digit OTP', otp, digits: 6),
        const SizedBox(height: 12),
        AuthButton(pending == null ? 'Send OTP' : 'Resend OTP', sendOtp, outline: true),
        if (pending != null) AuthButton('Verify and create account', create),
        authLink('Already have an account? Log in', () => Navigator.pop(context)),
      ]);
}

