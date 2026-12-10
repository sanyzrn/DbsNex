import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

const _noun = NotebookNoun(
  one: (en: 'note', fa: 'یادداشت'),
  fresh: (en: 'New note', fa: 'یادداشت تازه'),
  editing: (en: 'Edit note', fa: 'ویرایش یادداشت'),
  create: (en: 'Save new note', fa: 'ثبت یادداشت تازه'),
  update: (en: 'Update note', fa: 'به‌روزرسانی یادداشت'),
  none: (en: 'No notes to show', fa: 'یادداشتی برای نمایش نیست'),
  count: (en: 'notes', fa: 'یادداشت'),
);

const _nounRecipe = NotebookNoun(
  one: (en: 'recipe', fa: 'دستور'),
  fresh: (en: 'New recipe', fa: 'دستور تازه'),
  editing: (en: 'Edit recipe', fa: 'ویرایش دستور'),
  create: (en: 'Save new recipe', fa: 'ثبت دستور تازه'),
  update: (en: 'Update recipe', fa: 'به‌روزرسانی دستور'),
  none: (en: 'No recipes to show', fa: 'دستوری برای نمایش نیست'),
  count: (en: 'recipes', fa: 'دستور'),
);

const _nounPlan = NotebookNoun(
  one: (en: 'plan', fa: 'برنامه'),
  fresh: (en: 'New plan', fa: 'برنامهٔ تازه'),
  editing: (en: 'Edit plan', fa: 'ویرایش برنامه'),
  create: (en: 'Save new plan', fa: 'ثبت برنامهٔ تازه'),
  update: (en: 'Update plan', fa: 'به‌روزرسانی برنامه'),
  none: (en: 'No plans to show', fa: 'برنامه‌ای برای نمایش نیست'),
  count: (en: 'plans', fa: 'برنامه'),
);

const _nounPlant = NotebookNoun(
  one: (en: 'plant', fa: 'گیاه'),
  fresh: (en: 'New plant', fa: 'گیاه تازه'),
  editing: (en: 'Edit plant', fa: 'ویرایش گیاه'),
  create: (en: 'Save new plant', fa: 'ثبت گیاه تازه'),
  update: (en: 'Update plant', fa: 'به‌روزرسانی گیاه'),
  none: (en: 'No plants to show', fa: 'گیاهی برای نمایش نیست'),
  count: (en: 'plants', fa: 'گیاه'),
);

const homeCareTemplates = <NotebookTemplate>[
  NotebookTemplate(
    15,
    'cooking',
    'Cooking planner',
    'پلنر آشپزی',
    icon: Icons.restaurant_menu_outlined,
    titleKey: 'recipe',
    dateKey: 'mealDay',
    noun: _nounRecipe,
    fields: [
      NotebookField('recipe', 'Recipe name', 'نام دستور', required: true),
      NotebookField(
        'servings',
        'Servings',
        'تعداد نفر',
        input: NotebookInput.count,
      ),
      NotebookField(
        'ingredients',
        'Ingredients and shopping',
        'مواد و خرید',
        input: NotebookInput.rows,
        featured: true,
        columns: [
          NotebookField('ingredient', 'Ingredient', 'ماده', required: true),
          NotebookField('quantity', 'Quantity and unit', 'مقدار و واحد'),
          NotebookField(
            'bought',
            'Bought',
            'خریداری شد',
            input: NotebookInput.checks,
            options: [NotebookOption('yes', 'Bought', 'خریداری شد')],
          ),
        ],
      ),
      NotebookField(
        'steps',
        'Method',
        'مراحل پخت',
        input: NotebookInput.notes,
        featured: true,
      ),
      NotebookField(
        'prep',
        'Preparation minutes',
        'زمان آماده‌سازی به دقیقه',
        input: NotebookInput.count,
      ),
      NotebookField(
        'cook',
        'Cooking minutes',
        'زمان پخت به دقیقه',
        input: NotebookInput.count,
      ),
      NotebookField(
        'mealDay',
        'Planned meal date',
        'تاریخ در برنامهٔ غذا',
        input: NotebookInput.date,
      ),
      NotebookField(
        'substitutions',
        'Substitutions',
        'جایگزین‌ها',
        input: NotebookInput.notes,
      ),
      NotebookField(
        'result',
        'Result and changes to keep',
        'نتیجه و تغییرهای موفق',
        input: NotebookInput.notes,
      ),
    ],
  ),
  NotebookTemplate(
    16,
    'child_care',
    'Child care log',
    'پلنر کودک',
    icon: Icons.child_care,
    titleKey: 'date',
    dateKey: 'date',
    noun: _noun,
    fields: [
      NotebookField(
        'date',
        'Date',
        'تاریخ',
        input: NotebookInput.date,
        required: true,
      ),
      NotebookField('nickname', 'Nickname', 'نام مستعار', featured: true),
      NotebookField(
        'routine',
        'Sleep and meals',
        'خواب و وعده‌ها',
        input: NotebookInput.rows,
        featured: true,
        columns: [
          NotebookField(
            'type',
            'Activity',
            'نوع',
            input: NotebookInput.choice,
            required: true,
            options: [
              NotebookOption('sleep', 'Sleep', 'خواب'),
              NotebookOption('meal', 'Meal', 'وعده'),
            ],
          ),
          NotebookField('time', 'Time', 'ساعت', input: NotebookInput.time),
          NotebookField(
            'notes',
            'Notes',
            'یادداشت',
            input: NotebookInput.notes,
          ),
        ],
      ),
      NotebookField(
        'activities',
        'Activities',
        'فعالیت‌ها',
        input: NotebookInput.notes,
      ),
      NotebookField('mood', 'Mood', 'حال‌وهوای روز'),
      NotebookField(
        'supplies',
        'Supplies',
        'وسایل لازم',
        input: NotebookInput.notes,
      ),
      NotebookField(
        'handoff',
        'Note for caregiver',
        'نکته برای مراقب',
        input: NotebookInput.notes,
      ),
      NotebookField(
        'milestone',
        'Event or milestone',
        'رویداد یا نقطهٔ عطف',
        input: NotebookInput.notes,
      ),
    ],
  ),
  NotebookTemplate(
    18,
    'housekeeping',
    'Housekeeping planner',
    'پلنر خانه‌داری',
    icon: Icons.cleaning_services_outlined,
    titleKey: 'area',
    dateKey: 'week',
    noun: _nounPlan,
    fields: [
      NotebookField('area', 'Room or area', 'اتاق یا ناحیه', required: true),
      NotebookField(
        'week',
        'Week of',
        'تاریخ شروع هفته',
        input: NotebookInput.date,
        featured: true,
      ),
      NotebookField(
        'tasks',
        'Household checklist',
        'چک‌لیست خانه',
        input: NotebookInput.rows,
        featured: true,
        columns: [
          NotebookField('task', 'Task', 'کار', required: true),
          NotebookField('repeat', 'Frequency', 'تناوب'),
          NotebookField(
            'target',
            'Target day',
            'روز هدف',
            input: NotebookInput.date,
          ),
          NotebookField(
            'person',
            'Assigned to',
            'مسئول',
            input: NotebookInput.person,
          ),
          NotebookField(
            'last',
            'Last completed',
            'آخرین بار انجام',
            input: NotebookInput.date,
          ),
          NotebookField(
            'done',
            'Completed',
            'انجام شده',
            input: NotebookInput.checks,
            options: [NotebookOption('done', 'Done', 'انجام شد')],
          ),
        ],
      ),
    ],
  ),
  NotebookTemplate(
    27,
    'plants',
    'Plant care log',
    'دفتر نگهداری گل و گیاه',
    icon: Icons.local_florist_outlined,
    titleKey: 'plant',
    dateKey: 'nextDate',
    noun: _nounPlant,
    fields: [
      NotebookField(
        'plant',
        'Plant or pot name',
        'نام گیاه یا گلدان',
        required: true,
      ),
      NotebookField('location', 'Location', 'محل', featured: true),
      NotebookField(
        'acquired',
        'Acquisition date',
        'تاریخ تهیه',
        input: NotebookInput.date,
      ),
      // The cycle a plant's care runs on: every N days, weeks, months or
      // years. The row's own tick completes a cycle — logging the day into
      // the history below and scheduling the next one from today.
      NotebookField(
        'everyCount',
        'Repeat every',
        'تکرار هر',
        input: NotebookInput.count,
      ),
      NotebookField(
        'everyUnit',
        'Repeat unit',
        'واحد تکرار',
        input: NotebookInput.choice,
        options: [
          NotebookOption('day', 'Days', 'روز'),
          NotebookOption('week', 'Weeks', 'هفته'),
          NotebookOption('month', 'Months', 'ماه'),
          NotebookOption('year', 'Years', 'سال'),
        ],
      ),
      // Where it was bought or who to call about it: a shop, a service,
      // a number kept where the plant itself is.
      NotebookField(
        'contact',
        'Shop or service reference',
        'مرجع فروشگاه یا خدمات',
        input: NotebookInput.reference,
      ),
      NotebookField(
        'history',
        'Care and observations',
        'سابقهٔ مراقبت و مشاهده',
        input: NotebookInput.rows,
        featured: true,
        columns: [
          NotebookField(
            'date',
            'Date',
            'تاریخ',
            input: NotebookInput.date,
            required: true,
          ),
          NotebookField(
            'action',
            'Care action',
            'اقدام مراقبت',
            input: NotebookInput.choice,
            options: [
              NotebookOption('water', 'Watering', 'آبیاری'),
              NotebookOption('fertilize', 'Fertilizing', 'کوددهی'),
              NotebookOption('repot', 'Repotting', 'تعویض گلدان'),
            ],
          ),
          NotebookField(
            'observation',
            'Observation',
            'مشاهده',
            input: NotebookInput.notes,
          ),
        ],
      ),
      NotebookField(
        'nextAction',
        'Next action',
        'اقدام بعدی',
        input: NotebookInput.notes,
      ),
      NotebookField(
        'nextDate',
        'Next care date',
        'تاریخ مراقبت بعدی',
        input: NotebookInput.date,
        due: true,
      ),
    ],
  ),
];
