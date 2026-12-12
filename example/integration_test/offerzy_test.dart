// The plugin on a real simulator, emulator or phone: Dart → native SDK → events back.
//
// Against a wall on the developer's computer (debug builds only):
//   flutter test integration_test/offerzy_test.dart -d <device> \
//     --dart-define=OFFERZY_WALL=http://127.0.0.1:5176 --dart-define=OFFERZY_KEY=<a live placement's key>
// On Android, `adb reverse tcp:5176 tcp:5176` first.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:offerzy/offerzy.dart';

const wall = String.fromEnvironment('OFFERZY_WALL');
const key = String.fromEnvironment('OFFERZY_KEY');
const user = 'flutter-test-1';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final seen = <String>[];
  final waiters = <void Function()>[];
  void note(String event) {
    seen.add(event);
    for (final wake in List.of(waiters)) {
      wake();
    }
  }

  /// Completes once `count` events have been seen in all, or after `seconds`.
  Future<void> until(int count, {int seconds = 30}) {
    final done = Completer<void>();
    void check() {
      if (seen.length >= count && !done.isCompleted) done.complete();
    }

    waiters.add(check);
    check();
    return done.future.timeout(Duration(seconds: seconds), onTimeout: () {}).whenComplete(() => waiters.remove(check));
  }

  List<String> since(int from) => seen.sublist(from);

  setUpAll(() async {
    expect(key, isNotEmpty, reason: '--dart-define=OFFERZY_KEY');
    Offerzy.onOpened.listen((_) => note('opened'));
    Offerzy.onClosed.listen((_) => note('closed'));
    Offerzy.onError.listen((e) => note('error ${e.code}'));
    if (wall.isNotEmpty) await Offerzy.debugUseWall(wall);
    await Offerzy.setLogLevel(OfferzyLogLevel.debug);
  });

  testWidgets('the plugin drives the native SDK and hears it back', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('Offerzy integration test'))),
      ),
    );
    expect(await Offerzy.nativeVersion, matches(RegExp(r'^\d+\.\d+\.\d+$')));
    await Offerzy.configure(placementKey: key);
    await Offerzy.setUser(user);

    // 1. Opens; closing from the app as soon as it's up gives exactly one closed.
    var from = seen.length;
    var closing = Offerzy.onOpened.listen((_) => Offerzy.close());
    expect(await Offerzy.show(sub1: 'flutter-test'), isTrue);
    await until(from + 2);
    await closing.cancel();
    expect(since(from), ['opened', 'closed'], reason: 'opened then closed');
    expect(await Offerzy.isShowing, isFalse);

    // 2. A placeholder user id: refused before anything opens.
    from = seen.length;
    await Offerzy.setUser('{USER_ID}');
    expect(await Offerzy.show(), isFalse);
    await until(from + 1, seconds: 5);
    expect(since(from), ['error INVALID_USER_ID']);

    // 3. No user.
    from = seen.length;
    await Offerzy.setUser(null);
    expect(await Offerzy.show(), isFalse);
    await until(from + 1, seconds: 5);
    expect(since(from), ['error USER_NOT_SET']);

    // 4. Signing out while it's up closes it.
    from = seen.length;
    await Offerzy.setUser(user);
    final signOut = Offerzy.onOpened.listen((_) => Offerzy.setUser(null));
    expect(await Offerzy.show(), isTrue);
    await until(from + 2);
    await signOut.cancel();
    expect(since(from), ['opened', 'closed'], reason: 'sign out closes it');

    // 5. A second show while one is up is refused.
    from = seen.length;
    await Offerzy.setUser(user);
    bool? second;
    final twice = Offerzy.onOpened.listen((_) async {
      second = await Offerzy.show();
      await Offerzy.close();
    });
    expect(await Offerzy.show(), isTrue);
    await until(from + 3);
    await twice.cancel();
    expect(second, isFalse);
    expect(since(from), ['opened', 'error ALREADY_SHOWING', 'closed']);

    // 6. An unknown key: the wall itself loads and says so; then the app closes it.
    from = seen.length;
    await Offerzy.configure(placementKey: 'ofzy_live_00000000000000000000000000000000');
    final unknown = Offerzy.onError.listen((e) {
      if (e.code == 'INVALID_KEY') Offerzy.close();
    });
    expect(await Offerzy.show(), isTrue);
    await until(from + 3, seconds: 45);
    await unknown.cancel();
    expect(since(from), ['opened', 'error INVALID_KEY', 'closed'], reason: 'the wall reports the unknown key');
  });
}
