import 'package:flutter/widgets.dart';

import '../platform/nex_preferences.dart';
import 'assets/module.dart';
import 'beauty_services/module.dart';
import 'orders_projects/module.dart';
import 'converter/module.dart';
import 'cheques/module.dart';
import 'cycle_module.dart';
import 'damavand/module.dart';
import 'expenses/module.dart';
import 'family_fund/module.dart';
import 'gold/module.dart';
import 'habits/module.dart';
import 'home_care/module.dart';
import 'installments/module.dart';
import 'lent_borrowed/module.dart';
import 'maintenance/module.dart';
import 'my_library/module.dart';
import 'my_library/my_library_home.dart';
import 'medicine/module.dart';
import 'module_notebooks_shelf.dart';
import 'nex_module.dart';
import 'notebooks/module.dart';
import 'notebooks/notebook_catalog.dart';
import 'nex_module_store.dart';
import 'occasions/module.dart';
import 'parking/module.dart';
import 'personal_journals/module.dart';
import 'personal_journals/journals_home.dart';
import 'pause_module.dart';
import 'price_lens/module.dart';
import 'prompt_studio/module.dart';
import 'smoke_free/module.dart';
import 'security_tools/module.dart';
import 'sessions_learning/module.dart';
import 'warranty/module.dart';
import 'words/module.dart';

export 'nex_module.dart';

/// Every module Nex ships, in the order the Modules page lists them. Adding
/// one here is what puts its card on that page — see `docs/17-modules.md`.
const List<NexModule> nexModules = [
  CycleModule(),
  PauseModule(),
  HabitsModule(),
  PriceLensModule(),
  LentBorrowedModule(),
  FamilyFundModule(),
  ExpensesModule(),
  InstallmentsModule(),
  GoldModule(),
  AssetsModule(),
  WordsModule(),
  ParkingModule(),
  MedicineModule(),
  WarrantyModule(),
  MaintenanceModule(),
  SmokeFreeModule(),
  OccasionsModule(),
  ConverterModule(),
  PromptStudioModule(),
  SecurityToolsModule(),
  ChequeManagerModule(),
  NotebooksModule(catalog: nexNotebookCatalog),
  BeautyServicesModule(),
  OrdersProjectsModule(),
  SessionsLearningModule(),
  HomeCareModule(),
  PersonalJournalsModule(),
  MyLibraryModule(),
  DamavandModule(),
];

/// The modules that are part of the app right now.
/// [modules] in the order this person arranged them (2.8.3); one they have
/// not placed keeps the app's own order, after the ones they have.
List<NexModule> nexModulesInOrder(
  Iterable<NexModule> modules,
  NexPreferences preferences,
) {
  final order = preferences.moduleOrder;
  final list = modules.toList();
  int place(NexModule m) {
    final at = order.indexOf(m.id);
    return at < 0 ? order.length + nexModules.indexOf(m) : at;
  }

  return list..sort((a, b) => place(a).compareTo(place(b)));
}

List<NexModule> nexModulesOn(NexPreferences preferences) => [
  for (final module in nexModules)
    if (module.available && module.isOn(preferences)) module,
];

/// The same modules by id — one lookup where a walk of the whole list used
/// to run on every module write, in the reminder gate.
final Map<String, NexModule> nexModulesById = {
  for (final module in nexModules) module.id: module,
};

/// Whether [id] names a module that is part of the app right now: available
/// in this release and added by the person. The one gate every reach of a
/// module asks — Tools tiles, reminder scheduling, pinned summaries, the
/// brief — so "available and on" is spelled once instead of re-derived in
/// each of them.
bool nexModuleActive(String id, NexPreferences preferences) {
  final module = nexModulesById[id];
  return module != null && module.available && module.isOn(preferences);
}

/// Reuse the family definitions and specialist screens without cross-module
/// dependencies inside the notebooks module.
const nexNotebookCatalog = NotebookCatalog([
  NotebookCatalogFamily(
    shelf: OrdersProjectsModule(),
    en: 'Orders & Projects',
    fa: 'سفارش‌ها و کارها',
    taglineEn: 'Tailoring, repairs, commissions and deliveries',
    taglineFa: 'خیاطی، تعمیرات، سفارش‌ها و تحویل کار',
  ),
  NotebookCatalogFamily(
    shelf: PersonalJournalsModule(),
    home: _journalsHome,
    en: 'Personal Journals',
    fa: 'ژورنال‌های شخصی',
    taglineEn: 'Daily reflection, gratitude, mood and travel',
    taglineFa: 'روزنگار، شکرگزاری، حال روز و سفرنامه',
  ),
  NotebookCatalogFamily(
    shelf: BeautyServicesModule(),
    en: 'Beauty & Services',
    fa: 'آرایشی و زیبایی',
    taglineEn: 'Clients, formulas, appointments and before/after',
    taglineFa: 'مشتری‌ها، فرمول‌ها، نوبت‌ها و قبل و بعد',
  ),
  NotebookCatalogFamily(
    shelf: SessionsLearningModule(),
    en: 'Sessions & Learning',
    fa: 'جلسات و آموزش',
    taglineEn: 'Tutoring, coaching, classes and session packs',
    taglineFa: 'تدریس، کوچینگ، کلاس‌ها و بسته‌های جلسات',
  ),
  NotebookCatalogFamily(
    shelf: HomeCareModule(),
    en: 'Home & Care',
    fa: 'خانه و نگهداری',
    taglineEn: 'Plants, pets, vehicles, appliances and home care',
    taglineFa: 'گیاهان، حیوانات، خودرو، لوازم و نگهداری خانه',
  ),
  NotebookCatalogFamily(
    shelf: MyLibraryModule(),
    home: _libraryHome,
    en: 'My Library',
    fa: 'کتابخانه من',
    taglineEn: 'Books, reading progress and saved quotes',
    taglineFa: 'کتاب‌ها، پیشرفت مطالعه و جمله‌های ماندگار',
  ),
]);

Widget _journalsHome(NotebookShelfModule module, NexModuleStore store) =>
    JournalsHome(module: module, store: store);

Widget _libraryHome(NotebookShelfModule module, NexModuleStore store) =>
    MyLibraryHome(module: module, store: store);
