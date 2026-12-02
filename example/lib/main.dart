import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pour_transition/pour_transition.dart';

import 'detail_screen.dart';
import 'swatches.dart';

/// Slows every animation down, for recording screenshots mid-pour:
/// `flutter run --dart-define=SLOW_MOTION=8`.
const int _slowMotion = int.fromEnvironment('SLOW_MOTION', defaultValue: 1);

void main() {
  timeDilation = _slowMotion.toDouble();
  // Load the shader and start tracking taps before the first frame, so the
  // first pour already uses both.
  PourShader.load();
  PourTapTracker.ensureInitialized();
  runApp(const PourExampleApp());
}

class PourExampleApp extends StatefulWidget {
  const PourExampleApp({super.key});

  @override
  State<PourExampleApp> createState() => _PourExampleAppState();
}

class _PourExampleAppState extends State<PourExampleApp> {
  bool _reduceMotion = false;
  bool _leadWithTint = true;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pour transition',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E86AB)),
        scaffoldBackgroundColor: const Color(0xFFF7F5F0),
        // Every MaterialPageRoute in the app pours too.
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: <TargetPlatform, PageTransitionsBuilder>{
            TargetPlatform.android: PourPageTransitionsBuilder(),
            TargetPlatform.iOS: PourPageTransitionsBuilder(),
          },
        ),
      ),
      // Simulates the system "reduce motion" setting for this app only.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations:
              _reduceMotion || MediaQuery.disableAnimationsOf(context),
        ),
        child: child!,
      ),
      home: SwatchGridScreen(
        reduceMotion: _reduceMotion,
        leadWithTint: _leadWithTint,
        onReduceMotion: (value) => setState(() => _reduceMotion = value),
        onLeadWithTint: (value) => setState(() => _leadWithTint = value),
      ),
    );
  }
}

class SwatchGridScreen extends StatelessWidget {
  const SwatchGridScreen({
    super.key,
    required this.reduceMotion,
    required this.leadWithTint,
    required this.onReduceMotion,
    required this.onLeadWithTint,
  });

  final bool reduceMotion;
  final bool leadWithTint;
  final ValueChanged<bool> onReduceMotion;
  final ValueChanged<bool> onLeadWithTint;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pour'),
        backgroundColor: Colors.transparent,
        actions: <Widget>[
          IconButton(
            tooltip: 'About',
            icon: const Icon(Icons.info_outline),
            // A plain MaterialPageRoute: it pours because of the theme.
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  FilterChip(
                    label: const Text('Lead with a tint'),
                    selected: leadWithTint,
                    onSelected: onLeadWithTint,
                  ),
                  FilterChip(
                    label: const Text('Reduce motion'),
                    selected: reduceMotion,
                    onSelected: onReduceMotion,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 200,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1,
                ),
                itemCount: Swatch.all.length,
                itemBuilder: (context, index) {
                  final swatch = Swatch.all[index];
                  return SwatchTile(
                    swatch: swatch,
                    onTap: (origin) => Navigator.of(context).push(
                      PourPageRoute<void>(
                        origin: origin,
                        color: leadWithTint ? swatch.lead : null,
                        builder: (_) => DetailScreen(
                          swatch: swatch,
                          leadWithTint: leadWithTint,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: <Widget>[
          Text('pour_transition', style: text.headlineSmall),
          const SizedBox(height: 12),
          Text(
            'This screen is a plain MaterialPageRoute. It pours in from the '
            'button you tapped because the app sets PourPageTransitionsBuilder '
            'in its PageTransitionsTheme.\n\n'
            'Swatches use PourPageRoute with the exact tap position and a '
            'deeper shade leading the front. On iOS, swipe from the left '
            'edge to drain a screen back.\n\n'
            'Turn on "Reduce motion" (or the system setting) to get a plain '
            'fade instead.',
            style: text.bodyLarge,
          ),
        ],
      ),
    );
  }
}
