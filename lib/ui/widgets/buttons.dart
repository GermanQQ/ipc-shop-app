import 'package:material_ui/material_ui.dart';

/// Головна дія плитки.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.color, this.label, this.icon, this.onPressed, {super.key});

  final Color color;
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white, shape: const StadiumBorder()),
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );
}

/// Другорядна дія (наприклад, «Підключитися»).
class SecondaryButton extends StatelessWidget {
  const SecondaryButton(this.color, this.label, this.onPressed, {super.key});

  final Color color;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color, width: 1.5),
          shape: const StadiumBorder(),
        ),
        onPressed: onPressed,
        child: Text(label),
      );
}

/// Найменш помітна дія (наприклад, «Відключитися»).
class GhostButton extends StatelessWidget {
  const GhostButton(this.color, this.label, this.onPressed, {super.key});

  final Color color;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) =>
      TextButton(style: TextButton.styleFrom(foregroundColor: color), onPressed: onPressed, child: Text(label));
}
