# offerzy

The Offerzy offerwall for Flutter apps. It opens your placement's hosted
offerwall full screen with Offerzy's own [Android](https://documentation.offerzy.io/sdk/android)
and [iOS](https://documentation.offerzy.io/sdk/ios) SDKs underneath. Your
placement key and your server's postbacks work exactly as they do on the web.

- Android 7.0 (API 24) and iOS 15 or newer
- Swift Package Manager or CocoaPods on iOS

Full guide: **https://documentation.offerzy.io/sdk/flutter**

## Install

```sh
flutter pub add offerzy
```

Android needs nothing more: the plugin adds Offerzy's Maven repository
(`https://cdn.offerzy.io/maven`) to your project itself. If the build fails
with "Could not find io.offerzy:offerwall", your `android/settings.gradle.kts`
manages repositories (`PREFER_SETTINGS` or `FAIL_ON_PROJECT_REPOS`): add that
repository to its `dependencyResolutionManagement` block.

## Use

```dart
import 'package:offerzy/offerzy.dart';

// Once, at launch
await Offerzy.configure(placementKey: 'your placement’s public key');

// After the user signs in: your own id for them, the {user_id} in your postbacks
await Offerzy.setUser(account.id);

// On a button
await Offerzy.show();

// When they sign out
await Offerzy.setUser(null);
```

Optional, to keep your app up to date:

```dart
// In your State: keep the subscriptions, and cancel them all in dispose(),
// or each visit to the screen adds more.
final subscriptions = [
  Offerzy.onClosed.listen((_) => refreshBalance()),
  Offerzy.onReward.listen((reward) => showToast('+${reward.amount} ${reward.currency}')),
  Offerzy.onError.listen((error) => debugPrint('${error.code}: ${error.message}')),
];
```

**Credit users from your postback, never from `onReward`.** It's a notice for
the screen: it can arrive before your server gets the postback, and only while
the wall is open.

| Call | What it does |
|---|---|
| `configure(placementKey:)` | Sets your placement. Never uses the network. |
| `setUser(userId)` | Your id for the user, up to 100 characters; `null` signs out and closes the wall. |
| `show({offerId, sub1 … sub5})` | Opens the wall. Completes with `false` when nothing opened; `onError` says why. |
| `close()` | Closes the wall. |
| `isShowing` | Whether the wall is open. |
| `setLogLevel(level)` | `none`, `error`, `info` or `debug`, to Logcat or the Xcode console under "Offerzy". |
| `onOpened`, `onClosed`, `onReward`, `onError` | What the wall does: opened first and closed last, once each time it's shown. |
| `version`, `nativeVersion` | This package's version, and the native SDK's underneath. |

Error codes: `NOT_CONFIGURED`, `USER_NOT_SET`, `INVALID_USER_ID`,
`INVALID_KEY`, `OFFLINE`, `LOAD_FAILED`, `ALREADY_SHOWING`, `INTERNAL`; on
Android also `NO_ACTIVITY` and `WEBVIEW_UNAVAILABLE`, on iOS
`NO_VIEW_CONTROLLER`. Each error says whether it's `retryable`.

## What's inside

| Platform | Native SDK |
|---|---|
| Android | `io.offerzy:offerwall:0.1.2`, from `https://cdn.offerzy.io/maven` |
| iOS | Offerzy iOS SDK 0.1.2 ([github.com/sara-khan-code/offerzy-ios](https://github.com/sara-khan-code/offerzy-ios)), its sources compiled into this plugin, with its privacy manifest |

Don't add the native iOS SDK to the same app as well: this plugin already
contains it.

## Working on this plugin

Clone it into a folder named `offerzy_flutter` (or `offerzy`): Flutter's Swift
Package Manager support needs the folder to match the package name.

```sh
flutter test                                      # unit tests
cd example && flutter test integration_test -d <device> \
  --dart-define=OFFERZY_KEY=<a live placement's key>
dart run pigeon --input pigeon/messages.dart      # after changing the Dart ↔ native interface
scripts/vendor-ios-sdk.sh 0.1.0                   # take a newer iOS SDK
```

## Licence

MIT, © Zyrova Labs (SMC-Private) Limited: see [LICENSE](LICENSE). The licence
covers the code only, not the Offerzy name or logo.
