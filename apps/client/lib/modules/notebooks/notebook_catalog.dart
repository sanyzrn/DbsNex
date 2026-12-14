import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

/// One notebook family in the shared 36-template catalogue.
class NotebookCatalogFamily {
  const NotebookCatalogFamily({
    required this.shelf,
    required this.en,
    required this.fa,
    required this.taglineEn,
    required this.taglineFa,
    this.home,
  });

  final NotebookShelfModule shelf;
  final Widget Function(NotebookShelfModule, NexModuleStore)? home;

  String get id => shelf.id;
  IconData get icon => shelf.icon;
  NexHue get hue => shelf.hue;
  final String en;
  final String fa;
  final String taglineEn;
  final String taglineFa;
  List<NotebookTemplate> get templates => shelf.templates;
  bool get sharedClients => shelf.sharedClients;

  String label(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'fa' ? fa : en;

  String labelFor(AppLocalizations l10n) =>
      l10n.localeName.startsWith('fa') ? fa : en;

  String tagline(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'fa'
      ? taglineFa
      : taglineEn;
}

/// One built-in template together with its owning family metadata.
class NotebookCatalogEntry {
  const NotebookCatalogEntry({required this.family, required this.template});

  final NotebookCatalogFamily family;
  final NotebookTemplate template;

  String get familyId => family.id;
  String get templateKey => template.key;

  /// The catalogue lists all templates while we validate independent storage
  /// with the tailoring and five-minute journal pilot.
  bool get canCreateBook =>
      (familyId == 'orders_projects' && templateKey == 'tailoring') ||
      (familyId == 'personal_journals' && templateKey == 'five_minutes');

  String label(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'fa'
      ? template.fa
      : template.en;

  String labelFor(AppLocalizations l10n) =>
      l10n.localeName.startsWith('fa') ? template.fa : template.en;
}

/// The notebook families are wired here by the app composition root.
class NotebookCatalog {
  const NotebookCatalog(this.families);
  final List<NotebookCatalogFamily> families;

  Iterable<NotebookCatalogEntry> get templates sync* {
    for (final family in families) {
      for (final template in family.templates) {
        yield NotebookCatalogEntry(family: family, template: template);
      }
    }
  }

  NotebookCatalogFamily? familyById(String familyId) {
    for (final family in families) {
      if (family.id == familyId) return family;
    }
    return null;
  }

  NotebookCatalogEntry? entryFor(String familyId, String templateKey) {
    final family = familyById(familyId);
    if (family == null) return null;
    for (final template in family.templates) {
      if (template.key == templateKey) {
        return NotebookCatalogEntry(family: family, template: template);
      }
    }
    return null;
  }
}
