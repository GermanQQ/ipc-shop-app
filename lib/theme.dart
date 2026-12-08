import 'package:material_ui/material_ui.dart';

/// Назва застосунку-сервера в текстах. Змінюється в одному місці.
const authName = 'Auth';

/// Світла «продуктова» палітра Shop, навмисно протилежна до темної консолі Auth.
abstract final class ShopColors {
  static const violet = Color(0xFF5B4BDB);
  static const purple = Color(0xFF8E44D9);
  static const pink = Color(0xFFE0479E);
  static const background = Color(0xFFF4F2FF);

  // Кольори механізмів IPC: однаковий механізм має однаковий колір на обох платформах.
  static const launch = Color(0xFF00A3FF);
  static const messenger = Color(0xFF12B886);
  static const aidl = pink;
  static const broadcast = Color(0xFFFF8A00);
  static const danger = Color(0xFFE5484D);
}
