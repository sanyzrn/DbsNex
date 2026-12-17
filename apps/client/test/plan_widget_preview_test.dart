import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'the Plan widget picker shows a sample agenda, not the live empty state',
    () {
      const res = 'android/app/src/main/res';
      final info = File('$res/xml/plan_widget_info.xml').readAsStringSync();
      expect(
        info,
        contains('android:previewLayout="@layout/widget_plan_preview"'),
      );
      expect(info, contains('android:initialLayout="@layout/widget_plan"'));

      final preview = File('$res/layout/widget_plan_preview.xml');
      expect(preview.existsSync(), isTrue);
      final layout = preview.readAsStringSync();
      expect(layout, isNot(contains('widget_plan_refresh')));
      for (final key in [
        'widget_plan_label',
        'widget_preview_plan_date',
        'widget_preview_plan_time1',
        'widget_preview_plan1',
        'widget_preview_plan_time2',
        'widget_preview_plan2',
        'widget_plan_reminder',
        'widget_plan_scheduled',
      ]) {
        expect(layout, contains('@string/$key'), reason: key);
        expect(
          File('$res/values/strings.xml').readAsStringSync(),
          contains('name="$key"'),
          reason: 'en $key',
        );
        expect(
          File('$res/values-fa/strings.xml').readAsStringSync(),
          contains('name="$key"'),
          reason: 'fa $key',
        );
      }
    },
  );
}
