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
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsFlutterBinding;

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
  static const String version = '0.2.0';

  static OfferzyHostApi _api = OfferzyHostApi();
  static Stream<WallEventMessage> Function() _source = wallEvents;
  static StreamSubscription<WallEventMessage>? _subscription;
  static final StreamController<WallEventMessage> _events = StreamController<WallEventMessage>.broadcast();

  static const _missingPlugin =
      'The Offerzy native plugin is missing. Stop the app, run flutter pub get, then rebuild and relaunch on Android or iOS. Hot reload cannot install a plugin.';
  static Future<String>? _connection;

  // EventChannel reports a missing plugin as an uncaught Flutter error. Check the host first,
  // sharing the same handshake across startup calls and subscriptions.
  static Future<String> _connect() async {
    WidgetsFlutterBinding.ensureInitialized();
    final version = await _call(_api.nativeVersion, '');
    if (version.isNotEmpty) {
      _subscription = _source().listen(_events.add);
    } else {
      debugPrint('[Offerzy] $_missingPlugin');
    }
    return version;
  }

  static Future<T> _call<T>(Future<T> Function() call, T fallback) async {
    try {
      return await call();
    } on MissingPluginException {
      return fallback;
    } on PlatformException catch (error) {
      if (error.code != 'channel-error') rethrow;
      return fallback;
    }
  }

  /// The native SDK's version, or an empty string if the plugin is missing.
  static Future<String> get nativeVersion => _connection ??= _connect();

  static Future<void> _send(Future<void> Function() call) async {
    if ((await nativeVersion).isNotEmpty) await _call<void>(call, null);
  }

  /// Sets the placement. Quick, never uses the network, and fine to call again.
  static Future<void> configure({required String placementKey}) => _send(() => _api.configure(placementKey));

  /// Your own id for the user: it comes back in postbacks. `null` when they sign out, which closes the wall.
  static Future<void> setUser(String? userId) => _send(() => _api.setUser(userId));

  /// Opens the wall for [userId], full screen, in one call: [configure] with [placementKey], [setUser] with
  /// [userId], then [show]. The same key works on Android, iOS and the web. Completes with `false` when
  /// nothing opened; [onError] says why.
  static Future<bool> open({
    required String placementKey,
    required String userId,
    String? offerId,
    String? sub1,
    String? sub2,
    String? sub3,
    String? sub4,
    String? sub5,
  }) async {
    await configure(placementKey: placementKey);
    await setUser(userId);
    return show(offerId: offerId, sub1: sub1, sub2: sub2, sub3: sub3, sub4: sub4, sub5: sub5);
  }

  /// Opens the wall, full screen. Completes with `false` when nothing opened; [onError] says why.
  ///
  /// [offerId] opens it at that offer (`ofzy_offer_…`); [sub1] to [sub5] are values of your own,
  /// up to 255 characters each, that come back in postbacks.
  static Future<bool> show({
    String? offerId,
    String? sub1,
    String? sub2,
    String? sub3,
    String? sub4,
    String? sub5,
  }) async {
    String? keep(String? value) => value == null || value.isEmpty ? null : value;
    final options = ShowOptionsMessage(
      offerId: keep(offerId),
      sub1: keep(sub1),
      sub2: keep(sub2),
      sub3: keep(sub3),
      sub4: keep(sub4),
      sub5: keep(sub5),
    );
    if ((await nativeVersion).isNotEmpty) {
      final opened = await _call<bool?>(() => _api.show(options), null);
      if (opened != null) return opened;
    }
    _events.add(WallEventMessage(type: 'error', code: 'INTERNAL', message: _missingPlugin, retryable: false));
    return false;
  }

  /// Closes the wall if it's open.
  static Future<void> close() => _send(_api.close);

  /// Whether the wall is open.
  static Future<bool> get isShowing async => (await nativeVersion).isNotEmpty && await _call(_api.isShowing, false);

  /// How much the native SDK logs. [OfferzyLogLevel.error] at first.
  static Future<void> setLogLevel(OfferzyLogLevel level) => _send(() => _api.setLogLevel(level.name));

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
    unawaited(nativeVersion);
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
    _connection = null;
    _api = api;
    _source = events;
  }
}
