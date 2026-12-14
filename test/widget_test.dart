import 'package:campus_life/data/reminders.dart';
import 'package:campus_life/data/store.dart';
import 'package:campus_life/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'first-run setup opens the dashboard, and language changes direction',
    (tester) async {
      final store = CampusStore(null, samples(), defaultSettings());
      await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ورود بدون تنظیمات'));
      await tester.pumpAndSettle();
      expect(find.text('کلاس‌های امروز'), findsOneWidget);
      await tester.tap(find.text('دروس'));
      await tester.pumpAndSettle();
      expect(find.text('دروس تحصیلی'), findsOneWidget);
      expect(find.text('ساختمان داده‌ها'), findsWidgets);
      await store.updateSettings({'language': 'en', 'theme': 'dark'});
      await tester.pumpAndSettle();
      expect(find.text('Courses'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'extension, completion, archive and JSON restore keep data linked',
    () async {
      final store = CampusStore(null, samples(), defaultSettings());
      final item = store.byId(12)!;
      final original = item.date();
      await store.put(Item.withData(item, {'done': true}));
      expect(store.byId(12)!.status, 'done');
      expect(store.byId(12)!.date(), original);
      final backup = store.export();
      await store.newSemester('New', DateTime(2026, 12), DateTime(2027, 3));
      expect(store.activities, isEmpty);
      expect(store.coursesFor(1), hasLength(5));
      await store.restore(backup);
      expect(store.activeId, 1);
      expect(store.byId(12)!.status, 'done');
      expect(store.byId(12)!.list('history'), isNotEmpty);
    },
  );
  testWidgets('all five tabs fit on a narrow Android display', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final store = CampusStore(null, samples(), {
      ...defaultSettings(),
      'onboarded': true,
    });
    await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
    await tester.pumpAndSettle();
    for (final label in ['برنامه', 'دروس', 'تقویم', 'پروفایل', 'خانه']) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
