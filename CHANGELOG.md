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
