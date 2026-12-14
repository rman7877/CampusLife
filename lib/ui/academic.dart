import 'dart:convert';

import 'package:flutter/material.dart';

import '../data/store.dart';
import 'calendar_grid.dart';
import 'common.dart';
import 'editors.dart';
import 'study_timer.dart';

Color courseColor(Item course) => Color(
  course.number('color') == 0 ? swatches.first : course.number('color'),
);

class MarkedRow extends StatelessWidget {
  const MarkedRow({
    required this.color,
    required this.title,
    required this.subtitle,
    this.foot = '',
    this.footColor,
    this.trailing,
    super.key,
  });
  final Color color;
  final String title, subtitle, foot;
  final Color? footColor;
  final Widget? trailing;
  @override
  Widget build(BuildContext c) => Row(
    children: [
      Container(
        width: 5,
        height: 55,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      const SizedBox(width: 9),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            Small(subtitle),
            if (foot.isNotEmpty) Small(foot, color: footColor ?? c.blue),
          ],
        ),
      ),
      if (trailing != null) ...[const SizedBox(width: 6), trailing!],
    ],
  );
}

class CourseCard extends StatelessWidget {
  const CourseCard(this.course, {super.key});
  final Item course;
  @override
  Widget build(BuildContext c) {
    final count = c.campus.items
        .where((x) => x.number('course') == course.id && kinds.contains(x.type))
        .length;
    final sessions = c.campus
        .of('session')
        .where((s) => s.number('course') == course.id)
        .toList();
    return Panel(
      onTap: () => push(c, CoursePage(course.id)),
      child: MarkedRow(
        color: courseColor(course),
        title: course.title(c.fa),
        subtitle: [
          course.text('instructor'),
          if (sessions.isNotEmpty)
            '${weekdayLabel(c, sessions.first.number('weekday'))} ${c.num(timeLabel(sessions.first.number('startMinute')))}',
        ].where((s) => s.isNotEmpty).join(' • '),
        foot: [
          c.tr(
            '${c.num(count)} فعالیت • ${course.text('code')}',
            '$count activities • ${course.text('code')}',
          ),
          if (course.data['grade'] is num)
            c.tr(
              'نمره ${c.num((course.data['grade'] as num).toStringAsFixed(2))}',
              'Grade ${(course.data['grade'] as num).toStringAsFixed(2)}',
            ),
        ].join(' • '),
        trailing: CampusBadge(
          c.tr(
            '${c.num(course.number('credits'))} واحد',
            '${course.number('credits')} Cr',
          ),
          courseColor(course),
        ),
      ),
    );
  }
}

class CourseList extends StatefulWidget {
  const CourseList({super.key});
  @override
  State<CourseList> createState() => _CourseListState();
}

class _CourseListState extends State<CourseList> {
  String query = '';
  int filter = 0;

  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final filtered = store.courses.where((e) {
      if (!normalizeQuery(
        '${e.title(c.fa)} ${e.text('title')} ${e.text('en')} ${e.text('instructor')} ${e.text('code')}',
      ).contains(normalizeQuery(query))) {
        return false;
      }
      return switch (filter) {
        1 => store.sessions.any(
          (s) =>
              s.number('course') == e.id &&
              [
                DateTime.saturday,
                DateTime.monday,
              ].contains(s.number('weekday')),
        ),
        2 => store.activities.any(
          (a) => a.number('course') == e.id && a.type == 'project',
        ),
        _ => true,
      };
    }).toList();
    return Column(
      children: [
        TopBar(
          c.tr('دروس تحصیلی', 'Courses'),
          c.tr(
            '${c.num(store.courses.length)} درس • ${c.num(store.courses.fold<int>(0, (n, e) => n + e.number('credits')))} واحد',
            '${store.courses.length} courses • ${store.courses.fold<int>(0, (n, e) => n + e.number('credits'))} credits',
          ),
          actions: [
            IconButton(
              onPressed: store.activeId == 0
                  ? null
                  : () => editItem(c, 'course'),
              tooltip: c.tr('افزودن درس', 'Add course'),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        Expanded(
          child: Body([
            TextField(
              onChanged: (v) => setState(() => query = v.trim()),
              decoration: InputDecoration(
                hintText: c.tr(
                  'جستجوی درس، کد یا استاد',
                  'Search course, code or instructor',
                ),
                prefixIcon: const Icon(Icons.search, size: 19),
              ),
            ),
            const SizedBox(height: 12),
            Options(
              labels: [
                c.tr('همه', 'All'),
                c.tr('شنبه/دوشنبه', 'Sat/Mon'),
                c.tr('دارای پروژه', 'Has project'),
              ],
              value: filter,
              onChange: (v) => setState(() => filter = v),
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              EmptyState(
                c.tr('درسی پیدا نشد.', 'No courses found.'),
                icon: Icons.book_outlined,
              ),
            for (final e in filtered) CourseCard(e),
          ]),
        ),
      ],
    );
  }
}

class SessionCard extends StatelessWidget {
  const SessionCard(
    this.session, {
    this.short = false,
    this.conflict = false,
    super.key,
  });
  final Item session;
  final bool short;
  final bool conflict;
  @override
  Widget build(BuildContext c) {
    final course = c.campus.byId(session.number('course'));
    if (course == null) return const SizedBox.shrink();
    final start = c.num(timeLabel(session.number('startMinute')));
    final end = c.num(timeLabel(session.number('endMinute')));
    return Panel(
      onTap: () => short
          ? push(c, CoursePage(course.id))
          : showModalBottomSheet<void>(
              context: c,
              showDragHandle: true,
              builder: (sheet) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      title: Text(course.title(c.fa)),
                      subtitle: Text(
                        '$start – $end • ${session.text('location')}',
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: Text(c.tr('ویرایش کلاس', 'Edit class')),
                      onTap: () {
                        Navigator.pop(sheet);
                        editItem(c, 'session', item: session);
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.delete_outline),
                      title: Text(c.tr('حذف جلسه', 'Delete class')),
                      onTap: () async {
                        Navigator.pop(sheet);
                        if (await confirm(
                              c,
                              c.tr('حذف جلسه', 'Delete class'),
                              course.title(c.fa),
                            ) &&
                            c.mounted) {
                          await c.campus.delete(session);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
      child: MarkedRow(
        color: conflict ? Theme.of(c).colorScheme.error : courseColor(course),
        title: course.title(c.fa),
        subtitle: [
          session.text('location'),
          course.text('instructor'),
        ].where((s) => s.isNotEmpty).join(' • '),
        foot: conflict ? c.tr('تداخل زمانی', 'Schedule conflict') : '',
        footColor: conflict ? Theme.of(c).colorScheme.error : null,
        trailing: CampusBadge(
          short ? start : '$start – $end',
          conflict ? Theme.of(c).colorScheme.error : courseColor(course),
        ),
      ),
    );
  }
}

bool sessionOn(Item session, DateTime day) => session.flag('repeat')
    ? session.number('weekday') == day.weekday
    : DateUtils.isSameDay(session.date(), day);

class Timetable extends StatefulWidget {
  const Timetable({super.key});
  @override
  State<Timetable> createState() => _TimetableState();
}

class _TimetableState extends State<Timetable> {
  DateTime active = dayOnly(DateTime.now());
  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final first = c.campus.weekStart;
    final start = daysFrom(active, -((active.weekday - first + 7) % 7));
    final sessions = store.sessions.where((s) => sessionOn(s, active)).toList()
      ..sort(
        (a, b) => a.number('startMinute').compareTo(b.number('startMinute')),
      );
    final conflicts = <int>{};
    for (var i = 0; i < sessions.length; i++) {
      for (var j = i + 1; j < sessions.length; j++) {
        final aStart = sessions[i].number('startMinute');
        final aEnd = sessions[i].number('endMinute');
        final bStart = sessions[j].number('startMinute');
        final bEnd = sessions[j].number('endMinute');
        if (aStart < bEnd && bStart < aEnd) {
          conflicts.add(sessions[i].id);
          conflicts.add(sessions[j].id);
        }
      }
    }
    final now = DateTime.now();
    final current = now.hour * 60 + now.minute;
    final today = DateUtils.isSameDay(active, now);
    final next = sessions.indexWhere((s) => s.number('startMinute') > current);
    final errorColor = Theme.of(c).colorScheme.error;
    return Column(
      children: [
        TopBar(
          c.tr('برنامه هفتگی', 'Timetable'),
          store.byId(store.activeId)?.title(c.fa) ?? '',
          actions: [
            if (!today)
              IconButton(
                onPressed: () => setState(() => active = dayOnly(DateTime.now())),
                tooltip: c.tr('امروز', 'Today'),
                icon: const Icon(Icons.today_outlined),
              ),
            IconButton(
              onPressed: store.courses.isEmpty
                  ? null
                  : () => editItem(
                      c,
                      'session',
                      weekday: active.weekday,
                      day: active,
                    ),
              tooltip: c.tr('افزودن جلسه', 'Add class'),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        Expanded(
          child: Body([
            Options(
              labels: [
                for (var i = 0; i < 7; i++)
                  weekdayCompact(c, daysFrom(start, i).weekday),
              ],
              value: (active.weekday - first + 7) % 7,
              onChange: (i) => setState(() => active = daysFrom(start, i)),
              equal: true,
            ),
            const SizedBox(height: 6),
            MonthHeader(
              dateLabel(c, active, year: true),
              previous: () => setState(() => active = daysFrom(active, -7)),
              next: () => setState(() => active = daysFrom(active, 7)),
            ),
            if (conflicts.isNotEmpty)
              Panel(
                color: Color.alphaBlend(
                  errorColor.withValues(alpha: .08),
                  c.card,
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    Icon(Icons.warning_amber_rounded, color: errorColor, size: 20),
                    Expanded(
                      child: Text(
                        c.tr(
                          'تداخل زمانی بین برخی کلاس‌های این روز وجود دارد.',
                          'Some classes overlap on this day.',
                        ),
                        style: TextStyle(
                          color: errorColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (sessions.isEmpty)
              EmptyState(
                c.tr(
                  'برای این روز کلاسی ثبت نشده است.',
                  'No classes for this day.',
                ),
              ),
            for (var i = 0; i < sessions.length; i++) ...[
              if (today && i == next) _now(c, current),
              SessionCard(
                sessions[i],
                conflict: conflicts.contains(sessions[i].id),
              ),
            ],
            if (today && sessions.isNotEmpty && next == -1) _now(c, current),
          ]),
        ),
      ],
    );
  }

  Widget _now(BuildContext c, int minute) => Row(
    spacing: 8,
    children: [
      Small(
        c.tr(
          'زمان جاری ${c.num(timeLabel(minute))}',
          'Now ${timeLabel(minute)}',
        ),
        color: c.blue,
      ),
      Expanded(child: Divider(color: c.blue.withValues(alpha: .45))),
    ],
  );
}

class ActivityCard extends StatelessWidget {
  const ActivityCard(this.item, {super.key});
  final Item item;
  @override
  Widget build(BuildContext c) {
    final checks = item.list('checks');
    final complete = checks.where((v) => v['done'] == true).length;
    final course = c.campus.byId(item.number('course'));
    return Panel(
      onTap: () => push(c, ActivityPage(item.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.title(c.fa),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              CampusBadge(
                item.status == 'extended'
                    ? c.tr(
                        'تمدید تا ${dateLabel(c, item.deadline)}',
                        'Extended to ${dateLabel(c, item.deadline)}',
                      )
                    : statusLabel(c, item.status),
                statusColor(item.status),
              ),
            ],
          ),
          Small(
            [
              if (course != null) course.title(c.fa),
              dateLabel(c, item.deadline),
              if (checks.isNotEmpty)
                c.tr(
                  '${c.num(complete)} از ${c.num(checks.length)}',
                  '$complete of ${checks.length}',
                ),
            ].join(' • '),
          ),
          if (checks.isNotEmpty) ...[
            const SizedBox(height: 9),
            LinearProgressIndicator(
              value: complete / checks.length,
              borderRadius: BorderRadius.circular(5),
              minHeight: 5,
            ),
          ],
        ],
      ),
    );
  }
}

class CoursePage extends StatefulWidget {
  const CoursePage(this.id, {super.key});
  final int id;
  @override
  State<CoursePage> createState() => _CoursePageState();
}

class _CoursePageState extends State<CoursePage> {
  int tab = 0;
  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final course = store.byId(widget.id);
    if (course == null) {
      return Screen(
        TopBar(c.tr('درس', 'Course'), '', back: true),
        EmptyState(c.tr('درس حذف شده است.', 'Course removed.')),
      );
    }
    final active = course.number('term') == store.activeId;
    final activities = store.items
        .where(
          (e) =>
              e.number('course') == course.id &&
              kinds.contains(e.type) &&
              (tab == 0 ||
                  e.type == ['all', 'assignment', 'project', 'exam'][tab] ||
                  tab == 3 && e.type == 'quiz'),
        )
        .toList();
    return Screen(
      TopBar(
        course.title(c.fa),
        '${course.text('code')} • ${course.text('instructor')}',
        back: true,
        actions: [
          if (active)
            IconButton(
              onPressed: () => push(c, StudyTimerPage(courseId: course.id)),
              icon: const Icon(Icons.timer_outlined, size: 20),
              tooltip: c.tr('تایمر مطالعه', 'Focus timer'),
            ),
          if (active)
            PopupMenuButton<String>(
              tooltip: c.tr('گزینه‌های درس', 'Course options'),
              onSelected: (value) async {
                if (value == 'edit') {
                  editItem(c, 'course', item: course);
                } else if (await confirm(
                      c,
                      c.tr('حذف درس', 'Delete course'),
                      c.tr(
                        'درس و فعالیت‌های وابسته حذف می‌شوند.',
                        'The course and linked activities will be deleted.',
                      ),
                    ) &&
                    c.mounted) {
                  await store.delete(course);
                  if (c.mounted) Navigator.pop(c);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'edit',
                  child: Text(c.tr('ویرایش درس', 'Edit course')),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(c.tr('حذف درس', 'Delete course')),
                ),
              ],
            ),
        ],
      ),
      Body([
        Options(
          labels: [
            c.tr('نمای کلی', 'Overview'),
            c.tr('تمرین‌ها', 'Assignments'),
            c.tr('پروژه‌ها', 'Projects'),
            c.tr('آزمون‌ها', 'Exams'),
          ],
          value: tab,
          onChange: (v) => setState(() => tab = v),
          equal: true,
        ),
        const SizedBox(height: 12),
        if (tab == 0)
          Panel(
            child: MarkedRow(
              color: courseColor(course),
              title: course.title(c.fa),
              subtitle: course.text('location'),
              foot: [
                if (course.data['grade'] is num)
                  c.tr(
                    'نمره ثبت‌شده: ${c.num((course.data['grade'] as num).toStringAsFixed(2))}',
                    'Recorded grade: ${(course.data['grade'] as num).toStringAsFixed(2)}',
                  ),
                if (course.number('studyMinutes') > 0)
                  c.tr(
                    'مطالعه: ${c.num(course.number('studyMinutes'))} دقیقه',
                    'Study: ${course.number('studyMinutes')} min',
                  ),
              ].join(' • '),
              trailing: CampusBadge(
                c.tr(
                  '${c.num(course.number('credits'))} واحد',
                  '${course.number('credits')} Cr',
                ),
                courseColor(course),
              ),
            ),
          ),
        if (active)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final kind
                  in (tab == 0
                      ? ['assignment', 'project', 'exam', 'quiz']
                      : tab == 3
                      ? ['exam', 'quiz']
                      : [tab == 1 ? 'assignment' : 'project']))
                OutlinedButton.icon(
                  onPressed: () => editItem(c, kind, course: course.id),
                  icon: const Icon(Icons.add, size: 15),
                  label: Text(kindLabel(c, kind)),
                ),
            ],
          ),
        const SizedBox(height: 12),
        if (activities.isEmpty)
          EmptyState(
            c.tr('فعالیتی در این بخش ثبت نشده است.', 'No activities here.'),
          ),
        for (final item in activities)
          if (tab == 1)
            AssignmentPanel(item, editable: active)
          else
            ActivityCard(item),
      ]),
    );
  }
}

class AssignmentPanel extends StatelessWidget {
  const AssignmentPanel(this.item, {this.editable = true, super.key});
  final Item item;
  final bool editable;
  @override
  Widget build(BuildContext c) {
    final checks = item.list('checks');
    final count = checks.where((x) => x['done'] == true).length;
    final createdAt = item.number('createdAt');
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => push(c, ActivityPage(item.id)),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.title(c.fa),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(Icons.open_in_new, size: 16),
              ],
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 7,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Small(
                c.tr(
                  'مهلت رسمی  ${dateLabel(c, item.date())}',
                  'Original due  ${dateLabel(c, item.date())}',
                ),
              ),
              if (createdAt != 0)
                Small(
                  c.tr(
                    'تعریف: ${dateLabel(c, DateTime.fromMillisecondsSinceEpoch(createdAt))}',
                    'Created: ${dateLabel(c, DateTime.fromMillisecondsSinceEpoch(createdAt))}',
                  ),
                ),
              CampusBadge(
                item.status == 'extended'
                    ? c.tr(
                        'تمدید تا ${dateLabel(c, item.deadline)}',
                        'Extended to ${dateLabel(c, item.deadline)}',
                      )
                    : statusLabel(c, item.status),
                statusColor(item.status),
              ),
            ],
          ),
          if (checks.isNotEmpty) ...[
            const SizedBox(height: 7),
            Small(
              c.tr(
                'چک‌لیست سؤال‌ها (${c.num(count)} از ${c.num(checks.length)})',
                'Checklist ($count of ${checks.length})',
              ),
            ),
            const SizedBox(height: 5),
            LinearProgressIndicator(
              value: count / checks.length,
              borderRadius: BorderRadius.circular(5),
              minHeight: 5,
            ),
            for (var index = 0; index < checks.length; index++)
              CheckboxListTile(
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text(checks[index]['title'] as String),
                value: checks[index]['done'] == true,
                onChanged: !editable
                    ? null
                    : (v) {
                        checks[index]['done'] = v == true;
                        c.campus.put(Item.withData(item, {'checks': checks}));
                      },
              ),
          ],
          if (editable) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: () =>
                      c.campus.put(Item.withData(item, {'done': !item.done})),
                  icon: Icon(item.done ? Icons.replay : Icons.check, size: 16),
                  label: Text(
                    item.done
                        ? c.tr('بازگشایی', 'Reopen')
                        : c.tr('تکمیل', 'Complete'),
                  ),
                ),
                OutlinedButton(
                  onPressed: () => extendDeadline(c, item),
                  child: Text(c.tr('تمدید مهلت', 'Extend deadline')),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> extendDeadline(BuildContext c, Item item) async {
  final result = await showModalBottomSheet<({DateTime date, String reason})>(
    context: c,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _ExtensionSheet(item),
  );
  if (result == null || !c.mounted) return;
  final value = result.date.millisecondsSinceEpoch;
  final store = c.campus;
  final latest = store.byId(item.id);
  if (latest == null) return;
  await store.put(
    Item.withData(latest, {
      'extended': value,
      'history': [
        ...latest.list('history'),
        {'due': value, 'reason': result.reason},
      ],
    }),
  );
}

class _ExtensionSheet extends StatefulWidget {
  const _ExtensionSheet(this.item);
  final Item item;
  @override
  State<_ExtensionSheet> createState() => _ExtensionSheetState();
}

class _ExtensionSheetState extends State<_ExtensionSheet> {
  final reason = TextEditingController();
  late DateTime current = widget.item.deadline;
  late DateTime date = DateTime(
    current.year,
    current.month,
    current.day + 1,
    current.hour,
    current.minute,
  );
  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final original = widget.item.date();
    final due = DateTime(date.year, date.month, date.day, date.hour, date.minute);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.viewInsetsOf(c).bottom + 18,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Heading(c.tr('تمدید مهلت تحویل', 'Extend deadline')),
            Text(
              widget.item.title(c.fa),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Small(
              c.tr(
                'مهلت اولیه: ${dateLabel(c, original, year: true)} • ${c.num(timeLabel(original.hour * 60 + original.minute))}',
                'Original due: ${dateLabel(c, original, year: true)} • ${timeLabel(original.hour * 60 + original.minute)}',
              ),
            ),
            if (widget.item.number('extended') != 0)
              Small(
                c.tr(
                  'موعد فعلی: ${dateLabel(c, current, year: true)} • ${c.num(timeLabel(current.hour * 60 + current.minute))}',
                  'Current due: ${dateLabel(c, current, year: true)} • ${timeLabel(current.hour * 60 + current.minute)}',
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(dateLabel(c, date, year: true)),
                  onPressed: () async {
                    final result = await pickDay(c, date);
                    if (result != null && mounted) {
                      setState(
                        () => date = DateTime(
                          result.year,
                          result.month,
                          result.day,
                          date.hour,
                          date.minute,
                        ),
                      );
                    }
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.schedule, size: 18),
                  label: Text(c.num(timeLabel(date.hour * 60 + date.minute))),
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: c,
                      initialTime: TimeOfDay.fromDateTime(date),
                    );
                    if (picked != null && mounted) {
                      setState(
                        () => date = DateTime(
                          date.year,
                          date.month,
                          date.day,
                          picked.hour,
                          picked.minute,
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reason,
              decoration: InputDecoration(
                labelText: c.tr('دلیل تمدید (اختیاری)', 'Reason (optional)'),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: due.isAfter(current)
                  ? () => Navigator.pop(c, (
                      date: due,
                      reason: reason.text.trim(),
                    ))
                  : null,
              child: Text(c.tr('ثبت تمدید', 'Save extension')),
            ),
          ],
        ),
      ),
    );
  }
}

class ActivityPage extends StatelessWidget {
  const ActivityPage(this.id, {super.key});
  final int id;
  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final item = store.byId(id);
    if (item == null) {
      return Screen(
        TopBar(c.tr('فعالیت', 'Activity'), '', back: true),
        EmptyState(c.tr('فعالیت حذف شده است.', 'Activity removed.')),
      );
    }
    final course = store.byId(item.number('course'));
    final editable = item.type == 'event'
        ? item.number('term') == store.activeId
        : course?.number('term') == store.activeId;
    final isAssessment = item.type == 'exam' || item.type == 'quiz';
    final phases = item.list('phases');
    return Screen(
      TopBar(
        item.title(c.fa),
        kindLabel(c, item.type),
        back: true,
        actions: [
          if (editable && item.type != 'event')
            IconButton(
              onPressed: () => push(
                c,
                StudyTimerPage(
                  courseId: item.number('course'),
                  activityId: item.id,
                ),
              ),
              icon: const Icon(Icons.timer_outlined, size: 20),
              tooltip: c.tr('تایمر مطالعه', 'Focus timer'),
            ),
          if (editable)
            PopupMenuButton<String>(
              tooltip: c.tr('گزینه‌های فعالیت', 'Activity options'),
              onSelected: (value) async {
                if (value == 'edit') {
                  editItem(c, item.type, item: item);
                } else if (await confirm(
                      c,
                      c.tr('حذف فعالیت', 'Delete activity'),
                      item.title(c.fa),
                    ) &&
                    c.mounted) {
                  await store.delete(item);
                  if (c.mounted) Navigator.pop(c);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'edit',
                  child: Text(c.tr('ویرایش', 'Edit')),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(c.tr('حذف', 'Delete')),
                ),
              ],
            ),
        ],
      ),
      Body([
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.text('poster').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Center(
                    child: Image.memory(
                      base64Decode(item.text('poster')),
                      height: 180,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox(),
                    ),
                  ),
                ),
              if (course != null)
                TextButton(
                  onPressed: () => push(c, CoursePage(course.id)),
                  child: Text(course.title(c.fa)),
                ),
              Small(
                '${dateLabel(c, item.deadline, year: true)} • ${c.num(timeLabel(item.deadline.hour * 60 + item.deadline.minute))}',
              ),
              if (item.type == 'event' || item.type == 'exam') ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (item.type == 'event')
                      CampusBadge(
                        eventCategory(c, item.text('category')),
                        kindColor(item.type),
                      ),
                    if (item.type == 'exam')
                      CampusBadge(
                        item.text('examType') == 'final'
                            ? c.tr('پایان‌ترم', 'Final')
                            : c.tr('میان‌ترم', 'Midterm'),
                        kindColor(item.type),
                      ),
                  ],
                ),
              ],
              for (final (icon, label, value) in [
                (
                  Icons.location_on_outlined,
                  c.tr('مکان', 'Location'),
                  item.text('location'),
                ),
                (
                  Icons.event_seat_outlined,
                  c.tr('شماره صندلی', 'Seat'),
                  item.text('seat'),
                ),
                (
                  Icons.groups_outlined,
                  c.tr('برگزارکننده', 'Organizer'),
                  item.text('organizer'),
                ),
                (
                  Icons.menu_book_outlined,
                  c.tr('محدودهٔ مطالب', 'Topics'),
                  item.text('topics'),
                ),
                (
                  Icons.notes_outlined,
                  c.tr('توضیحات', 'Description'),
                  item.text('description'),
                ),
              ])
                if (value.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Icon(icon, size: 17, color: c.muted),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Small(label),
                              Text(value),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        if (item.type == 'assignment') ...[
          AssignmentPanel(item, editable: editable),
          if (item.list('history').isNotEmpty)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Heading(c.tr('سابقهٔ تمدید', 'Extension history')),
                  for (final ext in item.list('history').reversed)
                    Small(
                      '${dateLabel(c, DateTime.fromMillisecondsSinceEpoch(ext['due'] as int), year: true)}  ${ext['reason'] ?? ''}',
                    ),
                ],
              ),
            ),
        ],
        if (isAssessment)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Heading(c.tr('آمادگی برای آزمون', 'Exam preparation')),
                Small(
                  c.tr(
                    '${c.num(item.number('prep'))} درصد',
                    '${item.number('prep')}%',
                  ),
                ),
                Slider(
                  value: item.number('prep').clamp(0, 100).toDouble(),
                  max: 100,
                  divisions: 20,
                  label: c.num(item.number('prep')),
                  onChanged: editable
                      ? (v) =>
                            store.put(Item.withData(item, {'prep': v.round()}))
                      : null,
                ),
              ],
            ),
          ),
        if (item.type == 'project') ...[
          Heading(
            c.tr('فازهای پروژه', 'Project phases'),
            action: editable ? c.tr('افزودن فاز', 'Add phase') : null,
            onAction: () => editPhase(c, item),
          ),
          if (phases.isEmpty)
            EmptyState(c.tr('هنوز فازی ثبت نشده است.', 'No phases yet.')),
          for (var i = 0; i < phases.length; i++)
            _phase(c, item, phases, i, editable),
        ],
        if (editable)
          OutlinedButton.icon(
            onPressed: () =>
                store.put(Item.withData(item, {'done': !item.done})),
            icon: Icon(item.done ? Icons.replay : Icons.check),
            label: Text(
              item.done
                  ? c.tr('بازگشایی فعالیت', 'Reopen activity')
                  : c.tr('علامت‌گذاری به‌عنوان تکمیل‌شده', 'Mark completed'),
            ),
          ),
      ]),
    );
  }

  Widget _phase(
    BuildContext c,
    Item item,
    List<Json> phases,
    int index,
    bool editable,
  ) {
    final phase = phases[index];
    final checks = (phase['checks'] as List)
        .map((v) => Json.from(v as Map))
        .toList();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Heading(
            phase['title'] as String,
            action: editable ? c.tr('ویرایش فاز', 'Edit phase') : null,
            onAction: () => editPhase(c, item, index),
          ),
          Small(
            dateLabel(
              c,
              DateTime.fromMillisecondsSinceEpoch(phase['due'] as int),
            ),
          ),
          if ((phase['description'] as String? ?? '').isNotEmpty)
            Small(phase['description'] as String),
          for (var i = 0; i < checks.length; i++)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(checks[i]['title'] as String),
              value: checks[i]['done'] == true,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: !editable
                  ? null
                  : (v) {
                      checks[i]['done'] = v == true;
                      phases[index] = {
                        ...phase,
                        'checks': checks,
                        'done': checks.every((x) => x['done'] == true),
                      };
                      c.campus.put(Item.withData(item, {'phases': phases}));
                    },
            ),
          if (editable && checks.isEmpty)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c.tr('تکمیل فاز', 'Phase complete')),
              value: phase['done'] == true,
              onChanged: (v) {
                phases[index] = {...phase, 'done': v == true};
                c.campus.put(Item.withData(item, {'phases': phases}));
              },
            ),
        ],
      ),
    );
  }
}

void editPhase(BuildContext c, Item item, [int? index]) =>
    push(c, _PhaseEditor(item, index));

class _PhaseEditor extends StatefulWidget {
  const _PhaseEditor(this.project, this.index);
  final Item project;
  final int? index;
  @override
  State<_PhaseEditor> createState() => _PhaseEditorState();
}

class _PhaseEditorState extends State<_PhaseEditor> {
  final form = GlobalKey<FormState>();
  late final phases = widget.project.list('phases');
  late final Json existing = widget.index == null ? {} : phases[widget.index!];
  late final oldTasks = (existing['checks'] as List? ?? [])
      .map((v) => Json.from(v as Map))
      .toList();
  late final title = TextEditingController(text: existing['title'] as String?);
  late final description = TextEditingController(
    text: existing['description'] as String?,
  );
  late final tasks = TextEditingController(
    text: oldTasks.map((v) => v['title']).join('\n'),
  );
  late DateTime due = existing['due'] == null
      ? widget.project.deadline
      : DateTime.fromMillisecondsSinceEpoch(existing['due'] as int);

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    tasks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Screen(
    TopBar(
      c.tr('فاز پروژه', 'Project phase'),
      widget.project.title(c.fa),
      back: true,
    ),
    Form(
      key: form,
      child: Body([
        TextFormField(
          controller: title,
          decoration: InputDecoration(
            labelText: c.tr('عنوان فاز', 'Phase title'),
          ),
          validator: (s) => s!.trim().isEmpty
              ? c.tr('عنوان را وارد کنید.', 'Enter a title.')
              : null,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: description,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: c.tr('توضیحات', 'Description'),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () async {
            final date = await pickDay(c, due);
            if (date != null && mounted) {
              setState(
                () => due = DateTime(date.year, date.month, date.day, 23, 59),
              );
            }
          },
          child: Text(dateLabel(c, due, year: true)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: tasks,
          maxLines: 5,
          decoration: InputDecoration(
            labelText: c.tr('وظایف، هر مورد در یک خط', 'Tasks, one per line'),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () async {
            if (!form.currentState!.validate()) return;
            final checks = tasks.text
                .split('\n')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .map(
                  (s) => {
                    'title': s,
                    'done': oldTasks.any(
                      (x) => x['title'] == s && x['done'] == true,
                    ),
                  },
                )
                .toList();
            final phase = {
              'title': title.text.trim(),
              'description': description.text.trim(),
              'due': due.millisecondsSinceEpoch,
              'checks': checks,
              'done': checks.isEmpty
                  ? existing['done'] == true
                  : checks.every((x) => x['done'] == true),
            };
            if (widget.index == null) {
              phases.add(phase);
            } else {
              phases[widget.index!] = phase;
            }
            await c.campus.put(
              Item.withData(widget.project, {'phases': phases}),
            );
            if (c.mounted) Navigator.pop(c);
          },
          child: Text(c.tr('ذخیرهٔ فاز', 'Save phase')),
        ),
        if (widget.index != null)
          TextButton(
            onPressed: () async {
              if (!await confirm(
                    c,
                    c.tr('حذف فاز', 'Delete phase'),
                    title.text,
                  ) ||
                  !c.mounted) {
                return;
              }
              phases.removeAt(widget.index!);
              await c.campus.put(
                Item.withData(widget.project, {'phases': phases}),
              );
              if (c.mounted) Navigator.pop(c);
            },
            child: Text(c.tr('حذف فاز', 'Delete phase')),
          ),
      ]),
    ),
  );
}
