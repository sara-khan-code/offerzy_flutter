# offerzy

The Offerzy offerwall for Flutter apps. It opens your placement's hosted
offerwall full screen with Offerzy's own [Android](https://documentation.offerzy.io/sdk/android)
and [iOS](https://documentation.offerzy.io/sdk/ios) SDKs underneath. Your
placement key and your server's postbacks work exactly as they do on the web.

- Flutter 3.32 or newer with Dart 3.8 or newer
- Android 7.0 (API 24) and iOS 15 or newer
- Swift Package Manager or CocoaPods on iOS

Full guide: **https://documentation.offerzy.io/sdk/flutter**

## Install

```sh
flutter pub add offerzy
```

Rebuild and relaunch the native app after installation. Hot reload cannot
install a native plugin. If the plugin is missing, stop the app, run `flutter pub get`
and build it again on Android or iOS.

Android projects using project repositories get the Offerzy repository automatically.
If you manage repositories in settings, including `PREFER_SETTINGS` and
`FAIL_ON_PROJECT_REPOS`, add this inside the existing
`dependencyResolutionManagement.repositories` block in `android/settings.gradle.kts`.

```kotlin
maven {
    url = uri("https://cdn.offerzy.io/maven")
    content { includeGroup("io.offerzy") }
}
```

## Use

Create an Offerwall placement per platform. Copy each **Integrations → Public key**
and keep private and API keys on your server. The placement must be **Live** to
load offers. If you get `INVALID_KEY`, check its status first. During review,
test delivery to a test account under **Postback → Send a test postback**.

Use your existing root widget in place of `MyApp`. Await `onSignedIn` before
showing the button, including when you restore a session. Call `onSignedOut` at logout.

```dart
import 'dart:async';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:offerzy/offerzy.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Offerzy.configure(
    placementKey: Platform.isIOS ? 'YOUR_IOS_PUBLIC_KEY' : 'YOUR_ANDROID_PUBLIC_KEY',
  );
  runApp(const MyApp());
}

StreamSubscription<OfferzyError>? _errors;

Future<void> onSignedIn(String userId) async {
  _errors ??= Offerzy.onError.listen((e) => debugPrint('${e.code}: ${e.message}'));
  await Offerzy.setUser(userId);
}

// Connect your rewards button with onPressed: openRewards
Future<void> openRewards() async {
  await Offerzy.show();
}

Future<void> onSignedOut() async {
  await Offerzy.setUser(null);
  await _errors?.cancel();
  _errors = null;
}
```

For screen-specific events, manage subscriptions in the screen’s State.

```dart
// In your State: keep the subscriptions, and cancel them all in dispose(),
// or each visit to the screen adds more.
final subscriptions = [
  Offerzy.onClosed.listen((_) => refreshBalance()),
  Offerzy.onReward.listen((reward) => showToast('+${reward.amount} ${reward.currency}')),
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
| Android | `io.offerzy:offerwall:0.1.3`, from `https://cdn.offerzy.io/maven` |
| iOS | Offerzy iOS SDK 0.1.3 ([github.com/sara-khan-code/offerzy-ios](https://github.com/sara-khan-code/offerzy-ios)), its sources compiled into this plugin, with its privacy manifest |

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
