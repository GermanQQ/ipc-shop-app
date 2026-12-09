import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:ipc_shop/app.dart';

/// Допоміжні дії для тестів Shop: дочекатися елемента і дочекатися повного старту застосунку.
extension Waiting on WidgetTester {
  /// Малює кадри, доки [finder] не знайде віджет, інакше падає після [timeout].
  /// Потрібен замість pumpAndSettle: відповідь нативного коду (deep link, IPC) приходить асинхронно,
  /// і pumpAndSettle може завершитися раніше, ніж вона з'явиться на екрані.
  Future<void> pumpUntilFound(Finder finder, {Duration timeout = const Duration(seconds: 10)}) async {
    final deadline = DateTime.now().add(timeout);
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) throw TestFailure('Не дочекалися за ${timeout.inSeconds} с: $finder');
      await pump(const Duration(milliseconds: 100));
    }
  }

  /// Запускає Shop і чекає повного старту: на екрані є PID процесу, а на iOS ще й підписка на Darwin-нотифікації.
  /// Без цього тест діяв раніше, ніж ShopController ініціалізувався, і падав з «used after being disposed».
  Future<void> startShop() async {
    await pumpWidget(const ShopApp());
    await pumpUntilFound(find.textContaining(RegExp(r'^PID \d')));
    if (Platform.isIOS) await pumpUntilFound(find.textContaining('observeDarwinNotification'));
  }
}
