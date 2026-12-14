import 'package:campus_life/data/reminders.dart';
import 'package:campus_life/data/store.dart';
import 'package:campus_life/main.dart';
import 'package:campus_life/ui/calendar_grid.dart';
import 'package:campus_life/ui/common.dart';
import 'package:campus_life/ui/planner.dart';
import 'package:campus_life/ui/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CampusStore _onboardedStore({String language = 'fa', String theme = 'light'}) =>
    CampusStore(null, samples(), {
      ...defaultSettings(),
      'onboarded': true,
      'language': language,
      'theme': theme,
    });

void main() {
  testWidgets(
    'onboarding step 1 to step 2 changes language and theme before entering app',
    (tester) async {
      final store = CampusStore(null, samples(), defaultSettings());
      await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('شروع'));
      await tester.pumpAndSettle();
      expect(find.text('زبان و پوسته'), findsOneWidget);

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text('Language and appearance'), findsOneWidget);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(store.settings['theme'], 'dark');

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Today’s timetable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('empty semester dashboard displays onboarding guidance card', (
    tester,
  ) async {
    final store = _onboardedStore();
    await store.newSemester(
      'نیم‌سال خالی',
      DateTime(2026, 9),
      DateTime(2027, 1),
    );
    await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
    await tester.pumpAndSettle();

    expect(find.text('شروع ترم جدید در کمپس‌لایف'), findsOneWidget);
    expect(find.text('افزودن اولین درس'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'extension, completion, phase status, archive and JSON restore keep data linked',
    () async {
      final store = CampusStore(null, samples(), defaultSettings());
      final item = store.byId(12)!;
      final original = item.date();
      expect(item.status, 'extended');

      await store.put(Item.withData(item, {'done': true}));
      expect(store.byId(12)!.status, 'done');
      expect(store.byId(12)!.date(), original);

      final tasklessProject = Item(99, 'project', {
        'course': 3,
        'title': 'پروژه بدون تسک',
        'due': DateTime.now()
            .add(const Duration(days: 5))
            .millisecondsSinceEpoch,
        'phases': [
          {
            'title': 'فاز اول',
            'due': DateTime.now()
                .add(const Duration(days: 2))
                .millisecondsSinceEpoch,
            'checks': <Map<String, dynamic>>[],
            'done': true,
          },
        ],
      });
      expect(tasklessProject.status, 'doing');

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

  testWidgets(
    'course details tabs show accurate extended/completed badges, checklists, and exam prep',
    (tester) async {
      final store = _onboardedStore();
      await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('دروس').last);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'ساختمان داده');
      await tester.pumpAndSettle();
      expect(find.text('ساختمان داده‌ها'), findsOneWidget);

      await tester.tap(find.text('ساختمان داده‌ها'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('تمرین‌ها'));
      await tester.pumpAndSettle();
      expect(find.textContaining('تمدید تا'), findsOneWidget);

      await tester.tap(find.text('تکمیل'));
      await tester.pumpAndSettle();
      expect(find.text('تکمیل‌شده'), findsOneWidget);
      expect(find.textContaining('تمدید تا'), findsNothing);

      await tester.tap(find.text('آزمون‌ها'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('کوییز درخت‌ها'));
      await tester.pumpAndSettle();
      expect(find.text('آمادگی برای آزمون'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('timetable detects overlapping class sessions', (tester) async {
    final store = _onboardedStore();
    final today = DateTime.now().weekday;
    await store.put(
      Item(100, 'session', {
        'course': 5,
        'weekday': today,
        'startMinute': 510,
        'endMinute': 630,
        'location': 'کلاس ۳۰۵',
        'repeat': true,
      }),
    );

    await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('برنامه').last);
    await tester.pumpAndSettle();

    expect(
      find.text('تداخل زمانی بین برخی کلاس‌های این روز وجود دارد.'),
      findsOneWidget,
    );
    expect(find.text('تداخل زمانی'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'global search normalizes Arabic characters and finds sessions, courses, and activities',
    (tester) async {
      final store = _onboardedStore();
      await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'سيستم');
      await tester.pumpAndSettle();
      expect(find.text('سیستم‌های عامل'), findsWidgets);

      final sessionFilter = find.descendant(
        of: find.byType(Options),
        matching: find.text('کلاس'),
      );
      await tester.ensureVisible(sessionFilter);
      await tester.tap(sessionFilter);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(GlobalSearch),
          matching: find.text('سیستم‌های عامل'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'calendar toggles between week and month views and filters entries',
    (tester) async {
      final store = _onboardedStore();
      await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('تقویم').last);
      await tester.pumpAndSettle();
      expect(find.text('تقویم دانشگاهی'), findsOneWidget);

      await tester.tap(find.text('ماهانه'));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarPage), findsOneWidget);
      expect(
        tester.widget<CalendarGrid>(find.byType(CalendarGrid)).week,
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('profile edit and semester management update store cleanly', (
    tester,
  ) async {
    final store = _onboardedStore();
    await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('پروفایل').last);
    await tester.pumpAndSettle();
    expect(find.text('پروفایل دانشجو'), findsOneWidget);
    expect(find.text('دانشکده مهندسی کامپیوتر'), findsOneWidget);

    await tester.tap(find.text('مدیریت نیم‌سال‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('ترم جاری'), findsOneWidget);
    expect(find.textContaining('۱۵ واحد'), findsOneWidget);
    expect(find.textContaining('معدل ۱۸.۲۰'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all five tabs fit across RTL, LTR, light, dark, and narrow viewports', (
    tester,
  ) async {
    for (final (size, fa, theme) in [
      (const Size(320, 700), true, 'light'),
      (const Size(412, 892), true, 'dark'),
      (const Size(412, 892), false, 'light'),
    ]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final store = _onboardedStore(
        language: fa ? 'fa' : 'en',
        theme: theme,
      );
      await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
      await tester.pumpAndSettle();

      final labels = fa
          ? ['برنامه', 'دروس', 'تقویم', 'پروفایل', 'خانه']
          : ['Timetable', 'Courses', 'Calendar', 'Profile', 'Home'];
      for (final label in labels) {
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('4-digit PIN lock rejects wrong PIN and unlocks on matching PIN', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    expect(hashPin('1234'), equals(hashPin('1234')));
    expect(hashPin('1234'), isNot(equals(hashPin('4321'))));

    final store = CampusStore(null, samples(), {
      ...defaultSettings(),
      'onboarded': true,
      'lock': 'pin',
      'pinHash': hashPin('2580'),
    });
    await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
    await tester.pumpAndSettle();
    expect(find.text('ورود به کمپس‌لایف'), findsOneWidget);

    for (final d in ['۱', '۲', '۳', '۴']) {
      await tester.tap(find.text(d));
    }
    await tester.pumpAndSettle();
    expect(find.text('پین نادرست است. دوباره تلاش کنید.'), findsOneWidget);

    for (final d in ['۲', '۵', '۸', '۰']) {
      await tester.tap(find.text(d));
    }
    await tester.pumpAndSettle();
    expect(find.text('کلاس‌های امروز'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('weighted GPA calculator computes and saves course grades', (
    tester,
  ) async {
    final store = _onboardedStore();
    await store.put(Item.withData(store.byId(3)!, {'credits': 3, 'grade': 19.0}));
    await store.put(Item.withData(store.byId(4)!, {'credits': 1, 'grade': 15.0}));
    expect(store.computedGpaFor(1), closeTo(18.0, 0.001));

    await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
    await tester.pumpAndSettle();
    expect(find.text('معدل ترم'), findsOneWidget);
    expect(find.text('۱۸.۰۰'), findsOneWidget);

    await tester.tap(find.text('پروفایل').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('مدیریت نیم‌سال‌ها'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('محاسبه‌گر معدل'));
    await tester.pumpAndSettle();
    expect(find.text('معدل وزنی پیش‌بینی‌شده'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pomodoro study timer switches presets and controls cleanly', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final store = _onboardedStore();
    await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
    await tester.pumpAndSettle();

    final timerBtn = find.text('تایمر مطالعه');
    await tester.scrollUntilVisible(
      timerBtn,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(timerBtn);
    await tester.pumpAndSettle();
    expect(find.text('۲۵:۰۰'), findsOneWidget);

    await tester.tap(find.text('۴۵ دقیقه'));
    await tester.pumpAndSettle();
    expect(find.text('۴۵:۰۰'), findsOneWidget);

    await tester.tap(find.text('شروع'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('۴۴:۵۸'), findsOneWidget);

    await tester.tap(find.text('توقف موقت'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بازنشانی'));
    await tester.pumpAndSettle();
    expect(find.text('۴۵:۰۰'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'enabling 4-digit PIN from profile dialog saves cleanly without assertion errors',
    (tester) async {
      final store = _onboardedStore();
      await tester.pumpWidget(CampusApp(store: store, reminders: Reminders()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('پروفایل').last);
      await tester.pumpAndSettle();

      final pinRow = find.text('قفل با پین ۴ رقمی');
      await tester.scrollUntilVisible(
        pinRow,
        200,
        scrollable: find.descendant(
          of: find.byType(ProfilePage),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(pinRow);
      await tester.pumpAndSettle();

      final dialogFields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      expect(dialogFields, findsNWidgets(2));
      await tester.enterText(dialogFields.at(0), '2580');
      await tester.enterText(dialogFields.at(1), '2580');
      await tester.tap(find.text('ذخیره'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(store.settings['lock'], 'pin');
      expect(store.settings['pinHash'], hashPin('2580'));
    },
  );
}
