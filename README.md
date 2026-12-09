# Shop

Клієнт single sign-on у IPC-демо: отримує сесію від [Auth](https://github.com/GermanQQ/ipc-auth-app) кожним механізмом IPC.
Нативний код: [ipc-bridge](https://github.com/GermanQQ/ipc-bridge).

**Демо-відео:** [ipc-bridge → Демо](https://github.com/GermanQQ/ipc-bridge#демо)

<p>
  <img src="docs/screenshots/android.png" width="300" alt="Shop на Android після входу через Auth">
  <img src="docs/screenshots/ios.png" width="300" alt="Shop на iOS після входу без пароля">
</p>

*Шапка з сесією, плитки механізмів і журнал виклику «Розмова з Auth».*

## Механізми

Кожна плитка показує, навіщо механізм потрібен і що відбувається між процесами.

**Android**

| # | Плитка | Механізм | Потік |
|---|---|---|---|
| 1 | Увійти через Auth | Deep link | `authdemo://login?state=…` → Auth → `shopdemo://auth?token=…&state=…` |
| 2 | Хто залогінений? | Messenger | `bindService` → `Message(WHO_IS_LOGGED_IN)` → відповідь через `replyTo` |
| 3 | Отримати токен | AIDL | `getToken()` у процесі Auth, push login/logout через `IIpcCallback` |
| 4 | Вийти всюди | Broadcast | `sendBroadcast(LOGOUT)` без відповіді |

**iOS**

| # | Плитка | Механізм |
|---|---|---|
| 1 | Увійти через Auth | URL scheme, `canOpenURL`, відкриття за bundle id (`UNSUPPORTED`) |
| 2 | Увійти без пароля | Спільний Keychain |
| 3 | Хто залогінений? | App Group + Darwin-сигнал |
| 4 | Обмеження iOS | Чому немає Broadcast, Service і AIDL |

## Захист

Перед входом Shop генерує випадковий `state` і приймає лише відповідь із тим самим значенням. Чужі посилання `shopdemo://auth?token=…` ігноруються.

## Запуск

```bash
flutter pub get
flutter run   # Auth має бути встановлений на тому самому пристрої
```

iOS: у Xcode оберіть той самий Team, що й для Auth.

| | Android | iOS |
|---|---|---|
| Ідентифікатор | `com.ipcdemo.ipc_shop` | `com.ipcdemo.ipcShop` |
| URL scheme | `shopdemo://` | `shopdemo://` |
| Бачить Auth через | `<queries>` у маніфесті | `LSApplicationQueriesSchemes` в Info.plist |

Повний список налаштувань і файлів: [документація](https://claude.ai/artifact/TjN4Y2yVDYccx2cZYkgKLW).

## Структура

```
lib/
  shop_controller.dart   уся логіка IPC (ChangeNotifier)
  ui/                    екран і віджети
```
