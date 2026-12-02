// The same swatches with go_router.
//
//   flutter run -t lib/main_go_router.dart
//
// Detail pages use PourPage, so they get the back swipe on iOS. The tap
// position travels to the page through `extra`.

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pour_transition/pour_transition.dart';

import 'detail_screen.dart';
import 'swatches.dart';

void main() {
  PourShader.load();
  runApp(const PourGoRouterApp());
}

Swatch _swatchFor(String hex) {
  for (final swatch in Swatch.all) {
    if (swatch.hex.substring(1) == hex) {
      return swatch;
    }
    for (final tint in swatch.tints) {
      if (tint.hex.substring(1) == hex) {
        return tint;
      }
    }
  }
  return Swatch.all.first;
}

final GoRouter _router = GoRouter(
  routes: <RouteBase>[
    GoRoute(
      path: '/',
      builder: (context, state) => const _GridScreen(),
      routes: <RouteBase>[
        GoRoute(
          path: 'colour/:hex',
          pageBuilder: (context, state) {
            final swatch = _swatchFor(state.pathParameters['hex']!);
            return PourPage<void>(
              key: state.pageKey,
              origin: state.extra as Offset?,
              color: swatch.lead,
              child: DetailScreen(
                swatch: swatch,
                onOpenTint: (tint, origin) => context.push(
                  '/colour/${tint.hex.substring(1)}',
                  extra: origin,
                ),
              ),
            );
          },
        ),
        // CustomTransitionPage works too, without the back swipe.
        GoRoute(
          path: 'about',
          pageBuilder: (context, state) => CustomTransitionPage<void>(
            key: state.pageKey,
            transitionDuration: kPourDuration,
            reverseTransitionDuration: kPourReverseDuration,
            transitionsBuilder: PourTransition.transitionsBuilder(
              origin: state.extra as Offset?,
            ),
            child: Scaffold(
              appBar: AppBar(title: const Text('About')),
              body: const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'A CustomTransitionPage using PourTransition.transitionsBuilder.',
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  ],
);

class PourGoRouterApp extends StatelessWidget {
  const PourGoRouterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Pour with go_router',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E86AB)),
        scaffoldBackgroundColor: const Color(0xFFF7F5F0),
      ),
      routerConfig: _router,
    );
  }
}

class _GridScreen extends StatelessWidget {
  const _GridScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pour · go_router'),
        backgroundColor: Colors.transparent,
        actions: <Widget>[
          Builder(
            builder: (context) => IconButton(
              tooltip: 'About',
              icon: const Icon(Icons.info_outline),
              onPressed: () => context.push(
                '/about',
                extra: PourTransition.originOf(context),
              ),
            ),
          ),
        ],
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 200,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
        ),
        itemCount: Swatch.all.length,
        itemBuilder: (context, index) {
          final swatch = Swatch.all[index];
          return SwatchTile(
            swatch: swatch,
            onTap: (origin) => context.push(
              '/colour/${swatch.hex.substring(1)}',
              extra: origin,
            ),
          );
        },
      ),
    );
  }
}
