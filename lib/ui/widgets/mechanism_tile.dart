import 'package:material_ui/material_ui.dart';

/// Плитка одного механізму IPC: що це, навіщо в реальному застосунку,
/// що відбувається між процесами, і кнопки, щоб це запустити.
class MechanismTile extends StatelessWidget {
  const MechanismTile({
    super.key,
    required this.number,
    required this.icon,
    required this.color,
    required this.title,
    required this.badge,
    required this.why,
    required this.flow,
    this.actions = const [],
    this.connected,
    this.result,
  });

  final int number;
  final IconData icon;
  final Color color;
  final String title;

  /// Назва механізму, наприклад «AIDL · two-way + push».
  final String badge;

  /// Навіщо це в реальному застосунку.
  final String why;

  /// Що саме відбувається між процесами (схема «хто → кому → що»).
  final String flow;

  final List<Widget> actions;

  /// Стан bindService: null — плитка без підключення.
  final bool? connected;

  /// Остання відповідь від Auth, якщо є.
  final String? result;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(),
          const SizedBox(height: 10),
          Text(why, style: TextStyle(fontSize: 13, color: Colors.grey.shade800, height: 1.35)),
          const SizedBox(height: 8),
          _flowBox(),
          if (result != null) ...[
            const SizedBox(height: 8),
            Text(result!, style: TextStyle(fontSize: 13, color: color, fontWeight: FontWeight.w700)),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ],
      ),
    );
  }

  Widget _heading() => Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$number · $title', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  badge.toUpperCase(),
                  style: TextStyle(fontSize: 11, letterSpacing: 1, color: color, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          if (connected != null) _BindStatus(bound: connected!),
        ],
      );

  Widget _flowBox() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(12)),
        child: Text(
          flow,
          style: TextStyle(
            fontFamily: 'monospace',
            fontFamilyFallback: const ['Menlo'],
            fontSize: 11.5,
            color: Colors.grey.shade800,
            height: 1.4,
          ),
        ),
      );
}

/// Мітка «bound / offline» для плиток із bindService.
class _BindStatus extends StatelessWidget {
  const _BindStatus({required this.bound});

  final bool bound;

  @override
  Widget build(BuildContext context) {
    final c = bound ? const Color(0xFF12B886) : Colors.grey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 8, color: c),
          const SizedBox(width: 4),
          Text(bound ? 'bound' : 'offline', style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
