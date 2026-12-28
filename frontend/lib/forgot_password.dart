import 'package:flutter/material.dart';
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
  String? pending; // email the OTP was requested for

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

  void reset() {
    final matches = accounts.entries.where((e) => e.value.email == pending);
    final error = otp.text != demoOtp || matches.isEmpty
        ? 'Could not verify those details.'
        : password.text.length < 6
            ? 'Password needs 6 or more characters.'
            : password.text != confirm.text
                ? 'Passwords do not match.'
                : null;
    if (error != null) {
      say(context, error);
      return;
    }
    final account = matches.first;
    accounts[account.key] =
        (password: password.text, email: account.value.email, phone: account.value.phone);
    say(context, 'Password changed. Please log in.');
    Navigator.pop(context);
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
        if (pending != null) AuthButton('Reset password', reset),
        authLink('Back to Log in', () => Navigator.pop(context)),
      ]);
}
