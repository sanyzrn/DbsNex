import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_model.dart';
import 'habit_visuals.dart';
import 'habits_strings.dart';

/// A ready idea to start a habit from (2.4.0). It only fills the editor;
/// every field stays the person's to change. Names and units come from the
/// module's strings (`tpl_<id>`, `tplUnit_<id>`), in the reader's language.
class HabitTemplate {
  const HabitTemplate({
    required this.id,
    required this.icon,
    required this.hue,
    this.plan = HabitPlan.daily,
    this.goal = 1,
    this.target = 3,
    this.every = 2,
    this.days = const {},
  });

  final String id;
  final String icon;
  final int hue;
  final HabitPlan plan;
  final int goal;
  final int target;
  final int every;
  final Set<int> days;

  bool get counted => goal > 1;
}

/// The ideas, in the order the editor shows them.
///
/// The first three are the everyday shape of an Iranian week — the five
/// daily prayers, a few pages of the Quran, a weekly charity — and the rest
/// are the small physical, learning and screen habits people already keep.
const habitTemplates = <HabitTemplate>[
  HabitTemplate(id: 'prayer', icon: 'prayer', hue: 4, goal: 5),
  HabitTemplate(id: 'quran', icon: 'quran', hue: 1, goal: 3),
  HabitTemplate(
    id: 'charity',
    icon: 'charity',
    hue: 3,
    plan: HabitPlan.weekly,
    target: 1,
  ),
  HabitTemplate(id: 'water', icon: 'water', hue: 5, goal: 8),
  HabitTemplate(id: 'read', icon: 'book', hue: 1, goal: 20),
  HabitTemplate(id: 'walk', icon: 'walk', hue: 4),
  HabitTemplate(
    id: 'workout',
    icon: 'gym',
    hue: 2,
    plan: HabitPlan.weekly,
    target: 3,
  ),
  HabitTemplate(id: 'stretch', icon: 'stretch', hue: 0),
  HabitTemplate(id: 'language', icon: 'language', hue: 6, goal: 15),
  HabitTemplate(id: 'sleep', icon: 'sleep', hue: 1),
  HabitTemplate(id: 'screen', icon: 'screen', hue: 7),
  HabitTemplate(
    id: 'tidy',
    icon: 'tidy',
    hue: 3,
    plan: HabitPlan.every,
    every: 3,
  ),
  HabitTemplate(id: 'journal', icon: 'write', hue: 2),
];

class HabitTemplatePicker extends StatelessWidget {
  const HabitTemplatePicker({super.key, required this.onSelected});

  final ValueChanged<HabitTemplate> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40 + (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0, 60),
    child: ListView(
      key: const ValueKey('habit-templates'),
      scrollDirection: Axis.horizontal,
      children: [
        for (final template in habitTemplates)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: NexSpacing.sm),
            child: ActionChip(
              key: ValueKey('habit-template-${template.id}'),
              avatar: Icon(
                habitIcons[template.icon],
                size: 18,
                color: habitHues[template.hue].base,
              ),
              label: Text(habitsStrings(context, 'tpl_${template.id}')),
              onPressed: () => onSelected(template),
            ),
          ),
      ],
    ),
  );
}
