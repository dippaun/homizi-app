import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';
import 'package:homizi/ui/kit/homizi_refresh_indicator.dart';
import 'package:lottie/lottie.dart';

const _tiny =
    '{"v":"5.7.0","fr":30,"ip":0,"op":30,"w":100,"h":100,"nm":"t",'
    '"ddd":0,"assets":[],"layers":[{"ddd":0,"ind":1,"ty":4,"nm":"s","sr":1,'
    '"ks":{"o":{"a":0,"k":100},"r":{"a":0,"k":0},"p":{"a":0,"k":[50,50,0]},'
    '"a":{"a":0,"k":[0,0,0]},"s":{"a":0,"k":[100,100,100]}},"ao":0,'
    '"shapes":[{"ty":"gr","it":[{"ty":"el","p":{"a":0,"k":[0,0]},'
    '"s":{"a":0,"k":[40,40]},"nm":"e"},{"ty":"fl","c":{"a":0,'
    '"k":[0.97,0.34,0.13,1]},"o":{"a":0,"k":100},"r":1,"nm":"f"},'
    '{"ty":"tr","p":{"a":0,"k":[0,0]},"a":{"a":0,"k":[0,0]},'
    '"s":{"a":0,"k":[100,100]},"r":{"a":0,"k":0},"o":{"a":0,"k":100}}],'
    '"nm":"g"}],"ip":0,"op":30,"st":0,"bm":0}]}';

/// An asset bundle holding only the files a test lists.
class _Bundle extends CachingAssetBundle {
  _Bundle(this.files);

  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage(<String, Object>{
        for (final path in files.keys) path: <Object>[],
      })!;
    }
    final text = files[key];
    if (text == null) {
      return rootBundle.load(key);
    }
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(text)));
  }
}

Widget _host(AssetBundle bundle, Widget child, {bool reduced = false}) {
  return DefaultAssetBundle(
    bundle: bundle,
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
}

const _path = 'assets/animations/success_tick.json';
const _fallbackKey = Key('fallback');

void main() {
  setUp(HomiziAnimations.resetCache);

  testWidgets('shows the fallback when the file is missing', (tester) async {
    var loaded = false;
    await tester.pumpWidget(
      _host(
        _Bundle({}),
        HomiziAnimation(
          HomiziAnim.successTick,
          onLoaded: () => loaded = true,
          fallback: const Text('today', key: _fallbackKey),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_fallbackKey), findsOneWidget);
    expect(find.byType(Lottie), findsNothing);
    expect(loaded, isFalse);
  });

  testWidgets('shows the fallback when the file is not valid', (tester) async {
    await tester.pumpWidget(
      _host(
        _Bundle({_path: 'not json'}),
        const HomiziAnimation(
          HomiziAnim.successTick,
          fallback: Text('today', key: _fallbackKey),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_fallbackKey), findsOneWidget);
    expect(find.byType(Lottie), findsNothing);
  });

  testWidgets('plays the animation once when the file is valid', (
    tester,
  ) async {
    var loaded = false;
    var completed = false;
    await tester.pumpWidget(
      _host(
        _Bundle({_path: _tiny}),
        HomiziAnimation(
          HomiziAnim.successTick,
          onLoaded: () => loaded = true,
          onCompleted: () => completed = true,
          fallback: const Text('today', key: _fallbackKey),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    expect(loaded, isTrue);
    expect(find.byKey(_fallbackKey), findsNothing);
    final lottie = tester.widget<Lottie>(find.byType(Lottie));
    expect(lottie.controller!.isAnimating, isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(completed, isTrue);
    expect(lottie.controller!.value, 1);
  });

  testWidgets('repeat keeps looping', (tester) async {
    await tester.pumpWidget(
      _host(
        _Bundle({_path: _tiny}),
        const HomiziAnimation(HomiziAnim.successTick, repeat: true),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    final lottie = tester.widget<Lottie>(find.byType(Lottie));
    expect(lottie.controller!.isAnimating, isTrue);
  });

  testWidgets('reduced motion shows the final frame', (tester) async {
    await tester.pumpWidget(
      _host(
        _Bundle({_path: _tiny}),
        const HomiziAnimation(HomiziAnim.successTick, repeat: true),
        reduced: true,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    final lottie = tester.widget<Lottie>(find.byType(Lottie));
    expect(lottie.controller!.isAnimating, isFalse);
    expect(lottie.controller!.value, 1);
  });

  testWidgets('the animation never takes taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        _Bundle({_path: _tiny}),
        Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
              ),
            ),
            const Center(
              child: HomiziAnimation(
                HomiziAnim.successTick,
                width: 100,
                height: 100,
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    await tester.tapAt(tester.getCenter(find.byType(Lottie)));
    expect(taps, 1);
  });

  testWidgets('empty state keeps its photo until the file exists', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        _Bundle({}),
        const EmptyState(
          title: 'Nothing here',
          message: 'Come back later',
          animation: HomiziAnim.emptyMatches,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(Lottie), findsNothing);
  });

  testWidgets('empty state shows the animation when the file exists', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        _Bundle({'assets/animations/empty_matches.json': _tiny}),
        const EmptyState(
          title: 'Nothing here',
          message: 'Come back later',
          animation: HomiziAnim.emptyMatches,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    expect(find.byType(Lottie), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.text('Nothing here'), findsOneWidget);
  });

  testWidgets('one-shot overlay does nothing when the file is missing', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      _host(
        _Bundle({}),
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    await playHomiziAnimation(context, HomiziAnim.likeSent);
    await tester.pump();
    expect(find.byType(Lottie), findsNothing);
  });

  testWidgets('one-shot overlay plays, ignores taps, then goes away', (
    tester,
  ) async {
    late BuildContext context;
    var taps = 0;
    await tester.pumpWidget(
      _host(
        _Bundle({'assets/animations/like_sent.json': _tiny}),
        Builder(
          builder: (c) {
            context = c;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const SizedBox.expand(),
            );
          },
        ),
      ),
    );
    await playHomiziAnimation(context, HomiziAnim.likeSent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    expect(find.byType(Lottie), findsOneWidget);
    await tester.tapAt(const Offset(400, 300));
    expect(taps, 1);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.byType(Lottie), findsNothing);
  });

  testWidgets('refresh indicator shows no Material spinner or Lottie', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        _Bundle({}),
        HomiziRefreshIndicator(
          onRefresh: () async {},
          child: ListView(children: const [Text('row')]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RefreshIndicator), findsOneWidget);
    expect(find.byType(Lottie), findsNothing);
  });

  testWidgets('refresh indicator shows the HOMIZI loader while refreshing', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        _Bundle({}),
        HomiziRefreshIndicator(
          onRefresh: () => Future<void>.delayed(const Duration(seconds: 1)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [SizedBox(height: 100, child: Text('row'))],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    await tester.fling(find.text('row'), const Offset(0, 400), 1000);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(HomiziLoader), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(HomiziLoader), findsNothing);
  });
}
