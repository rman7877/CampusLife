import 'package:flutter/material.dart';

import '../data/store.dart';
import 'academic.dart';
import 'calendar_grid.dart';
import 'common.dart';
import 'editors.dart';
import 'study_timer.dart';

void quickAdd(BuildContext c, {DateTime? date}) {
  showModalBottomSheet<void>(
    context: c,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final kind in ['course', 'session', ...kinds])
              ListTile(
                enabled:
                    c.campus.activeId != 0 &&
                    (kind == 'course' ||
                        kind == 'event' ||
                        c.campus.courses.isNotEmpty),
                leading: Icon(kindIcons[kind], color: c.blue),
                title: Text(kindLabel(c, kind)),
                onTap:
                    c.campus.activeId != 0 &&
                        (kind == 'course' ||
                            kind == 'event' ||
                            c.campus.courses.isNotEmpty)
                    ? () {
                        Navigator.pop(sheet);
                        editItem(c, kind, day: date);
                      }
                    : null,
              ),
          ],
        ),
      ),
    ),
  );
}

String countdownLabel(BuildContext c, DateTime deadline) {
  final today = dayOnly(DateTime.now());
  final target = dayOnly(deadline);
  final days = target.difference(today).inDays;
  if (days < 0) {
    final late = -days;
    return c.tr('${c.num(late)} روز تأخیر', '$late days overdue');
  }
  if (days == 0) return c.tr('امروز', 'Today');
  if (days == 1) return c.tr('فردا', 'Tomorrow');
  return c.tr('${c.num(days)} روز مانده', '$days days left');
}

class Dashboard extends StatelessWidget {
  const Dashboard(this.navigate, {super.key});
  final ValueChanged<int> navigate;
  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final now = DateTime.now();
    final sessions = store.sessions.where((e) => sessionOn(e, now)).toList()
      ..sort(
        (a, b) => a.number('startMinute').compareTo(b.number('startMinute')),
      );
    final upcoming = store.activities.where((e) => !e.done).toList()
      ..sort((a, b) => a.deadline.compareTo(b.deadline));
    final due = upcoming
        .where((e) => ['assignment', 'project'].contains(e.type))
        .toList();
    final important = upcoming
        .where(
          (e) =>
              ['exam', 'quiz', 'event'].contains(e.type) &&
              !e.deadline.isBefore(now),
        )
        .toList();
    final active = store.byId(store.activeId);
    final credits = store.courses.fold(
      0,
      (sum, e) => sum + e.number('credits'),
    );
    final name = (store.settings[c.fa ? 'name' : 'nameEn'] as String? ?? '')
        .trim();
    return Column(
      children: [
        TopBar(
          c.tr('سلام، $name', 'Welcome, $name'),
          [
            if (c.fa) weekdayLabel(c, now.weekday),
            dateLabel(c, now, year: true),
            if (active != null) active.title(c.fa),
          ].join(' • '),
          actions: [
            IconButton(
              onPressed: () => push(c, const GlobalSearch()),
              icon: const Icon(Icons.search, size: 20),
              tooltip: c.tr('جستجوی سراسری', 'Global search'),
            ),
            IconButton(
              onPressed: () => push(c, const NotificationCenter()),
              icon: Icon(Icons.notifications_none, color: c.blue, size: 21),
              tooltip: c.tr('اعلان‌ها', 'Notifications'),
            ),
          ],
        ),
        Expanded(
          child: Body([
            Row(
              spacing: 8,
              children: [
                _kpi(
                  c,
                  c.tr('تمرین‌های فعال', 'Pending tasks'),
                  c.num(due.length),
                  c.blue,
                ),
                _kpi(
                  c,
                  c.tr('واحدهای جاری', 'Active credits'),
                  c.num(credits),
                  const Color(0xff0d9488),
                ),
                _kpi(
                  c,
                  store.computedGpaFor(store.activeId) != null
                      ? c.tr('معدل ترم', 'Term GPA')
                      : c.tr('معدل کل', 'Cumulative GPA'),
                  c.num(
                    store.computedGpaFor(store.activeId)?.toStringAsFixed(2) ??
                        store.settings['gpa'] ??
                        '—',
                  ),
                  const Color(0xff7c3aed),
                ),
              ],
            ),
            if (active != null &&
                store.courses.isEmpty &&
                store.activities.isEmpty)
              Panel(
                color: Color.alphaBlend(c.blue.withValues(alpha: .07), c.card),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.tr(
                        'شروع ترم جدید در کمپس‌لایف',
                        'Get started with your semester',
                      ),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Small(
                      c.tr(
                        'برای دیدن برنامهٔ هفتگی و مهلت‌ها، اولین درس یا رویداد خود را ثبت کنید.',
                        'Add your first course or event to organize classes and deadlines.',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => editItem(c, 'course'),
                          icon: const Icon(Icons.add, size: 17),
                          label: Text(
                            c.tr('افزودن اولین درس', 'Add first course'),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => editItem(c, 'event'),
                          icon: const Icon(Icons.event_outlined, size: 17),
                          label: Text(c.tr('ثبت رویداد', 'Add event')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            Heading(
              c.tr('کلاس‌های امروز', 'Today’s timetable'),
              action: c.tr('مشاهده برنامه', 'Full schedule'),
              onAction: () => navigate(1),
            ),
            if (sessions.isEmpty)
              EmptyState(
                c.tr('امروز کلاسی ثبت نشده است.', 'No classes today.'),
              ),
            for (final s in sessions.take(3)) SessionCard(s, short: true),
            Heading(
              c.tr('مهلت‌ها و تکالیف', 'Deadlines'),
              action: c.tr('همه تکالیف', 'All tasks'),
              onAction: () =>
                  push(c, const GlobalSearch(initialFilter: 'assignment')),
            ),
            if (due.isEmpty)
              EmptyState(
                c.tr('تمرین یا پروژهٔ فعالی ندارید.', 'No pending work.'),
              ),
            for (final item in due.take(2)) ActivityCard(item),
            if (important.isNotEmpty) ...[
              Heading(
                c.tr(
                  'امتحان‌ها و رویدادهای نزدیک',
                  'Upcoming exams & events',
                ),
              ),
              for (final item in important.take(2))
                Panel(
                  onTap: () => push(c, ActivityPage(item.id)),
                  color: Color.alphaBlend(
                    kindColor(item.type).withValues(alpha: .07),
                    c.card,
                  ),
                  child: Row(
                    spacing: 9,
                    children: [
                      Icon(kindIcons[item.type], color: kindColor(item.type)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title(c.fa),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Small(
                              [
                                dateLabel(c, item.deadline),
                                if (item.text('location').isNotEmpty)
                                  item.text('location'),
                              ].join(' • '),
                            ),
                          ],
                        ),
                      ),
                      CampusBadge(
                        countdownLabel(c, item.deadline),
                        kindColor(item.type),
                      ),
                    ],
                  ),
                ),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: active == null
                      ? () => navigate(4)
                      : () => quickAdd(c),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(
                    active == null
                        ? c.tr('مدیریت نیم‌سال‌ها', 'Manage semesters')
                        : c.tr('ثبت سریع', 'Quick add'),
                  ),
                ),
                if (active != null)
                  OutlinedButton.icon(
                    onPressed: () => push(c, const StudyTimerPage()),
                    icon: const Icon(Icons.timer_outlined, size: 18),
                    label: Text(c.tr('تایمر مطالعه', 'Focus timer')),
                  ),
              ],
            ),
          ]),
        ),
      ],
    );
  }

  Widget _kpi(BuildContext c, String label, String value, Color color) =>
      Expanded(
        child: Panel(
          padding: const EdgeInsets.all(10),
          radius: 12,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Small(label),
                Text(
                  value,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(c).brightness == Brightness.dark
                        ? Color.lerp(color, Colors.white, .45)
                        : color,
                    fontSize: 17,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  DateTime selected = dayOnly(DateTime.now());
  DateTime? visible;
  bool week = true;
  String filter = 'all';
  int course = 0;

  List<({Item item, DateTime date, String title, String? detail})> entries(
    BuildContext c,
    DateTime day,
  ) {
    final store = c.campus;
    final result =
        <({Item item, DateTime date, String title, String? detail})>[];
    bool match(Item e) =>
        (filter == 'all' || filter == e.type) &&
        (course == 0 || e.number('course') == course);
    for (final item in store.activities.where(match)) {
      if (item.type == 'project' && item.list('phases').isNotEmpty) {
        for (final phase in item.list('phases')) {
          final date = DateTime.fromMillisecondsSinceEpoch(phase['due'] as int);
          if (DateUtils.isSameDay(day, date)) {
            result.add((
              item: item,
              date: date,
              title: phase['title'] as String,
              detail: item.title(c.fa),
            ));
          }
        }
      } else if (DateUtils.isSameDay(item.deadline, day)) {
        result.add((
          item: item,
          date: item.deadline,
          title: item.title(c.fa),
          detail: store.byId(item.number('course'))?.title(c.fa),
        ));
      }
    }
    final semester = store.byId(store.activeId);
    final inTerm =
        semester != null &&
        !day.isBefore(dayOnly(semester.date('start'))) &&
        !day.isAfter(dayOnly(semester.date('end')));
    for (final s in store.sessions.where(
      (s) =>
          match(s) &&
          sessionOn(s, day) &&
          (!s.flag('repeat') || inTerm),
    )) {
      final e = store.byId(s.number('course'));
      final min = s.number('startMinute');
      result.add((
        item: s,
        date: DateTime(day.year, day.month, day.day, min ~/ 60, min % 60),
        title: e?.title(c.fa) ?? '',
        detail: s.text('location'),
      ));
    }
    result.sort((a, b) => a.date.compareTo(b.date));
    return result;
  }

  @override
  Widget build(BuildContext c) {
    final first = c.campus.weekStart;
    final start = week
        ? daysFrom(selected, -((selected.weekday - first + 7) % 7))
        : monthStart(visible ?? selected, c.fa);
    final selectedEntries = entries(c, selected);
    final store = c.campus;
    return Column(
      children: [
        TopBar(
          c.tr('تقویم دانشگاهی', 'Academic calendar'),
          monthTitle(c, selected),
          actions: [
            IconButton(
              tooltip: c.tr('رویدادها', 'Events'),
              icon: const Icon(Icons.event_note_outlined),
              onPressed: () => push(c, const EventsPage()),
            ),
            IconButton(
              tooltip: c.tr('افزودن رویداد', 'Add event'),
              icon: const Icon(Icons.add),
              onPressed: store.activeId == 0
                  ? null
                  : () => editItem(c, 'event', day: selected),
            ),
          ],
        ),
        Expanded(
          child: Body([
            Panel(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: MonthHeader(
                          week
                              ? '${dateLabel(c, start)} – ${dateLabel(c, daysFrom(start, 6), year: true)}'
                              : monthTitle(c, start),
                          previous: () => setState(() {
                            if (week) {
                              selected = daysFrom(selected, -7);
                            } else {
                              visible = shiftMonth(start, -1, c.fa);
                            }
                          }),
                          next: () => setState(() {
                            if (week) {
                              selected = daysFrom(selected, 7);
                            } else {
                              visible = shiftMonth(start, 1, c.fa);
                            }
                          }),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(() {
                          selected = dayOnly(DateTime.now());
                          visible = null;
                        }),
                        icon: const Icon(Icons.today_outlined),
                        tooltip: c.tr('امروز', 'Today'),
                      ),
                    ],
                  ),
                  Options(
                    labels: [c.tr('ماهانه', 'Month'), c.tr('هفتگی', 'Week')],
                    value: week ? 1 : 0,
                    onChange: (i) => setState(() {
                      week = i == 1;
                      visible = null;
                    }),
                    equal: true,
                  ),
                  const SizedBox(height: 6),
                  CalendarGrid(
                    start: start,
                    selected: selected,
                    week: week,
                    markers: (d) => entries(
                      c,
                      d,
                    ).map((e) => kindColor(e.item.type)).toSet().toList(),
                    onSelect: (d) => setState(() {
                      selected = d;
                      visible = d;
                    }),
                  ),
                ],
              ),
            ),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: filter,
                    decoration: InputDecoration(
                      labelText: c.tr('نوع فعالیت', 'Activity type'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (v) => setState(() => filter = v ?? 'all'),
                    items: [
                      DropdownMenuItem(
                        value: 'all',
                        child: Text(
                          c.tr('همهٔ فعالیت‌ها', 'All activities'),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      for (final key in ['session', ...kinds])
                        DropdownMenuItem(
                          value: key,
                          child: Text(
                            kindLabel(c, key),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: store.courses.any((e) => e.id == course)
                        ? course
                        : 0,
                    decoration: InputDecoration(
                      labelText: c.tr('درس', 'Course'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (v) => setState(() => course = v ?? 0),
                    items: [
                      DropdownMenuItem(
                        value: 0,
                        child: Text(
                          c.tr('همهٔ درس‌ها', 'All courses'),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      for (final e in store.courses)
                        DropdownMenuItem(
                          value: e.id,
                          child: Text(
                            e.title(c.fa),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Heading(
              c.tr(
                'برنامهٔ ${dateLabel(c, selected)}',
                'Schedule for ${dateLabel(c, selected)}',
              ),
            ),
            if (selectedEntries.isEmpty)
              EmptyState(
                c.tr('برای این روز فعالیتی ثبت نشده.', 'No items on this day.'),
              ),
            for (final event in selectedEntries)
              Panel(
                onTap: () => event.item.type == 'session'
                    ? push(c, CoursePage(event.item.number('course')))
                    : push(c, ActivityPage(event.item.id)),
                child: MarkedRow(
                  color: kindColor(event.item.type),
                  title: event.title,
                  subtitle: event.detail ?? kindLabel(c, event.item.type),
                  trailing: CampusBadge(
                    c.num(timeLabel(event.date.hour * 60 + event.date.minute)),
                    kindColor(event.item.type),
                  ),
                ),
              ),
          ]),
        ),
      ],
    );
  }
}

class EventsPage extends StatelessWidget {
  const EventsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final events = c.campus.activities.where((a) => a.type == 'event').toList()
      ..sort((a, b) => a.date().compareTo(b.date()));
    return Screen(
      TopBar(
        c.tr('رویدادها', 'Events'),
        c.tr('دانشگاهی و شخصی', 'University and personal'),
        back: true,
        actions: [
          IconButton(
            onPressed: c.campus.activeId == 0
                ? null
                : () => editItem(c, 'event'),
            icon: const Icon(Icons.add),
            tooltip: c.tr('افزودن رویداد', 'Add event'),
          ),
        ],
      ),
      Body([
        if (events.isEmpty)
          EmptyState(c.tr('هنوز رویدادی ثبت نشده است.', 'No events yet.')),
        for (final event in events) ActivityCard(event),
      ]),
    );
  }
}

class GlobalSearch extends StatefulWidget {
  const GlobalSearch({this.initialFilter = 'all', super.key});
  final String initialFilter;
  @override
  State<GlobalSearch> createState() => _GlobalSearchState();
}

class _GlobalSearchState extends State<GlobalSearch> {
  late String filter = widget.initialFilter;
  String query = '';
  static const filters = [
    'all',
    'assignment',
    'course',
    'session',
    'project',
    'exam',
    'quiz',
    'event',
  ];

  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final needle = normalizeQuery(query);
    final items = [...store.courses, ...store.sessions, ...store.activities]
        .where((e) {
          if (filter != 'all' && e.type != filter) return false;
          if (e.type == 'session') {
            final course = store.byId(e.number('course'));
            final day = e.flag('repeat')
                ? weekdayLabel(c, e.number('weekday'))
                : dateLabel(c, e.date());
            final haystack = [
              course?.title(c.fa) ?? '',
              course?.text('title') ?? '',
              course?.text('en') ?? '',
              course?.text('code') ?? '',
              course?.text('instructor') ?? '',
              e.text('location'),
              day,
            ].join(' ');
            return normalizeQuery(haystack).contains(needle);
          }
          return normalizeQuery(
            '${e.title(c.fa)} ${e.text('title')} ${e.text('en')} ${e.text('description')} ${e.text('instructor')} ${e.text('code')} ${e.text('location')}',
          ).contains(needle);
        })
        .toList();
    return Screen(
      TopBar(
        c.tr('جستجوی سراسری', 'Global search'),
        c.tr('دروس، کلاس‌ها، تمرین‌ها و آزمون‌ها', 'Courses, classes, assignments and exams'),
        back: true,
      ),
      Body([
        TextField(
          onChanged: (v) => setState(() => query = v.trim()),
          decoration: InputDecoration(
            hintText: c.tr('عبارت جستجو', 'Search'),
            prefixIcon: const Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 12),
        Options(
          labels: [
            c.tr('همه', 'All'),
            for (final kind in filters.skip(1)) kindLabel(c, kind),
          ],
          value: filters.indexOf(filter),
          onChange: (v) => setState(() => filter = filters[v]),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          EmptyState(
            c.tr('نتیجه‌ای پیدا نشد.', 'No matches.'),
            icon: Icons.search,
          ),
        for (final item in items)
          Builder(
            builder: (context) {
              final isSession = item.type == 'session';
              final sessionCourse = isSession
                  ? store.byId(item.number('course'))
                  : null;
              final title = isSession
                  ? (sessionCourse?.title(c.fa) ?? kindLabel(c, 'session'))
                  : item.title(c.fa);
              final subtitle = isSession
                  ? [
                      item.flag('repeat')
                          ? weekdayLabel(c, item.number('weekday'))
                          : dateLabel(c, item.date()),
                      c.num(timeLabel(item.number('startMinute'))),
                      if (item.text('location').isNotEmpty)
                        item.text('location'),
                    ].join(' • ')
                  : (item.type == 'course'
                        ? item.text('code')
                        : dateLabel(c, item.deadline));
              return Panel(
                onTap: () => push(
                  c,
                  item.type == 'course'
                      ? CoursePage(item.id)
                      : isSession
                      ? CoursePage(item.number('course'))
                      : ActivityPage(item.id),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Small(subtitle),
                        ],
                      ),
                    ),
                    CampusBadge(
                      kindLabel(c, item.type),
                      isSession && sessionCourse != null
                          ? courseColor(sessionCourse)
                          : kindColor(item.type),
                    ),
                  ],
                ),
              );
            },
          ),
      ]),
    );
  }
}

class NotificationCenter extends StatelessWidget {
  const NotificationCenter({super.key});
  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final now = DateTime.now();
    final nowMinute = now.hour * 60 + now.minute;
    final todaySessions =
        store.sessions
            .where(
              (s) =>
                  sessionOn(s, now) && s.number('endMinute') >= nowMinute,
            )
            .toList()
          ..sort(
            (a, b) =>
                a.number('startMinute').compareTo(b.number('startMinute')),
          );
    final reminders =
        store.activities
            .where(
              (i) =>
                  !i.done &&
                  (i.flag('reminder') || i.deadline.isAfter(now)),
            )
            .toList()
          ..sort((a, b) => a.deadline.compareTo(b.deadline));
    return Screen(
      TopBar(
        c.tr('یادآورها و اعلان‌ها', 'Notifications'),
        c.tr('اعلان‌های محلی', 'Local notifications'),
        back: true,
      ),
      Body([
        if (todaySessions.isEmpty && reminders.isEmpty)
          EmptyState(
            c.tr('یادآوری برای نمایش وجود ندارد.', 'No reminders to show.'),
            icon: Icons.notifications_none,
          ),
        if (todaySessions.isNotEmpty) ...[
          Heading(c.tr('کلاس‌های پیش‌روی امروز', 'Upcoming classes today')),
          for (final s in todaySessions)
            Builder(
              builder: (context) {
                final course = store.byId(s.number('course'));
                if (course == null) return const SizedBox.shrink();
                return Panel(
                  onTap: () => push(c, CoursePage(course.id)),
                  child: MarkedRow(
                    color: courseColor(course),
                    title: course.title(c.fa),
                    subtitle: [
                      s.text('location'),
                      course.text('instructor'),
                    ].where((x) => x.isNotEmpty).join(' • '),
                    trailing: CampusBadge(
                      c.num(timeLabel(s.number('startMinute'))),
                      courseColor(course),
                    ),
                  ),
                );
              },
            ),
        ],
        if (reminders.isNotEmpty) ...[
          Heading(c.tr('موعدها و یادآورهای فعال', 'Upcoming reminders')),
          for (final item in reminders)
            Panel(
              onTap: () => push(c, ActivityPage(item.id)),
              child: MarkedRow(
                color: kindColor(item.type),
                title: item.title(c.fa),
                subtitle: [
                  kindLabel(c, item.type),
                  dateLabel(c, item.deadline),
                ].join(' • '),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    if (item.flag('reminder'))
                      Icon(
                        Icons.notifications_active_outlined,
                        size: 16,
                        color: c.blue,
                      ),
                    CampusBadge(
                      countdownLabel(c, item.deadline),
                      kindColor(item.type),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ]),
    );
  }
}
