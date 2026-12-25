## 0.2.1

- Bundle the iOS SDK 0.2.1. Android is unchanged (Android SDK 0.2.0).
- iOS: when the offerwall's code doesn't load, users see the error screen, with
  its close button and Try again, instead of an empty page. `onError` says
  `LOAD_FAILED` once.
- iOS: opening the offerwall for another user while the last one is still
  closing now opens it once that one is gone. It used to open nothing.
- iOS: the status bar stays readable on the error screen when the phone changes
  between light and dark.

## 0.2.0

- `Offerzy.open(placementKey:, userId:)` opens the wall for a user in one call:
  `configure`, `setUser` and `show` together. One Offerwall placement, and its
  one key, works on Android, iOS and the web.
- Bundle the iOS SDK 0.2.0 and depend on the Android SDK 0.2.0, which have the
  same one call.

## 0.1.2

- Bundle the iOS SDK and depend on the Android SDK at 0.1.3. Both reject
  private keys and sample keys locally and explain how to check placement status.
- Support settings-managed Gradle repositories.
- Initialize Flutter bindings before connecting. A missing native plugin now
  makes show() return false with an INTERNAL event explaining how to rebuild.

## 0.1.1

- Android SDK 0.1.2 and iOS SDK 0.1.2: user ids such as `null`, `undefined`,
  `[USER_ID]` or `USERID` are refused with `INVALID_USER_ID`, like
  `{USER_ID}`; Android gives the wall a second, not 300 ms, to answer Back.
- iOS: `onOpened` always comes before anything the wall reports (iOS SDK
  0.1.1), and the privacy manifest declares the wall's crash reports.
- README: cancel every stream subscription; what to do when Gradle can't find
  `io.offerzy:offerwall`.

## 0.1.0

- First version: opens the Offerzy offerwall with Offerzy's Android SDK
  (`io.offerzy:offerwall` 0.1.1) and iOS SDK (0.1.1, its sources compiled into
  this plugin).
- `configure`, `setUser`, `show` (with `offerId` and `sub1` to `sub5`), `close`,
  `isShowing`, `setLogLevel`, and the `onOpened`, `onClosed`, `onReward` and
  `onError` streams.
