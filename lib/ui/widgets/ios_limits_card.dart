import 'package:material_ui/material_ui.dart';

import '../../theme.dart';

/// Чому на iOS немає того, що є на Android. Головна «теорія» для захисту.
class IosLimitsCard extends StatelessWidget {
  const IosLimitsCard({super.key, required this.number});

  final int number;

  static const _limits = [
    (Icons.block_rounded, 'Немає Broadcast, Service, AIDL: кожен застосунок у своїй пісочниці, тож «спитати» $authName напряму не можна.'),
    (Icons.pause_circle_outline_rounded, 'У фоні процес призупиняється: $authName не може бути «сервером», який завжди слухає.'),
    (Icons.notifications_off_outlined, 'Darwin notification — лише сигнал без даних, і доходить до застосунку, коли той активний.'),
    (Icons.badge_outlined, 'Keychain sharing і App Groups — тільки між застосунками одного Team ID.'),
    (Icons.link_rounded, 'Відкрити інший застосунок — тільки через URL scheme або Universal Link, не за bundle id.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0F0),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: ShopColors.danger.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.warning_amber_rounded, color: ShopColors.danger),
            const SizedBox(width: 8),
            Text('$number · Обмеження iOS', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 10),
          for (final (icon, text) in _limits)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 18, color: ShopColors.danger),
                  const SizedBox(width: 8),
                  Expanded(child: Text(text, style: const TextStyle(fontSize: 13, height: 1.3))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
