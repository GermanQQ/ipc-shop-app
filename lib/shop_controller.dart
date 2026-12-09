import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:app_links/app_links.dart';
import 'package:flutter/widgets.dart';
import 'package:ipc_bridge/ipc_bridge.dart';

import 'theme.dart';

/// Логіка Shop: отримати сесію від Auth кожним механізмом IPC.
class ShopController extends ChangeNotifier {
  ShopController({IpcBridge? ipc, AppLinks? appLinks})
    : _ipc = ipc ?? IpcBridge.instance,
      _appLinks = appLinks ?? AppLinks();

  final IpcBridge _ipc;
  final AppLinks _appLinks;
  final log = IpcLog();

  final _subscriptions = <StreamSubscription<Object?>>[];
  AppLifecycleListener? _lifecycle;

  int? pid;

  /// Сесія від Auth; null — гість.
  String? account;
  String? token;

  bool get signedIn => account != null && token != null;

  // Android: підключення до сервісів Auth
  bool messengerBound = false;
  bool aidlBound = false;

  /// Остання відповідь «хто залогінений» (Messenger або App Group).
  String? authAnswer;

  /// Одноразовий state запиту входу. Відповідь з іншим state відкидаємо.
  String? _pendingState;

  static String loginUrl(String state) => Uri(
    scheme: IpcIds.authScheme,
    host: 'login',
    queryParameters: {'client': 'Shop', 'callback': '${IpcIds.shopScheme}://auth', 'state': state},
  ).toString();

  static String _newState() {
    final random = Random.secure();
    return List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  void start() {
    _ipc.pid().then((p) => _update(() => pid = p));
    _subscriptions
      ..add(_ipc.events.listen(_onIpcEvent))
      ..add(_appLinks.uriLinkStream.listen(_onDeepLink));

    if (Platform.isIOS) {
      log.call('observeDarwinNotification', () => _ipc.observeDarwinNotification(IpcIds.darwinSessionChanged));
      // Призупинений Shop пропускає Darwin-сигнал, тому перечитуємо при поверненні.
      _lifecycle = AppLifecycleListener(onResume: () => signInFromKeychain(reason: 'повернення у Shop'));
    }
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _lifecycle?.dispose();
    log.dispose();
    super.dispose();
  }

  // ── Вхід через Auth (обидві платформи) ──

  /// Відповідь прийде в [_onDeepLink].
  Future<void> loginViaAuth() {
    final url = loginUrl(_pendingState = _newState());
    return log.call('openUrl $url', () => _ipc.openUrl(url));
  }

  /// На iOS поверне UNSUPPORTED.
  Future<void> launchAuth() =>
      log.call('launchApp', () => _ipc.launchApp(Platform.isIOS ? IpcIds.authBundleId : IpcIds.authPackage));

  Future<void> checkCanOpenAuth() => log.call('canOpenUrl', () => _ipc.canOpenUrl('${IpcIds.authScheme}://'));

  // ── Android: Messenger ──

  Future<void> connectMessenger() => log.call('messengerConnect', () => _ipc.messengerConnect(IpcIds.authPackage));

  Future<void> disconnectMessenger() async {
    await log.call('messengerDisconnect', _ipc.messengerDisconnect);
    _update(() => messengerBound = false);
  }

  Future<void> askWhoIsLoggedIn() async {
    final answer = await log.call('Messenger «хто залогінений?»', _ipc.messengerWhoIsLoggedIn);
    if (answer == null) return;
    _update(() {
      authAnswer = answer.account ?? 'ніхто';
      if (answer.account != null && token != null) account = answer.account;
    });
  }

  // ── Android: AIDL ──

  Future<void> connectAidl() => log.call('aidlConnect', () => _ipc.aidlConnect(IpcIds.authPackage));

  Future<void> disconnectAidl() async {
    await log.call('aidlDisconnect', _ipc.aidlDisconnect);
    _update(() => aidlBound = false);
  }

  /// [knownAccount] приходить у push `login:<акаунт>`.
  Future<void> getTokenViaAidl({String? knownAccount}) async {
    final result = await log.call('AIDL getToken()', _ipc.aidlGetToken);
    if (result == null) return;
    final token = result.token;
    if (token == null) return _setSession(null, null, via: 'AIDL getToken()');

    _setSession(knownAccount ?? account ?? 'користувач $authName', token, via: 'AIDL getToken()');
    if (knownAccount == null && messengerBound) await askWhoIsLoggedIn();
  }

  // ── Android: Broadcast ──

  Future<void> logoutEverywhere() async {
    await log.call('sendBroadcast(LOGOUT)', () => _ipc.sendLogoutBroadcast(IpcIds.authPackage));
    _setSession(null, null, via: 'вийшли самі');
  }

  // ── iOS: Keychain і App Group ──

  Future<void> signInFromKeychain({required String reason}) async {
    final token = await log.call('keychainRead ($reason)', () => _ipc.keychainRead(IpcIds.sharedTokenKey));
    final account = await readAccountFromAppGroup();
    _setSession(account, token, via: 'спільний Keychain');
  }

  Future<String?> readAccountFromAppGroup() async {
    final account = _nonEmpty(
      await log.call<String?>('appGroupRead', () => _ipc.appGroupRead(IpcIds.sharedAccountKey)),
    );
    _update(() => authAnswer = account ?? 'ніхто');
    return account;
  }

  // ── Вхідні події ──

  void _onDeepLink(Uri uri) {
    if (uri.host != 'auth') return;
    log.add(IpcLogKind.incoming, 'deep link від $authName: $uri');
    final expected = _pendingState;
    if (expected == null || uri.queryParameters['state'] != expected) {
      return log.add(IpcLogKind.error, 'відкинуто: state не збігається з нашим запитом');
    }
    _pendingState = null;
    final error = uri.queryParameters['error'];
    if (error != null) return log.add(IpcLogKind.error, 'вхід відхилено: $error');
    _setSession(uri.queryParameters['account'], uri.queryParameters['token'], via: 'deep link');
  }

  void _onIpcEvent(IpcEvent event) {
    log.add(IpcLogKind.incoming, event.toString());
    switch (event.type) {
      case IpcEventType.messengerConnected:
        _update(() => messengerBound = true);
      case IpcEventType.messengerDisconnected:
        _update(() => messengerBound = false);
      case IpcEventType.aidlConnected:
        _update(() => aidlBound = true);
      case IpcEventType.aidlDisconnected:
        _update(() => aidlBound = false);
      case IpcEventType.aidlPush:
        switch (AuthPush.parse(event.data['message'] as String?)) {
          case AuthPushLogout():
            _setSession(null, null, via: 'push від $authName');
          case AuthPushLogin(:final account):
            getTokenViaAidl(knownAccount: account);
          case null:
            break;
        }
      case IpcEventType.darwinNotification:
        signInFromKeychain(reason: 'Darwin notification');
    }
  }

  void _setSession(String? newAccount, String? newToken, {required String via}) {
    final a = _nonEmpty(newAccount);
    final t = _nonEmpty(newToken);
    _update(() {
      account = t == null ? null : a;
      token = a == null ? null : t;
    });
    log.add(IpcLogKind.state, signedIn ? 'Shop: увійшли як $account ($via)' : 'Shop: гість ($via)');
  }

  void _update(VoidCallback change) {
    change();
    notifyListeners();
  }

  static String? _nonEmpty(String? s) => (s == null || s.isEmpty) ? null : s;
}
