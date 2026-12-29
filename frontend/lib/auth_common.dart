import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'theme.dart';

const textColor = ink;
const muted = grey;

// Demo only: accounts live in memory and are lost on restart. No email is sent.
const demoOtp = '123456';
final accounts = <String, ({String password, String email, String phone})>{
  'citizen': (password: 'civic123', email: 'citizen@example.com', phone: '9876543210'),
};

void say(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

bool validPhone(String v) => RegExp(r'^[6-9]\d{9}$').hasMatch(v);
bool validEmail(String v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v);

/// Same frame as the rest of the app: clear header over the gradient backdrop.
class AuthFrame extends StatelessWidget {
  const AuthFrame(this.title, this.children, {super.key});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final back = Navigator.canPop(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: back,
        title: Text(title, style: sized(back ? 17 : 28, FontWeight.w600)),
      ),
      body: SafeArea(
        child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32), children: children),
      ),
    );
  }
}

class AuthField extends StatefulWidget {
  const AuthField(this.label, this.hint, this.controller, {super.key, this.secret = false, this.digits, this.email = false});
  final String label, hint;
  final TextEditingController controller;
  final bool secret, email;
  final int? digits; // number-only field with this maximum length

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  late bool hidden = widget.secret;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextField(
          controller: widget.controller,
          obscureText: hidden,
          keyboardType: widget.email
              ? TextInputType.emailAddress
              : widget.digits == null
                  ? null
                  : TextInputType.number,
          inputFormatters: widget.digits == null
              ? null
              : [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(widget.digits),
                ],
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: widget.hint,
            prefixText: widget.digits == 10 ? '+91 ' : null,
            suffixIcon: widget.secret
                ? IconButton(
                    tooltip: hidden ? 'Show password' : 'Hide password',
                    icon: Icon(
                        hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => hidden = !hidden),
                  )
                : null,
          ),
        ),
      );
}

class AuthButton extends StatelessWidget {
  const AuthButton(this.label, this.onTap, {super.key, this.outline = false});
  final String label;
  final VoidCallback onTap;
  final bool outline;

  @override
  Widget build(BuildContext context) =>
      Pill(label, onTap, outline: outline);
}

Widget authLink(String label, VoidCallback onTap) => Center(
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(foregroundColor: green),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );

bool isStrongPassword(String password) {
  final regex = RegExp(
    r'^(?=.*[A-Z])(?=.*\d)(?=.*[!@#$%^&*(),.?":{}|<>\-_+=]).{6,}$',
  );
  return regex.hasMatch(password);
}
