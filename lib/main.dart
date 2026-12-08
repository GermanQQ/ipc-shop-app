import 'package:material_ui/material_ui.dart';

import 'app.dart';

/// SHOP — «клієнт» у сценарії single sign-on.
///
/// Інтернет-магазин компанії без власного логіну. Він хоче, щоб користувач, який уже
/// увійшов у застосунок Auth, автоматично був залогінений і тут. Уся взаємодія з Auth
/// іде через IPC (пакет ipc_bridge), а кожна плитка на екрані показує один механізм.
void main() => runApp(const ShopApp());
