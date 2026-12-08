import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';

import '../shop_controller.dart';
import '../theme.dart';
import 'widgets/buttons.dart';
import 'widgets/chat_log.dart';
import 'widgets/ios_limits_card.dart';
import 'widgets/mechanism_tile.dart';
import 'widgets/session_header.dart';

/// Головний екран: шапка з сесією, плитки механізмів IPC і журнал-«чат» з Auth.
class ShopPage extends StatefulWidget {
  const ShopPage({super.key});

  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  final _shop = ShopController()..start();

  @override
  void dispose() {
    _shop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: _shop,
        builder: (context, _) => Column(
          children: [
            SessionHeader(pid: _shop.pid, account: _shop.account, token: _shop.token),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                children: Platform.isAndroid ? _androidTiles() : _iosTiles(),
              ),
            ),
            SizedBox(height: 210, child: ChatLog(log: _shop.log)),
          ],
        ),
      ),
    );
  }

  /// Android: чотири механізми від найпростішого до найпотужнішого.
  List<Widget> _androidTiles() => [
        MechanismTile(
          number: 1,
          icon: Icons.login_rounded,
          color: ShopColors.launch,
          title: 'Увійти через $authName',
          badge: 'відкрити інший застосунок',
          why: 'Кнопка «Увійти через Google / Apple» у будь-якому застосунку.',
          flow: 'Shop ─intent VIEW authdemo://login→ $authName\n'
              '$authName ─shopdemo://auth?token=…→ Shop',
          actions: [
            PrimaryButton(ShopColors.launch, 'Увійти через $authName', Icons.login_rounded, _shop.loginViaAuth),
            SecondaryButton(ShopColors.launch, 'Просто відкрити $authName', _shop.launchAuth),
          ],
        ),
        MechanismTile(
          number: 2,
          icon: Icons.forum_rounded,
          color: ShopColors.messenger,
          title: 'Хто залогінений?',
          badge: 'Messenger · two-way',
          why: 'Показати «Продовжити як Олена?» ще до входу.',
          flow: 'Shop ─bindService→ MessengerService\n'
              'Shop ─Message(WHO_IS_LOGGED_IN)→ $authName\n'
              '$authName ─replyTo(account)→ Shop',
          connected: _shop.messengerBound,
          result: _shop.authAnswer == null ? null : 'Відповідь $authName: ${_shop.authAnswer}',
          actions: _shop.messengerBound
              ? [
                  PrimaryButton(ShopColors.messenger, 'Запитати', Icons.help_outline_rounded, _shop.askWhoIsLoggedIn),
                  GhostButton(ShopColors.messenger, 'Відключитися', _shop.disconnectMessenger),
                ]
              : [SecondaryButton(ShopColors.messenger, 'Підключитися', _shop.connectMessenger)],
        ),
        MechanismTile(
          number: 3,
          icon: Icons.hub_rounded,
          color: ShopColors.aidl,
          title: 'Отримати токен',
          badge: 'AIDL · two-way + push',
          why: 'Single sign-on: Shop бере токен у $authName і підписується на logout.',
          flow: 'Shop ─IIpcService.getToken()→ $authName (Binder, інший процес)\n'
              '$authName ─IIpcCallback.onEvent("logout")→ Shop',
          connected: _shop.aidlBound,
          actions: _shop.aidlBound
              ? [
                  PrimaryButton(ShopColors.aidl, 'getToken()', Icons.key_rounded, _shop.getTokenViaAidl),
                  GhostButton(ShopColors.aidl, 'Відключитися', _shop.disconnectAidl),
                ]
              : [SecondaryButton(ShopColors.aidl, 'Підключитися', _shop.connectAidl)],
        ),
        MechanismTile(
          number: 4,
          icon: Icons.campaign_rounded,
          color: ShopColors.broadcast,
          title: 'Вийти всюди',
          badge: 'Broadcast · one-way',
          why: 'Користувач вийшов у Shop, і має вийти з усіх застосунків компанії.',
          flow: 'Shop ─sendBroadcast(LOGOUT)→ $authName (без відповіді)\n'
              '$authName ─push "logout"→ усі клієнти',
          actions: [
            PrimaryButton(ShopColors.broadcast, 'Вийти всюди', Icons.logout_rounded, _shop.logoutEverywhere),
          ],
        ),
      ];

  /// iOS: замість сервісів — спільні сховища і URL schemes.
  List<Widget> _iosTiles() => [
        MechanismTile(
          number: 1,
          icon: Icons.login_rounded,
          color: ShopColors.launch,
          title: 'Увійти через $authName',
          badge: 'URL scheme',
          why: 'Єдиний спосіб відкрити інший застосунок на iOS. '
              'canOpenURL працює лише для схем з LSApplicationQueriesSchemes.',
          flow: 'Shop ─open(authdemo://login)→ $authName\n'
              '$authName ─open(shopdemo://auth?token=…)→ Shop',
          actions: [
            PrimaryButton(ShopColors.launch, 'Увійти через $authName', Icons.login_rounded, _shop.loginViaAuth),
            SecondaryButton(ShopColors.launch, 'canOpenURL?', _shop.checkCanOpenAuth),
            GhostButton(ShopColors.launch, 'Відкрити за bundle id', _shop.launchAuth),
          ],
        ),
        MechanismTile(
          number: 2,
          icon: Icons.key_rounded,
          color: ShopColors.messenger,
          title: 'Увійти без пароля',
          badge: 'Keychain sharing',
          why: 'Токен лежить у спільній keychain access group: Shop читає його напряму, '
              '$authName навіть не відкривається.',
          flow: '$authName ─SecItemAdd(group)→ Keychain\n'
              'Shop ←SecItemCopyMatching(group)─ Keychain',
          actions: [
            PrimaryButton(ShopColors.messenger, 'Увійти без пароля', Icons.lock_open_rounded,
                () => _shop.signInFromKeychain(reason: 'кнопка')),
            GhostButton(ShopColors.messenger, 'Яка група?', _shop.showKeychainGroup),
          ],
        ),
        MechanismTile(
          number: 3,
          icon: Icons.folder_shared_rounded,
          color: ShopColors.broadcast,
          title: 'Хто залогінений?',
          badge: 'App Groups + Darwin notification',
          why: '$authName пише акаунт у спільний контейнер групи і «смикає» Shop '
              'Darwin-сповіщенням (воно без даних).',
          flow: '$authName ─UserDefaults(suite: group)→ контейнер\n'
              '$authName ─Darwin "session.changed"→ Shop\n'
              'Shop ←читає контейнер',
          result: _shop.authAnswer == null ? null : 'У спільній групі: ${_shop.authAnswer}',
          actions: [
            PrimaryButton(
                ShopColors.broadcast, 'Прочитати групу', Icons.download_rounded, _shop.readAccountFromAppGroup),
          ],
        ),
        const IosLimitsCard(number: 4),
      ];
}
