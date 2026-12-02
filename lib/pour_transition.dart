/// A liquid page transition: the next screen pours in from the tap point with
/// a wobbly, viscous edge, and drains back on pop or with an interactive edge
/// swipe.
///
/// Push a [PourPageRoute], use a [PourPage] with the pages API or go_router,
/// set [PourPageTransitionsBuilder] app-wide, or wrap anything with
/// [PourTransition]. [PourTapRegion] reports where the user tapped.
library;

import 'src/pour_route.dart';
import 'src/pour_transition.dart';
import 'src/tap.dart';
import 'src/transitions_builder.dart';

export 'src/back_gesture.dart' show kPourBackGestureWidth;
export 'src/pour_route.dart'
    show PourPage, PourPageRoute, kPourDuration, kPourReverseDuration;
export 'src/pour_shader.dart';
export 'src/render_pour.dart';
export 'src/pour_transition.dart';
export 'src/tap.dart';
export 'src/transitions_builder.dart';
