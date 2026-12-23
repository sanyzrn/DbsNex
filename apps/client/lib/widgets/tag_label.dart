import 'package:nex_core/nex_core.dart';

import '../l10n/app_localizations.dart';

final _seededPersianTags = <String, ({String id, String fa})>{
  'Idea': (id: stableUuidV5('Idea'), fa: 'ایده'),
  'Work': (id: stableUuidV5('Work'), fa: 'کار'),
  'Shopping': (id: stableUuidV5('Shopping'), fa: 'خرید'),
  'Learning': (id: stableUuidV5('Learning'), fa: 'یادگیری'),
  'Inspiration': (id: stableUuidV5('Inspiration'), fa: 'الهام'),
};

/// Translate only untouched seeded tags; never rename stored user data.
String nexTagLabel(Tag tag, AppLocalizations l10n) {
  if (l10n.localeName != 'fa') return tag.name;
  final seeded = _seededPersianTags[tag.name];
  return seeded != null && seeded.id == tag.id ? seeded.fa : tag.name;
}
