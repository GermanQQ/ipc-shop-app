import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ipc_bridge/ipc_bridge.dart';

import 'helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final guest = find.text('Ви гість');
  final loginViaAuth = find.text('Увійти через Auth').last;

  testWidgets('старт гостем', (tester) async {
    await tester.startShop();

    expect(guest, findsOneWidget);
    expect(loginViaAuth, findsOneWidget);
  });

  testWidgets('відкидає відповідь з чужим state', (tester) async {
    await tester.startShop();

    await IpcBridge.instance.openUrl('shopdemo://auth?account=evil@hacker.demo&token=tok_fake&state=forged');
    await tester.pumpUntilFound(find.textContaining('state не збігається'));
    expect(guest, findsOneWidget);
  });

  testWidgets('iOS не відкриває застосунок за bundle id', (tester) async {
    await tester.startShop();

    await tester.tap(find.text('Відкрити за bundle id'));
    await tester.pumpUntilFound(find.textContaining('UNSUPPORTED'));
  }, skip: !Platform.isIOS);

  // Обмеження integration_test: після переходу в Auth тест не бачить його екран
  // і не може натиснути «дозволити», тому чекає вічно. Для цього потрібен Patrol.
  testWidgets('вхід через Auth', (tester) async {
    await tester.startShop();

    await tester.tap(loginViaAuth);
    await tester.pumpUntilFound(find.textContaining('Вітаємо'), timeout: const Duration(seconds: 20));
  }, skip: true);
}
