import 'package:flutter/widgets.dart';

import 'screen.dart';
import 'strings.dart';

/// Settings only constructs a preview when its route opens.
enum LandscapeScene {
  damavand;

  String title(BuildContext context) => switch (this) {
    damavand => damavandStrings(context, 'title'),
  };

  Widget preview(BuildContext context) => switch (this) {
    damavand => const DamavandScreen(),
  };
}
