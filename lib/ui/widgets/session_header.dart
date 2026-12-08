import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

/// Градієнтна шапка: назва, PID процесу Shop і картка поточної сесії.
class SessionHeader extends StatelessWidget {
  const SessionHeader({super.key, required this.pid, required this.account, required this.token});

  final int? pid;
  final String? account;
  final String? token;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [ShopColors.violet, ShopColors.purple, ShopColors.pink],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _TitleRow(pid: pid),
              const SizedBox(height: 16),
              _SessionCard(account: account, token: token),
            ],
          ),
        ),
      ),
    );
  }
}

class _TitleRow extends StatelessWidget {
  const _TitleRow({required this.pid});

  final int? pid;

  @override
  Widget build(BuildContext context) {
    final glass = BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(16));
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: glass,
          child: const Icon(Icons.shopping_bag_rounded, color: Colors.white, size: 28),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Shop', style: TextStyle(fontSize: 26, color: Colors.white, fontWeight: FontWeight.w800)),
              Text('клієнт · хоче вхід без пароля', style: TextStyle(fontSize: 13, color: Colors.white70)),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: glass.copyWith(borderRadius: BorderRadius.circular(20)),
          child: Text('PID ${pid ?? '…'}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.account, required this.token});

  final String? account;
  final String? token;

  @override
  Widget build(BuildContext context) {
    final signedIn = account != null && token != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: signedIn ? ShopColors.messenger : Colors.grey.shade300,
            child: Icon(
              signedIn ? Icons.person_rounded : Icons.person_outline_rounded,
              color: signedIn ? Colors.white : Colors.grey.shade600,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  signedIn ? 'Вітаємо, $account' : 'Ви гість',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                Text(
                  signedIn ? 'токен від $authName: $token' : 'увійдіть через $authName ↓',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
