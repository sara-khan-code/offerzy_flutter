import 'package:pigeon/pigeon.dart';

// The interface between Dart and the native Offerzy SDKs. After editing:
//   dart run pigeon --input pigeon/messages.dart

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'offerzy',
    dartOut: 'lib/src/messages.g.dart',
    kotlinOut: 'android/src/main/kotlin/io/offerzy/flutter/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'io.offerzy.flutter'),
    swiftOut: 'ios/offerzy/Sources/offerzy/Messages.g.swift',
  ),
)
/// What `show` passes to the native SDK.
class ShowOptionsMessage {
  String? offerId;
  String? sub1;
  String? sub2;
  String? sub3;
  String? sub4;
  String? sub5;
}

/// One thing the wall did, in order: `opened`, `closed`, `reward` (amount, currency, offerName)
/// or `error` (code, message, retryable).
class WallEventMessage {
  WallEventMessage({required this.type});

  String type;
  double? amount;
  String? currency;
  String? offerName;
  String? code;
  String? message;
  bool? retryable;
}

@HostApi()
abstract class OfferzyHostApi {
  void configure(String placementKey);

  void setUser(String? userId);

  /// Resolves false when nothing opened; an `error` event says why.
  @async
  bool show(ShowOptionsMessage options);

  void close();

  bool isShowing();

  void setLogLevel(String level);

  /// The native SDK's version: Android's or iOS's.
  String nativeVersion();

  /// Debug builds only, for the plugin's own tests: opens the wall from another origin.
  void debugUseWall(String origin);
}

@EventChannelApi()
abstract class OfferzyEventApi {
  WallEventMessage wallEvents();
}
