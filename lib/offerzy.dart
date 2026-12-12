/// The Offerzy offerwall for Flutter apps, with Offerzy's Android and iOS SDKs underneath.
///
/// ```dart
/// await Offerzy.configure(placementKey: 'your placement’s public key'); // once, at launch
/// await Offerzy.setUser(account.id);                                     // after the user signs in
/// await Offerzy.show();                                                  // on a button
/// ```
///
/// Users are credited by Offerzy's postbacks to your server, never from the app.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'src/messages.g.dart';

/// What a user earned, in your placement's currency.
@immutable
class OfferzyReward {
  const OfferzyReward({required this.amount, required this.currency, this.offerName});

  final double amount;

  /// The currency's name, as your placement has it: "Coins".
  final String currency;
  final String? offerName;

  @override
  String toString() => 'OfferzyReward($amount $currency, $offerName)';
}

/// Why the wall couldn't open or load.
///
/// [code] is one of `NOT_CONFIGURED`, `USER_NOT_SET`, `INVALID_USER_ID`, `INVALID_KEY`, `OFFLINE`,
/// `LOAD_FAILED`, `ALREADY_SHOWING` and `INTERNAL`; on Android also `NO_ACTIVITY` and
/// `WEBVIEW_UNAVAILABLE`, on iOS `NO_VIEW_CONTROLLER`.
@immutable
class OfferzyError {
  const OfferzyError({required this.code, required this.message, required this.retryable});

  final String code;

  /// For you, not for your users.
  final String message;

  /// Whether trying again later may work.
  final bool retryable;

  @override
  String toString() => 'OfferzyError($code: $message)';
}

/// How much the native SDK logs: to Logcat or the Xcode console, under "Offerzy".
enum OfferzyLogLevel { none, error, info, debug }

/// The Offerzy offerwall.
abstract final class Offerzy {
  /// This package's version.
  static const String version = '0.1.1';

  static OfferzyHostApi _api = OfferzyHostApi();
  static Stream<WallEventMessage> Function() _source = wallEvents;
  static StreamSubscription<WallEventMessage>? _subscription;
  static final StreamController<WallEventMessage> _events = StreamController<WallEventMessage>.broadcast();

  /// One native stream, listened to from the first call on, so nothing is missed and the order holds.
  static void _listen() {
    _subscription ??= _source().listen(_events.add);
  }

  /// The native SDK's version underneath.
  static Future<String> get nativeVersion => _api.nativeVersion();

  /// Sets the placement. Quick, never uses the network, and fine to call again.
  static Future<void> configure({required String placementKey}) {
    _listen();
    return _api.configure(placementKey);
  }

  /// Your own id for the user: it comes back in postbacks. `null` when they sign out, which closes the wall.
  static Future<void> setUser(String? userId) {
    _listen();
    return _api.setUser(userId);
  }

  /// Opens the wall, full screen. Completes with `false` when nothing opened; [onError] says why.
  ///
  /// [offerId] opens it at that offer (`ofzy_offer_…`); [sub1] to [sub5] are values of your own,
  /// up to 255 characters each, that come back in postbacks.
  static Future<bool> show({String? offerId, String? sub1, String? sub2, String? sub3, String? sub4, String? sub5}) {
    _listen();
    String? keep(String? value) => value == null || value.isEmpty ? null : value;
    return _api.show(
      ShowOptionsMessage(
        offerId: keep(offerId),
        sub1: keep(sub1),
        sub2: keep(sub2),
        sub3: keep(sub3),
        sub4: keep(sub4),
        sub5: keep(sub5),
      ),
    );
  }

  /// Closes the wall if it's open.
  static Future<void> close() => _api.close();

  /// Whether the wall is open.
  static Future<bool> get isShowing => _api.isShowing();

  /// How much the native SDK logs. [OfferzyLogLevel.error] at first.
  static Future<void> setLogLevel(OfferzyLogLevel level) => _api.setLogLevel(level.name);

  /// The wall's screen is up (its offers may still be loading). Comes once each time it's shown.
  static Stream<void> get onOpened => _of('opened').map((_) {});

  /// The wall is gone, whatever closed it: once for every [onOpened]. A good time to refresh the balance.
  static Stream<void> get onClosed => _of('closed').map((_) {});

  /// An offer was credited, to show the user. **Never credit users from here**: your server's
  /// postback does that, and may arrive later. Only comes while the wall is open.
  static Stream<OfferzyReward> get onReward => _of('reward')
      .where((e) => e.amount != null && e.currency != null)
      .map((e) => OfferzyReward(amount: e.amount!, currency: e.currency!, offerName: e.offerName));

  /// The wall couldn't open or load.
  static Stream<OfferzyError> get onError => _of(
    'error',
  ).map((e) => OfferzyError(code: e.code ?? 'INTERNAL', message: e.message ?? '', retryable: e.retryable ?? false));

  static Stream<WallEventMessage> _of(String type) {
    _listen();
    return _events.stream.where((e) => e.type == type);
  }

  /// For this package's own integration tests, in debug builds: opens the wall from another origin,
  /// such as a wall on the developer's computer. Does nothing in release builds.
  @visibleForTesting
  static Future<void> debugUseWall(String origin) => _api.debugUseWall(origin);

  /// For this package's unit tests: the native side and its events, replaced.
  @visibleForTesting
  static void debugReplaceNative(OfferzyHostApi api, Stream<WallEventMessage> Function() events) {
    _subscription?.cancel();
    _subscription = null;
    _api = api;
    _source = events;
  }
}
