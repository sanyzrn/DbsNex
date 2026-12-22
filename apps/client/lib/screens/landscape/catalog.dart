import 'package:flutter/widgets.dart';

import '../../platform/nex_preferences.dart';
import 'screen.dart';
import 'strings.dart';

/// Settings only constructs a preview when its route opens.
enum LandscapeScene {
  damavand;

  String title(BuildContext context) => switch (this) {
    damavand => damavandStrings(context, 'title'),
  };

  String keywords(BuildContext context) => [
    for (final key in ['custom', 'weather', 'season', 'wind', 'speed', 'hour'])
      damavandStrings(context, key),
  ].join(' ');

  Widget preview(NexPreferences preferences) => switch (this) {
    damavand => DamavandScreen(preferences: preferences),
  };
}
