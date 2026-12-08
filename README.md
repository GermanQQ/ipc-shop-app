# ipc-shop-app: Shop

**Shop** — інтернет-магазин компанії без власного логіну. Він хоче, щоб користувач, який уже увійшов у
[Auth](https://github.com/GermanQQ/ipc-auth-app), автоматично був залогінений і тут (single sign-on). Увесь нативний код IPC
лежить у спільній бібліотеці [ipc-bridge](https://github.com/GermanQQ/ipc-bridge).

Інтерфейс світлий, «продуктовий». Кожна плитка — один механізм IPC, і в ній написано:
- **навіщо** це в реальному застосунку;
- **що відбувається** між процесами (схема «хто → кому → що»);

а журнал унизу виглядає як чат із Auth: наші виклики праворуч, відповіді й push від Auth ліворуч.

## Плитки

**Android**
1. **Увійти через Auth** (відкрити інший застосунок): `intent VIEW authdemo://login` → Auth → `shopdemo://auth?token=…`
2. **Хто залогінений?** (Messenger): `bindService` → `Message(WHO_IS_LOGGED_IN)` → відповідь через `replyTo`
3. **Отримати токен** (AIDL): `IIpcService.getToken()` у процесі Auth + `IIpcCallback` для push login/logout
4. **Вийти всюди** (Broadcast): `sendBroadcast(LOGOUT)` без відповіді, Auth повідомляє всіх клієнтів

**iOS**
1. **Увійти через Auth** (URL scheme), плюс `canOpenURL` і спроба «за bundle id» → `UNSUPPORTED`
2. **Увійти без пароля** (Keychain sharing): токен зі спільної access group
3. **Хто залогінений?** (App Groups + Darwin notification)
4. **Обмеження iOS**: чому немає Broadcast, Service, AIDL і що з цим робити

## Запуск

```bash
flutter pub get
flutter run            # Auth має бути встановлений на тому самому пристрої
```

iOS: у Xcode відкрийте `ios/Runner.xcworkspace`, у Signing & Capabilities оберіть той самий Team, що й для Auth.

| | Android | iOS |
|---|---|---|
| Ідентифікатор | `com.ipcdemo.ipc_shop` | `com.ipcdemo.ipcShop` |
| URL scheme | `shopdemo://` | `shopdemo://` |
| Бачить Auth через | `<queries>` у маніфесті | `LSApplicationQueriesSchemes` в Info.plist |

## Структура коду

```
lib/
  main.dart            точка входу
  app.dart             MaterialApp і тема
  theme.dart           кольори і тексти
  *_controller.dart    уся логіка IPC (ChangeNotifier); UI тільки показує стан і викликає методи
  ui/                  екран і віджети
```
