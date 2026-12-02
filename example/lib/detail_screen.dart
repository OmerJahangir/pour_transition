import 'package:material_ui/material_ui.dart';
import 'package:pour_transition/pour_transition.dart';

import 'swatches.dart';

/// A full-screen colour with its details and tints that pour in turn.
class DetailScreen extends StatelessWidget {
  const DetailScreen({
    super.key,
    required this.swatch,
    this.leadWithTint = true,
    this.onOpenTint,
  });

  final Swatch swatch;
  final bool leadWithTint;

  /// Opens a tint. Defaults to pushing a [PourPageRoute].
  final void Function(Swatch tint, Offset origin)? onOpenTint;

  @override
  Widget build(BuildContext context) {
    final ink = swatch.ink;
    final r = (swatch.color.r * 255).round();
    final g = (swatch.color.g * 255).round();
    final b = (swatch.color.b * 255).round();
    return Scaffold(
      backgroundColor: swatch.color,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                swatch.name,
                style: TextStyle(
                  color: ink,
                  fontSize: 44,
                  fontWeight: FontWeight.w700,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${swatch.hex}   ·   rgb($r, $g, $b)',
                style: TextStyle(
                  color: ink.withValues(alpha: 0.8),
                  fontSize: 16,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              Text(
                'Tints',
                style: TextStyle(
                  color: ink.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 96,
                child: Row(
                  children: <Widget>[
                    for (final tint in swatch.tints) ...<Widget>[
                      Expanded(
                        child: SwatchTile(
                          swatch: tint,
                          onTap: (origin) => _open(context, tint, origin),
                        ),
                      ),
                      if (tint != swatch.tints.last) const SizedBox(width: 10),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, Swatch tint, Offset origin) {
    final open = onOpenTint;
    if (open != null) {
      open(tint, origin);
      return;
    }
    Navigator.of(context).push(
      PourPageRoute<void>(
        origin: origin,
        color: leadWithTint ? tint.lead : null,
        builder: (_) => DetailScreen(swatch: tint, leadWithTint: leadWithTint),
      ),
    );
  }
}
