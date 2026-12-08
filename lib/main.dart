import 'dart:async';
import 'dart:io' show Platform;

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ipc_bridge/ipc_bridge.dart';
import 'package:ipc_bridge/ipc_widgets.dart';

/// SHOP — «клієнт» (репозиторій ipc-shop-app).
///
/// Інтернет-магазин компанії. Свого логіну не має: він хоче, щоб користувач,
/// який уже увійшов у застосунок Auth, автоматично був залогінений і тут (single sign-on).
/// Кожна плитка — один механізм IPC, і в ній написано, що саме відбувається між процесами.
void main() => runApp(const ShopApp());

/// Назва застосунку-сервера. Змінюється в одному місці.
const authName = 'Auth';

const _violet = Color(0xFF5B4BDB);
const _pink = Color(0xFFE0479E);
const _bg = Color(0xFFF4F2FF);

class ShopApp extends StatelessWidget {
  const ShopApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Shop',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: _violet, scaffoldBackgroundColor: _bg, useMaterial3: true),
        home: const ShopHome(),
      );
}

class ShopHome extends StatefulWidget {
  const ShopHome({super.key});

  @override
  State<ShopHome> createState() => _ShopHomeState();
}

class _ShopHomeState extends State<ShopHome> {
  final _ipc = IpcBridge.instance;
  final _log = EventLogController();
  final _appLinks = AppLinks();
  final _subs = <StreamSubscription<dynamic>>[];
  AppLifecycleListener? _lifecycle;

  int? _pid;
  bool _messengerOn = false;
  bool _aidlOn = false;

  /// Сесія, яку Shop отримав від Auth. null = гість.
  String? _account;
  String? _token;
  String? _authAnswer; // відповідь на «хто залогінений?»

  @override
  void initState() {
    super.initState();
    _ipc.pid().then((p) => setState(() => _pid = p));
    _subs.add(_ipc.events.listen(_onEvent));

    // Результат входу: Auth повертає користувача сюди через shopdemo://auth?account=…&token=…
    _subs.add(_appLinks.uriLinkStream.listen(_onDeepLink));

    if (Platform.isIOS) {
      _run('observeDarwinNotification', () => _ipc.observeDarwinNotification(IpcIds.darwinSessionChanged));
      // Поки Shop у фоні, він призупинений, тож при поверненні перевіряємо спільний Keychain сам.
      _lifecycle = AppLifecycleListener(onResume: () => _silentSignIn(reason: 'повернення у Shop'));
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _lifecycle?.dispose();
    _log.dispose();
    super.dispose();
  }

  // ───────────────────────────── вхідні події ─────────────────────────────

  void _onDeepLink(Uri uri) {
    if (uri.host != 'auth') return;
    final q = uri.queryParameters;
    _log.add('⬅ deep link від $authName: $uri');
    if (q['error'] != null) {
      _log.add('✖ вхід відхилено: ${q['error']}');
      return;
    }
    _setSession(q['account'], q['token'], via: 'deep link');
  }

  void _onEvent(IpcEvent e) {
    _log.add('⬅ $e');
    setState(() {
      switch (e.type) {
        case 'messenger_connected':
          _messengerOn = true;
        case 'messenger_disconnected':
          _messengerOn = false;
        case 'aidl_connected':
          _aidlOn = true;
        case 'aidl_disconnected':
          _aidlOn = false;
      }
    });
    if (e.type == 'aidl_push') {
      final msg = e.data['message'] as String? ?? '';
      if (msg == 'logout') {
        _setSession(null, null, via: 'push від $authName');
      } else if (msg.startsWith('login:')) {
        // Auth повідомив, хто увійшов: одразу просимо токен тим самим AIDL-з'єднанням.
        _getTokenViaAidl(account: msg.substring('login:'.length));
      }
    }
    if (e.type == 'darwin_notification') _silentSignIn(reason: 'Darwin notification');
  }

  void _setSession(String? account, String? token, {required String via}) {
    final a = (account?.isEmpty ?? true) ? null : account;
    final t = (token?.isEmpty ?? true) ? null : token;
    setState(() {
      _account = a;
      _token = t;
    });
    _log.add(a == null ? '● Shop: гість ($via)' : '● Shop: увійшли як $a ($via)');
  }

  /// Виконує виклик у native і пише результат або помилку в журнал.
  Future<T?> _run<T>(String label, Future<T> Function() action) async {
    try {
      final r = await action();
      _log.add('✔ $label${r == null ? '' : ' → $r'}');
      return r;
    } on PlatformException catch (e) {
      _log.add('✖ $label: ${e.code} ${e.message ?? ''} ${e.details ?? ''}');
    } on MissingPluginException {
      _log.add('✖ $label: недоступно на цій платформі');
    }
    return null;
  }

  // ───────────────────────────── дії ─────────────────────────────

  /// Обидві платформи: відкрити Auth із запитом входу і адресою повернення.
  String get _loginUrl => Uri(
        scheme: IpcIds.authScheme,
        host: 'login',
        queryParameters: {'client': 'Shop', 'callback': '${IpcIds.shopScheme}://auth'},
      ).toString();

  Future<void> _getTokenViaAidl({String? account}) async {
    final r = await _run('aidl.getToken()', _ipc.aidlGetToken);
    if (r != null) {
      final token = r['token'] as String?;
      _setSession(token == null ? null : (account ?? _account ?? 'користувач $authName'), token,
          via: 'AIDL getToken()');
      // Якщо назва акаунта невідома, питаємо її Messenger-ом.
      if (token != null && account == null && _messengerOn) _askWho();
    }
  }

  Future<void> _askWho() async {
    final r = await _run('messenger «хто залогінений?»', _ipc.messengerWhoIsLoggedIn);
    if (r != null) {
      final acc = r['account'] as String?;
      setState(() {
        _authAnswer = acc ?? 'ніхто';
        if (acc != null && _token != null) _account = acc;
      });
    }
  }

  /// iOS: «увійти без пароля» — читаємо токен зі спільного Keychain, акаунт зі спільної App Group.
  Future<void> _silentSignIn({required String reason}) async {
    final token = await _run('keychainRead($reason)', () => _ipc.keychainRead(IpcIds.sharedTokenKey));
    final shared = await _run('appGroupRead', () => _ipc.appGroupRead(IpcIds.sharedAccountKey));
    final account = shared?['userDefaults'] as String? ?? shared?['file'] as String?;
    setState(() => _authAnswer = (account?.isEmpty ?? true) ? 'ніхто' : account);
    _setSession(account, token, via: 'спільний Keychain');
  }

  // ───────────────────────────── UI ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _Header(pid: _pid, account: _account, token: _token),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              children: Platform.isAndroid ? _androidTiles() : _iosTiles(),
            ),
          ),
          SizedBox(height: 210, child: _ChatLog(controller: _log)),
        ],
      ),
    );
  }

  List<Widget> _androidTiles() => [
        _ActionTile(
          number: 1,
          icon: Icons.login_rounded,
          color: const Color(0xFF00A3FF),
          title: 'Увійти через $authName',
          badge: 'відкрити інший застосунок',
          why: 'Кнопка «Увійти через Google / Apple» у будь-якому застосунку.',
          flow: 'Shop ─intent VIEW authdemo://login→ $authName\n$authName ─shopdemo://auth?token=…→ Shop',
          actions: [
            _primary(const Color(0xFF00A3FF), 'Увійти через $authName', Icons.login_rounded,
                () => _run('openUrl $_loginUrl', () => _ipc.openUrl(_loginUrl))),
            _secondary(const Color(0xFF00A3FF), 'Просто відкрити $authName',
                () => _run('launchApp', () => _ipc.launchApp(IpcIds.authPackage))),
          ],
        ),
        _ActionTile(
          number: 2,
          icon: Icons.forum_rounded,
          color: const Color(0xFF12B886),
          title: 'Хто залогінений?',
          badge: 'Messenger · two-way',
          why: 'Показати «Продовжити як Олена?» ще до входу.',
          flow: 'Shop ─bindService→ MessengerService\nShop ─Message(WHO_IS_LOGGED_IN)→ $authName\n$authName ─replyTo(account)→ Shop',
          connected: _messengerOn,
          result: _authAnswer == null ? null : 'Відповідь $authName: $_authAnswer',
          actions: [
            if (!_messengerOn)
              _secondary(const Color(0xFF12B886), 'Підключитися',
                  () => _run('messengerConnect', () => _ipc.messengerConnect(IpcIds.authPackage)))
            else ...[
              _primary(const Color(0xFF12B886), 'Запитати', Icons.help_outline_rounded, _askWho),
              _ghost(const Color(0xFF12B886), 'Відключитися', () => _run('messengerDisconnect', () async {
                    await _ipc.messengerDisconnect();
                    setState(() => _messengerOn = false);
                  })),
            ],
          ],
        ),
        _ActionTile(
          number: 3,
          icon: Icons.hub_rounded,
          color: _pink,
          title: 'Отримати токен',
          badge: 'AIDL · two-way + push',
          why: 'Single sign-on: Shop бере токен у $authName і підписується на logout.',
          flow: 'Shop ─IIpcService.getToken()→ $authName (Binder, інший процес)\n$authName ─IIpcCallback.onEvent("logout")→ Shop',
          connected: _aidlOn,
          actions: [
            if (!_aidlOn)
              _secondary(_pink, 'Підключитися',
                  () => _run('aidlConnect', () => _ipc.aidlConnect(IpcIds.authPackage)))
            else ...[
              _primary(_pink, 'getToken()', Icons.key_rounded, _getTokenViaAidl),
              _ghost(_pink, 'Відключитися', () => _run('aidlDisconnect', () async {
                    await _ipc.aidlDisconnect();
                    setState(() => _aidlOn = false);
                  })),
            ],
          ],
        ),
        _ActionTile(
          number: 4,
          icon: Icons.campaign_rounded,
          color: const Color(0xFFFF8A00),
          title: 'Вийти всюди',
          badge: 'Broadcast · one-way',
          why: 'Користувач вийшов у Shop, і має вийти з усіх застосунків компанії.',
          flow: 'Shop ─sendBroadcast(LOGOUT)→ $authName (без відповіді)\n$authName ─push "logout"→ усі клієнти',
          actions: [
            _primary(const Color(0xFFFF8A00), 'Вийти всюди', Icons.logout_rounded, () async {
              await _run('sendBroadcast(LOGOUT)', () => _ipc.sendLogoutBroadcast(IpcIds.authPackage));
              _setSession(null, null, via: 'вийшли самі');
            }),
          ],
        ),
      ];

  List<Widget> _iosTiles() => [
        _ActionTile(
          number: 1,
          icon: Icons.login_rounded,
          color: const Color(0xFF00A3FF),
          title: 'Увійти через $authName',
          badge: 'URL scheme',
          why: 'Єдиний спосіб відкрити інший застосунок на iOS. canOpenURL працює лише для схем з LSApplicationQueriesSchemes.',
          flow: 'Shop ─open(authdemo://login)→ $authName\n$authName ─open(shopdemo://auth?token=…)→ Shop',
          actions: [
            _primary(const Color(0xFF00A3FF), 'Увійти через $authName', Icons.login_rounded,
                () => _run('openUrl $_loginUrl', () => _ipc.openUrl(_loginUrl))),
            _secondary(const Color(0xFF00A3FF), 'canOpenURL?',
                () => _run('canOpenUrl', () => _ipc.canOpenUrl('${IpcIds.authScheme}://'))),
            _ghost(const Color(0xFF00A3FF), 'Відкрити за bundle id',
                () => _run('launchApp(bundle id)', () => _ipc.launchApp(IpcIds.authBundleId))),
          ],
        ),
        _ActionTile(
          number: 2,
          icon: Icons.key_rounded,
          color: const Color(0xFF12B886),
          title: 'Увійти без пароля',
          badge: 'Keychain sharing',
          why: 'Токен лежить у спільній keychain access group: Shop читає його напряму, $authName навіть не відкривається.',
          flow: '$authName ─SecItemAdd(group)→ Keychain\nShop ←SecItemCopyMatching(group)─ Keychain',
          actions: [
            _primary(const Color(0xFF12B886), 'Увійти без пароля', Icons.lock_open_rounded,
                () => _silentSignIn(reason: 'кнопка')),
            _ghost(const Color(0xFF12B886), 'Яка група?', () => _run('keychainAccessGroup', _ipc.keychainAccessGroup)),
          ],
        ),
        _ActionTile(
          number: 3,
          icon: Icons.folder_shared_rounded,
          color: const Color(0xFFFF8A00),
          title: 'Хто залогінений?',
          badge: 'App Groups + Darwin notification',
          why: '$authName пише акаунт у спільний контейнер групи і «смикає» Shop Darwin-сповіщенням (воно без даних).',
          flow: '$authName ─UserDefaults(suite: group)→ контейнер\n$authName ─Darwin "session.changed"→ Shop\nShop ←читає контейнер',
          result: _authAnswer == null ? null : 'У спільній групі: $_authAnswer',
          actions: [
            _primary(const Color(0xFFFF8A00), 'Прочитати групу', Icons.download_rounded, () async {
              final r = await _run('appGroupRead', () => _ipc.appGroupRead(IpcIds.sharedAccountKey));
              final a = r?['userDefaults'] as String? ?? r?['file'] as String?;
              setState(() => _authAnswer = (a?.isEmpty ?? true) ? 'ніхто' : a);
            }),
          ],
        ),
        const _LimitsTile(),
      ];

  // ───────────────────────────── кнопки ─────────────────────────────

  Widget _primary(Color c, String label, IconData icon, VoidCallback onTap) => FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: c, foregroundColor: Colors.white, shape: const StadiumBorder()),
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );

  Widget _secondary(Color c, String label, VoidCallback onTap) => OutlinedButton(
        style: OutlinedButton.styleFrom(
            foregroundColor: c, side: BorderSide(color: c, width: 1.5), shape: const StadiumBorder()),
        onPressed: onTap,
        child: Text(label),
      );

  Widget _ghost(Color c, String label, VoidCallback onTap) =>
      TextButton(style: TextButton.styleFrom(foregroundColor: c), onPressed: onTap, child: Text(label));
}

// ───────────────────────────── шапка з сесією ─────────────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.pid, required this.account, required this.token});

  final int? pid;
  final String? account;
  final String? token;

  @override
  Widget build(BuildContext context) {
    final signedIn = account != null && token != null;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_violet, Color(0xFF8E44D9), _pink],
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
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(16),
                    ),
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
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('PID ${pid ?? '…'}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: signedIn ? const Color(0xFF12B886) : Colors.grey.shade300,
                      child: Icon(signedIn ? Icons.person_rounded : Icons.person_outline_rounded,
                          color: signedIn ? Colors.white : Colors.grey.shade600),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(signedIn ? 'Вітаємо, $account' : 'Ви гість',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── плитка механізму ─────────────────────────────

class _ActionTile extends StatelessWidget {
  const _ActionTile({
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
  final String badge;

  /// Навіщо це в реальному застосунку.
  final String why;

  /// Що саме відбувається між процесами.
  final String flow;
  final List<Widget> actions;
  final bool? connected;
  final String? result;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                      Text(badge.toUpperCase(),
                          style: TextStyle(fontSize: 11, letterSpacing: 1, color: color, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                if (connected != null) _StatusDot(on: connected!),
              ],
            ),
            const SizedBox(height: 10),
            Text(why, style: TextStyle(fontSize: 13, color: Colors.grey.shade800, height: 1.35)),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(12)),
              child: Text(flow,
                  style: TextStyle(fontFamily: 'monospace', fontFamilyFallback: const ['Menlo'], fontSize: 11.5, color: Colors.grey.shade800, height: 1.4)),
            ),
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
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = on ? const Color(0xFF12B886) : Colors.grey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.circle, size: 8, color: c),
        const SizedBox(width: 4),
        Text(on ? 'bound' : 'offline', style: TextStyle(fontSize: 11, color: c, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _LimitsTile extends StatelessWidget {
  const _LimitsTile();

  static const _items = [
    (Icons.block_rounded, 'Немає Broadcast, Service, AIDL: кожен застосунок у своїй пісочниці, тож «спитати» $authName напряму не можна.'),
    (Icons.pause_circle_outline_rounded, 'У фоні процес призупиняється: $authName не може бути «сервером», який завжди слухає.'),
    (Icons.notifications_off_outlined, 'Darwin notification — лише сигнал без даних, і доходить до застосунку, коли той активний.'),
    (Icons.badge_outlined, 'Keychain sharing і App Groups — тільки між застосунками одного Team ID.'),
    (Icons.link_rounded, 'Відкрити інший застосунок — тільки через URL scheme або Universal Link, не за bundle id.'),
  ];

  @override
  Widget build(BuildContext context) {
    const red = Color(0xFFE5484D);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0F0),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: red.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(children: [
            Icon(Icons.warning_amber_rounded, color: red),
            SizedBox(width: 8),
            Text('4 · Обмеження iOS', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 10),
          for (final (icon, text) in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, size: 18, color: red),
                const SizedBox(width: 8),
                Expanded(child: Text(text, style: const TextStyle(fontSize: 13, height: 1.3))),
              ]),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────────── журнал-чат ─────────────────────────────

/// Журнал у вигляді чату: наші виклики праворуч, події від Auth ліворуч, помилки червоні.
class _ChatLog extends StatelessWidget {
  const _ChatLog({required this.controller});

  final EventLogController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Row(children: [
                Icon(Icons.chat_rounded, size: 18, color: _violet),
                SizedBox(width: 6),
                Text('Розмова з $authName', style: TextStyle(fontWeight: FontWeight.w700, color: _violet)),
              ]),
            ),
            Expanded(
              child: ValueListenableBuilder<List<String>>(
                valueListenable: controller,
                builder: (context, lines, _) => lines.isEmpty
                    ? Center(child: Text('Ще нічого не надіслано', style: TextStyle(color: Colors.grey.shade500)))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                        itemCount: lines.length,
                        itemBuilder: (_, i) => _Bubble(line: lines[i]),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.line});

  final String line;

  @override
  Widget build(BuildContext context) {
    final incoming = line.contains('⬅');
    final error = line.contains('✖');
    final state = line.contains('●');
    final bg = error
        ? const Color(0xFFFFE3E3)
        : state
            ? const Color(0xFFE3FAF1)
            : incoming
                ? const Color(0xFFEDEBF7)
                : _violet;
    final fg = (error || incoming || state) ? Colors.black87 : Colors.white;
    return Align(
      alignment: state ? Alignment.center : (incoming ? Alignment.centerLeft : Alignment.centerRight),
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(incoming ? 4 : 16),
            bottomRight: Radius.circular(incoming || state ? 16 : 4),
          ),
        ),
        child: Text(line, style: TextStyle(fontSize: 12, color: fg)),
      ),
    );
  }
}
