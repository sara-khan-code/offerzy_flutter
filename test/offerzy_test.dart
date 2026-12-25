import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:offerzy/offerzy.dart';
import 'package:offerzy/src/messages.g.dart';

/// The native side, faked: it records what Dart asked for.
class FakeHost implements OfferzyHostApi {
  final calls = <String>[];
  ShowOptionsMessage? shown;
  bool showResult = true;

  @override
  Future<void> configure(String placementKey) async => calls.add('configure $placementKey');

  @override
  Future<void> setUser(String? userId) async => calls.add('setUser $userId');

  @override
  Future<bool> show(ShowOptionsMessage options) async {
    calls.add('show');
    shown = options;
    return showResult;
  }

  @override
  Future<void> close() async => calls.add('close');

  @override
  Future<bool> isShowing() async => false;

  @override
  Future<void> setLogLevel(String level) async => calls.add('setLogLevel $level');

  @override
  Future<String> nativeVersion() async => '9.9.9';

  @override
  Future<void> debugUseWall(String origin) async => calls.add('debugUseWall $origin');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHost host;
  late StreamController<WallEventMessage> native;

  setUp(() {
    host = FakeHost();
    native = StreamController<WallEventMessage>();
    Offerzy.debugReplaceNative(host, () => native.stream);
  });

  test('open sets the key and the user, then shows, in one call', () async {
    expect(await Offerzy.open(placementKey: 'ofzy_live_1', userId: 'user-1', offerId: '', sub1: 'home'), isTrue);
    expect(host.calls, ['configure ofzy_live_1', 'setUser user-1', 'show']);
    expect(host.shown?.offerId, isNull);
    expect(host.shown?.sub1, 'home');
  });

  test('calls reach the native SDK as they were made', () async {
    await Offerzy.configure(placementKey: 'ofzy_live_1');
    await Offerzy.setUser('user-1');
    await Offerzy.setLogLevel(OfferzyLogLevel.debug);
    await Offerzy.close();
    await Offerzy.setUser(null);
    expect(host.calls, ['configure ofzy_live_1', 'setUser user-1', 'setLogLevel debug', 'close', 'setUser null']);
    expect(await Offerzy.nativeVersion, '9.9.9');
    expect(await Offerzy.isShowing, isFalse);
  });

  test('show passes its options, without the empty ones, and what the SDK answers', () async {
    host.showResult = false;
    expect(await Offerzy.show(offerId: 'ofzy_offer_0123456789abcdef', sub1: 'home', sub2: ''), isFalse);
    expect(host.shown!.offerId, 'ofzy_offer_0123456789abcdef');
    expect(host.shown!.sub1, 'home');
    expect(host.shown!.sub2, isNull);
    expect(host.shown!.sub5, isNull);
  });

  test('the native stream reaches each event in order', () async {
    final heard = <Object>[];
    final subscriptions = [
      Offerzy.onOpened.listen((_) => heard.add('opened')),
      Offerzy.onReward.listen((r) => heard.add('reward ${r.amount} ${r.currency} ${r.offerName}')),
      Offerzy.onError.listen((e) => heard.add('error ${e.code} ${e.retryable}')),
      Offerzy.onClosed.listen((_) => heard.add('closed')),
    ];
    native
      ..add(WallEventMessage(type: 'opened'))
      ..add(WallEventMessage(type: 'reward', amount: 12.5, currency: 'Coins', offerName: 'Royal Match'))
      ..add(WallEventMessage(type: 'reward', currency: 'Coins'))
      ..add(WallEventMessage(type: 'error', code: 'LOAD_FAILED', message: 'No.', retryable: true))
      ..add(WallEventMessage(type: 'error'))
      ..add(WallEventMessage(type: 'dance'))
      ..add(WallEventMessage(type: 'closed'));
    await pumpEventQueue();
    expect(heard, [
      'opened',
      'reward 12.5 Coins Royal Match',
      'error LOAD_FAILED true',
      'error INTERNAL false',
      'closed',
    ]);
    for (final s in subscriptions) {
      await s.cancel();
    }
  });

  test('an unregistered plugin returns false and reports a single actionable error', () async {
    Offerzy.debugReplaceNative(OfferzyHostApi(), wallEvents);
    final errors = <OfferzyError>[];
    final listener = Offerzy.onError.listen(errors.add);
    addTearDown(listener.cancel);
    await Offerzy.configure(placementKey: 'ofzy_live_1');
    await Offerzy.setUser('user-1');
    expect(await Offerzy.show(), isFalse);
    await pumpEventQueue();
    expect(errors.single.code, 'INTERNAL');
    expect(errors.single.message, contains('rebuild'));
    expect(errors.single.retryable, isFalse);
    expect(await Offerzy.isShowing, isFalse);
    expect(await Offerzy.nativeVersion, isEmpty);
  });

  test('version is the package version', () {
    expect(Offerzy.version, '0.2.1');
  });
}
