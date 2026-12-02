import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pour_transition/pour_transition.dart';

const _home = Key('home');
const _detail = Key('detail');

/// A bare app with no Material dependency.
Widget _app({
  required Widget home,
  bool disableAnimations = false,
  List<Page<Object?>>? pages,
  GlobalKey<NavigatorState>? navigatorKey,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: const Size(400, 800),
      disableAnimations: disableAnimations,
    ),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Navigator(
        key: navigatorKey,
        pages: pages ?? <Page<Object?>>[_SimplePage(child: home)],
        onDidRemovePage: (_) {},
      ),
    ),
  );
}

class _SimplePage extends Page<void> {
  const _SimplePage({required this.child, super.key});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    pageBuilder: (context, _, _) => child,
  );
}

Widget _screen(Key key, Color color) =>
    ColoredBox(key: key, color: color, child: const SizedBox.expand());

RenderPour? _renderPour(WidgetTester tester) {
  final finder = find.byWidgetPredicate(
    (w) => w.runtimeType.toString() == '_PourBox',
  );
  if (finder.evaluate().isEmpty) {
    return null;
  }
  return tester.renderObject<RenderPour>(finder.first);
}

List<Layer> _layers(WidgetTester tester) {
  final root = tester.binding.renderViews.first.debugLayer!;
  final out = <Layer>[];
  void visit(Layer layer) {
    out.add(layer);
    if (layer is ContainerLayer) {
      var child = layer.firstChild;
      while (child != null) {
        visit(child);
        child = child.nextSibling;
      }
    }
  }

  visit(root);
  return out;
}

void main() {
  setUpAll(() async {
    await PourShader.load();
  });

  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
  });

  tearDown(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
    PourShader.debugForceFallback = false;
    PourTapTracker.clear();
  });

  group('PourPageRoute', () {
    testWidgets('pushes, pours and pops', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          navigatorKey: navigator,
          home: _screen(_home, const Color(0xFFFFFFFF)),
        ),
      );

      unawaited(
        navigator.currentState!.push(
          PourPageRoute<void>(
            origin: const Offset(100, 200),
            color: const Color(0xFF3366FF),
            builder: (_) => _screen(_detail, const Color(0xFFFF0000)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final render = _renderPour(tester)!;
      expect(render.progress, greaterThan(0));
      expect(render.progress, lessThan(1));
      expect(render.origin, const Offset(100, 200));
      expect(render.color, const Color(0xFF3366FF));
      expect(find.byKey(_home), findsOneWidget);
      expect(find.byKey(_detail), findsOneWidget);

      await tester.pumpAndSettle();
      expect(_renderPour(tester)!.progress, 1);
      // A settled route paints without a mask layer.
      expect(_layers(tester).whereType<ShaderMaskLayer>(), isEmpty);
      expect(_layers(tester).whereType<ClipPathLayer>(), isEmpty);
      expect(find.byKey(_home), findsNothing);

      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final draining = _renderPour(tester)!;
      expect(draining.progress, greaterThan(0));
      expect(draining.progress, lessThan(1));

      await tester.pumpAndSettle();
      expect(find.byKey(_detail), findsNothing);
      expect(find.byKey(_home), findsOneWidget);
    });

    testWidgets('uses its durations', (tester) async {
      final route = PourPageRoute<void>(
        duration: const Duration(seconds: 1),
        reverseDuration: const Duration(milliseconds: 200),
        builder: (_) => const SizedBox(),
      );
      expect(route.transitionDuration, const Duration(seconds: 1));
      expect(
        route.reverseTransitionDuration,
        const Duration(milliseconds: 200),
      );
      expect(route.opaque, isTrue);
    });

    testWidgets('paints with the shader mid-pour', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          navigatorKey: navigator,
          home: _screen(_home, const Color(0xFFFFFFFF)),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          PourPageRoute<void>(
            builder: (_) => _screen(_detail, const Color(0xFFFF0000)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(PourShader.program, isNotNull);
      expect(_layers(tester).whereType<ShaderMaskLayer>(), isNotEmpty);
      await tester.pumpAndSettle();
    });

    testWidgets('falls back to a circular clip without the shader', (
      tester,
    ) async {
      PourShader.debugForceFallback = true;
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          navigatorKey: navigator,
          home: _screen(_home, const Color(0xFFFFFFFF)),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          PourPageRoute<void>(
            origin: const Offset(50, 60),
            builder: (_) => _screen(_detail, const Color(0xFFFF0000)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(_layers(tester).whereType<ShaderMaskLayer>(), isEmpty);
      final clips = _layers(tester).whereType<ClipPathLayer>().toList();
      expect(clips, hasLength(1));
      final bounds = clips.single.clipPath!.getBounds();
      expect(bounds.center.dx, closeTo(50, 0.5));
      expect(bounds.center.dy, closeTo(60, 0.5));
      expect(bounds.width, closeTo(bounds.height, 0.5));

      await tester.pumpAndSettle();
      expect(find.byKey(_detail), findsOneWidget);
    });
  });

  group('reduced motion', () {
    testWidgets('fades instead of pouring', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          navigatorKey: navigator,
          disableAnimations: true,
          home: _screen(_home, const Color(0xFFFFFFFF)),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          PourPageRoute<void>(
            builder: (_) => _screen(_detail, const Color(0xFFFF0000)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(_renderPour(tester), isNull);
      final fade = tester.widget<FadeTransition>(
        find
            .ancestor(
              of: find.byKey(_detail),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      expect(fade.opacity.value, greaterThan(0));
      expect(fade.opacity.value, lessThan(1));
      await tester.pumpAndSettle();
      expect(find.byKey(_detail), findsOneWidget);
    });
  });

  group('PourPage', () {
    testWidgets('works with the pages API', (tester) async {
      Widget build(bool showDetail) => _app(
        home: const SizedBox(),
        pages: <Page<Object?>>[
          _SimplePage(
            key: const ValueKey('home'),
            child: _screen(_home, const Color(0xFFFFFFFF)),
          ),
          if (showDetail)
            PourPage<void>(
              key: const ValueKey('detail'),
              origin: const Offset(10, 20),
              child: _screen(_detail, const Color(0xFFFF0000)),
            ),
        ],
      );

      await tester.pumpWidget(build(false));
      await tester.pumpWidget(build(true));
      await tester.pump(const Duration(milliseconds: 300));
      final render = _renderPour(tester)!;
      expect(render.origin, const Offset(10, 20));
      expect(render.progress, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(find.byKey(_detail), findsOneWidget);

      await tester.pumpWidget(build(false));
      await tester.pump(const Duration(milliseconds: 200));
      expect(_renderPour(tester)!.progress, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(find.byKey(_detail), findsNothing);
    });
  });

  group('back gesture', () {
    Future<GlobalKey<NavigatorState>> pushDetail(
      WidgetTester tester, {
      bool? allowBackGesture,
    }) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          navigatorKey: navigator,
          home: _screen(_home, const Color(0xFFFFFFFF)),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          PourPageRoute<void>(
            allowBackGesture: allowBackGesture,
            builder: (_) => _screen(_detail, const Color(0xFFFF0000)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return navigator;
    }

    testWidgets('drain follows the finger and snaps back open', (tester) async {
      final navigator = await pushDetail(tester);

      final gesture = await tester.startGesture(const Offset(5, 400));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(100, 0));
      await tester.pump();

      expect(navigator.currentState!.userGestureInProgress, isTrue);
      final render = _renderPour(tester)!;
      // 120 px of a 400 px wide page, linear while the finger is down.
      expect(render.progress, closeTo(0.7, 0.02));
      expect(render.pull, isNotNull);
      expect(find.byKey(_home), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(navigator.currentState!.userGestureInProgress, isFalse);
      expect(find.byKey(_detail), findsOneWidget);
      expect(_renderPour(tester)!.progress, 1);
      expect(_renderPour(tester)!.pull, isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('dragging past halfway pops', (tester) async {
      await pushDetail(tester);

      final gesture = await tester.startGesture(const Offset(5, 400));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(260, 0));
      await tester.pump();
      expect(_renderPour(tester)!.progress, closeTo(0.3, 0.02));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.byKey(_detail), findsNothing);
      expect(find.byKey(_home), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('is off on Android unless enabled', (tester) async {
      await pushDetail(tester);
      await tester.dragFrom(const Offset(5, 400), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(_detail), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('can be enabled on Android', (tester) async {
      await pushDetail(tester, allowBackGesture: true);
      await tester.dragFrom(const Offset(5, 400), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(_detail), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('PourPageTransitionsBuilder', () {
    testWidgets('pours from the last tap', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          navigatorKey: navigator,
          home: GestureDetector(
            onTap: () => navigator.currentState!.push(
              _ThemedRoute<void>(
                builder: (_) => _screen(_detail, const Color(0xFFFF0000)),
              ),
            ),
            child: _screen(_home, const Color(0xFFFFFFFF)),
          ),
        ),
      );
      PourTapTracker.ensureInitialized();
      await tester.tapAt(const Offset(123, 456));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final render = _renderPour(tester)!;
      expect(render.origin, const Offset(123, 456));
      expect(render.progress, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(find.byKey(_detail), findsOneWidget);
    });

    testWidgets('supports the back gesture on other routes', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          navigatorKey: navigator,
          home: _screen(_home, const Color(0xFFFFFFFF)),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          _ThemedRoute<void>(
            builder: (_) => _screen(_detail, const Color(0xFFFF0000)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(const Offset(5, 400));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(200, 0));
      await tester.pump();
      expect(_renderPour(tester)!.progress, closeTo(0.45, 0.02));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(_detail), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('PourTapRegion', () {
    testWidgets('reports the tap position', (tester) async {
      Offset? origin;
      await tester.pumpWidget(
        _app(
          home: Center(
            child: SizedBox(
              width: 100,
              height: 100,
              child: PourTapRegion(
                onTap: (o) => origin = o,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.tapAt(const Offset(170, 380));
      expect(origin, const Offset(170, 380));
      expect(PourTapTracker.recentTap, const Offset(170, 380));
    });

    testWidgets('uses the centre for semantic taps', (tester) async {
      final semantics = tester.ensureSemantics();
      Offset? origin;
      await tester.pumpWidget(
        _app(
          home: Center(
            child: SizedBox(
              width: 100,
              height: 100,
              child: PourTapRegion(
                onTap: (o) => origin = o,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      tester.semantics.tap(find.semantics.byAction(SemanticsAction.tap));
      expect(origin, const Offset(200, 400));
      semantics.dispose();
    });

    test('originOf returns null without a render box', () {
      expect(PourTransition.originOf(_FakeContext()), isNull);
    });
  });

  group('rendering', () {
    // Paints a mid-pour box at an offset and checks pixels on both sides of
    // the front, so a flipped or untranslated coordinate would fail.
    Future<ui.Image> capture(
      WidgetTester tester, {
      required bool shader,
    }) async {
      PourShader.debugForceFallback = !shader;
      final boundary = GlobalKey();
      await tester.pumpWidget(
        _app(
          home: Align(
            alignment: Alignment.topLeft,
            child: RepaintBoundary(
              key: boundary,
              child: Padding(
                padding: const EdgeInsets.only(left: 40, top: 100),
                child: SizedBox(
                  width: 200,
                  height: 300,
                  child: PourTransition(
                    animation: const AlwaysStoppedAnimation<double>(0.25),
                    curve: Curves.linear,
                    wobble: 0,
                    // Global: 40 + 20, 100 + 30.
                    origin: const Offset(60, 130),
                    child: _screen(_detail, const Color(0xFFFF0000)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final render = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(boundary),
      );
      return (await tester.runAsync(() => render.toImage()))!;
    }

    Future<Color> pixel(
      WidgetTester tester,
      ui.Image image,
      int x,
      int y,
    ) async {
      final data = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawStraightRgba),
      ))!;
      final i = (y * image.width + x) * 4;
      return Color.fromARGB(
        data.getUint8(i + 3),
        data.getUint8(i),
        data.getUint8(i + 1),
        data.getUint8(i + 2),
      );
    }

    for (final shader in <bool>[true, false]) {
      testWidgets(
        'front is centred on the origin (${shader ? 'shader' : 'fallback'})',
        (tester) async {
          final image = await capture(tester, shader: shader);
          // Front radius at 0.25 is about a quarter of the reach to the far
          // corner (~335 px), so ~85 px around the origin (60, 130).
          const red = Color(0xFFFF0000);
          expect(await pixel(tester, image, 60, 130), red);
          expect(await pixel(tester, image, 60 + 60, 130), red);
          expect(await pixel(tester, image, 60, 130 + 60), red);
          // Outside the front: transparent.
          expect((await pixel(tester, image, 60 + 130, 130)).a, 0);
          expect((await pixel(tester, image, 60, 130 + 130)).a, 0);
          // Mirror of a red point across the box would be clear if the y axis
          // were flipped (box is 300 tall: 130 -> 270).
          expect((await pixel(tester, image, 60, 100 + 270)).a, 0);
          image.dispose();
        },
      );
    }
  });
}

class _ThemedRoute<T> extends PageRoute<T> {
  _ThemedRoute({required this.builder});

  final WidgetBuilder builder;
  static const _theme = PourPageTransitionsBuilder();

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => _theme.transitionDuration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _theme.buildTransitions<T>(
    this,
    context,
    animation,
    secondaryAnimation,
    child,
  );
}

class _FakeContext extends Fake implements BuildContext {
  @override
  RenderObject? findRenderObject() => null;
}
