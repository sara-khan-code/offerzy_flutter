import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:offerzy/offerzy.dart';

/// Your placement's public key, from the Offerzy dashboard. It can also be typed in the app.
const placementKey = '';

/// Your own id for the signed-in user.
const userId = 'example-user-1';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFFF2620F);
    return MaterialApp(
      title: 'Offerzy Flutter',
      themeMode: ThemeMode.system,
      theme: ThemeData(colorSchemeSeed: seed),
      darkTheme: ThemeData(colorSchemeSeed: seed, brightness: Brightness.dark),
      home: const ExamplePage(),
    );
  }
}

class ExamplePage extends StatefulWidget {
  const ExamplePage({super.key});

  @override
  State<ExamplePage> createState() => _ExamplePageState();
}

class _ExamplePageState extends State<ExamplePage> {
  final _key = TextEditingController(text: placementKey);
  // Optional: an offer to open the wall at (ofzy_offer_…), as Offerzy.show(offerId: …) does.
  final _offerId = TextEditingController();
  final _lines = <String>[];
  final _subscriptions = <StreamSubscription<Object?>>[];
  String _nativeVersion = '';

  void _log(String line) => setState(() => _lines.add(line));

  @override
  void initState() {
    super.initState();
    _subscriptions.addAll([
      Offerzy.onOpened.listen((_) => _log('opened')),
      Offerzy.onClosed.listen((_) => _log('closed')),
      Offerzy.onReward.listen((r) => _log('reward ${r.amount} ${r.currency}')),
      Offerzy.onError.listen((e) => _log('error ${e.code}')),
    ]);
    Offerzy.setLogLevel(OfferzyLogLevel.debug);
    Offerzy.setUser(userId);
    Offerzy.nativeVersion.then((v) => setState(() => _nativeVersion = v));
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _key.dispose();
    _offerId.dispose();
    super.dispose();
  }

  Future<void> _show() async {
    await Offerzy.configure(placementKey: _key.text.trim());
    await Offerzy.show(offerId: _offerId.text.trim(), sub1: 'example');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final mono = text.bodySmall?.copyWith(fontFamily: 'monospace');
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Offerzy Flutter', style: text.headlineSmall),
            Text(
              'package ${Offerzy.version} · ${Theme.of(context).platform.name} SDK $_nativeVersion',
              style: text.bodySmall,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _key,
              autocorrect: false,
              style: mono,
              decoration: const InputDecoration(border: OutlineInputBorder(), hintText: "Your placement's public key"),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _offerId,
              autocorrect: false,
              style: mono,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Offer ID (optional): ofzy_offer_…',
              ),
            ),
            const SizedBox(height: 8),
            Text('User: $userId', style: text.bodySmall),
            const SizedBox(height: 12),
            FilledButton(onPressed: _show, child: const Text('Show offerwall')),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => Offerzy.setUser(null), child: const Text('Sign out')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(onPressed: () => Offerzy.setUser(userId), child: const Text('Sign in')),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(_lines.isEmpty ? 'No events yet' : _lines.join('\n'), style: mono),
          ],
        ),
      ),
    );
  }
}
