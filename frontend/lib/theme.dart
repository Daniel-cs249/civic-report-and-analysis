import 'package:material_ui/material_ui.dart';

const ground = Color(0xFFF4F6F8), ink = Color(0xFF14161A), grey = Color(0xFF545D69);
const green = Color(0xFF098527), red = Color(0xFFBE1230), line = Color(0xFFDEE3E8);

final theme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: green).copyWith(primary: green, error: red),
  scaffoldBackgroundColor: Colors.transparent,
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: line)),
    focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: green)),
  ),
);

TextStyle sized(double s, [FontWeight w = FontWeight.w400, Color c = ink]) =>
    TextStyle(fontSize: s, fontWeight: w, color: c);

/// Lavender-to-aqua wash with a fade at top and bottom.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xFFECDFF9), Color(0xFFD6C2F1), Color(0xFFAEE4F1), Color(0xFFDEF3F6)])),
        child: DecoratedBox(
          decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, .3, .72, 1],
                  colors: [ground, Color(0x00F4F6F8), Color(0x00F4F6F8), Color(0xFFF1F6F7)])),
          child: child,
        ),
      );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white.withValues(alpha: .85),
          elevation: 1,
          shadowColor: const Color(0x333C326E),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      );
}

class Pill extends StatelessWidget {
  const Pill(this.label, this.onTap, {super.key, this.icon, this.outline = false, this.color = green});
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool outline;
  final Color color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: FilledButton.icon(
          onPressed: onTap,
          icon: icon == null ? null : Icon(icon, size: 18),
          label: Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            backgroundColor: outline ? Colors.white : color,
            foregroundColor: outline ? color : Colors.white,
            side: outline ? const BorderSide(color: line) : null,
          ),
        ),
      );
}
