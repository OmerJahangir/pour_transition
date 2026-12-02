import 'package:material_ui/material_ui.dart';
import 'package:pour_transition/pour_transition.dart';

/// A named colour.
class Swatch {
  const Swatch(this.name, this.color, [this.label]);

  final String name;
  final Color color;

  /// Short text for tiles. Defaults to [name].
  final String? label;

  /// Hex code without alpha, for example `#E4572E`.
  String get hex =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// Text colour that reads on [color].
  Color get ink => color.computeLuminance() > 0.45
      ? const Color(0xFF1B1B1F)
      : const Color(0xFFFFFFFF);

  /// A deeper shade that leads the pour front.
  Color get lead => Color.lerp(color, const Color(0xFF000000), 0.28)!;

  /// Lighter and darker variations, for nested pours.
  List<Swatch> get tints => <Swatch>[
    for (final (i, t) in <double>[-0.45, -0.25, 0.2, 0.4].indexed)
      Swatch(
        '$name ${_tintNames[i]}',
        t < 0
            ? Color.lerp(color, const Color(0xFFFFFFFF), -t)!
            : Color.lerp(color, const Color(0xFF000000), t)!,
        _tintNames[i],
      ),
  ];

  static const List<String> _tintNames = <String>[
    'mist',
    'light',
    'deep',
    'ink',
  ];

  static const List<Swatch> all = <Swatch>[
    Swatch('Paprika', Color(0xFFE4572E)),
    Swatch('Marigold', Color(0xFFF3A712)),
    Swatch('Lemon', Color(0xFFF6E27F)),
    Swatch('Pistachio', Color(0xFF9BC53D)),
    Swatch('Jade', Color(0xFF1B998B)),
    Swatch('Lagoon', Color(0xFF2E86AB)),
    Swatch('Indigo', Color(0xFF3D348B)),
    Swatch('Iris', Color(0xFF7768AE)),
    Swatch('Orchid', Color(0xFFC86FC9)),
    Swatch('Rose', Color(0xFFF7A1C4)),
    Swatch('Cocoa', Color(0xFF6B4E3D)),
    Swatch('Slate', Color(0xFF3A4750)),
  ];
}

/// A tappable colour tile that reports where it was tapped.
class SwatchTile extends StatelessWidget {
  const SwatchTile({super.key, required this.swatch, required this.onTap});

  final Swatch swatch;
  final PourTapCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${swatch.name}, ${swatch.hex}',
      excludeSemantics: true,
      child: PourTapRegion(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: swatch.color,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Text(
                swatch.label ?? swatch.name,
                style: TextStyle(
                  color: swatch.ink,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
