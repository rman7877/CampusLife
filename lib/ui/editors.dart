import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../data/store.dart';
import 'calendar_grid.dart';
import 'common.dart';

void editItem(
  BuildContext c,
  String type, {
  Item? item,
  int? course,
  DateTime? day,
  int? weekday,
}) => push(
  c,
  ItemEditor(type, item: item, course: course, day: day, weekday: weekday),
);

String eventCategory(BuildContext c, String key) => switch (key) {
  'academic' => c.tr('دانشگاهی', 'Academic'),
  'workshop' => c.tr('کارگاه', 'Workshop'),
  'seminar' => c.tr('سمینار', 'Seminar'),
  'cultural' => c.tr('فرهنگی', 'Cultural'),
  'sports' => c.tr('ورزشی', 'Sports'),
  'personal' => c.tr('شخصی', 'Personal'),
  _ => c.tr('سایر', 'Other'),
};
const eventCategories = [
  'academic',
  'workshop',
  'seminar',
  'cultural',
  'sports',
  'personal',
  'other',
];

class ItemEditor extends StatefulWidget {
  const ItemEditor(
    this.type, {
    this.item,
    this.course,
    this.day,
    this.weekday,
    super.key,
  });
  final String type;
  final Item? item;
  final int? course, weekday;
  final DateTime? day;
  @override
  State<ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends State<ItemEditor> {
  final form = GlobalKey<FormState>();
  final fields = <String, TextEditingController>{};
  late final Json original = widget.item?.data ?? {};
  late final Json data = Map.of(original);
  late int? course = widget.course ?? data['course'] as int?;
  late int weekday =
      widget.weekday ?? data['weekday'] as int? ?? DateTime.now().weekday;
  late DateTime due = data['due'] is int
      ? DateTime.fromMillisecondsSinceEpoch(data['due'] as int)
      : DateTime(
          (widget.day ?? DateTime.now()).year,
          (widget.day ?? DateTime.now()).month,
          (widget.day ?? DateTime.now()).day,
          23,
          59,
        );
  late int start = data['startMinute'] as int? ?? 480;
  late int end = data['endMinute'] as int? ?? 600;
  late int credits = data['credits'] as int? ?? 3;
  late int color = data['color'] as int? ?? swatches[0];
  late bool weekly = data['repeat'] as bool? ?? true;
  late bool reminder = data['reminder'] as bool? ?? false;
  bool saving = false;
  String? error;

  TextEditingController fieldController(String key, [String? initial]) =>
      fields.putIfAbsent(
        key,
        () =>
            TextEditingController(text: initial ?? data[key]?.toString() ?? ''),
      );

  Widget field(
    BuildContext c,
    String key,
    String label, {
    bool required = false,
    int lines = 1,
    String? initial,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: fieldController(key, initial),
      decoration: InputDecoration(labelText: label),
      maxLines: lines,
      validator: (value) => required && value!.trim().isEmpty
          ? c.tr('این فیلد را پر کنید.', 'Required.')
          : null,
    ),
  );

  Future<void> time(
    BuildContext c,
    int minute,
    ValueChanged<int> onPick,
  ) async {
    final result = await showTimePicker(
      context: c,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (result != null && mounted) {
      setState(() => onPick(result.hour * 60 + result.minute));
    }
  }

  Widget dateRow(BuildContext c, String label) => Panel(
    child: Row(
      children: [
        Expanded(child: Text(label)),
        TextButton.icon(
          icon: const Icon(Icons.calendar_month_outlined, size: 17),
          label: Text(dateLabel(c, due, year: true)),
          onPressed: () async {
            final value = await pickDay(c, due);
            if (value != null && mounted) {
              setState(() {
                due = DateTime(
                  value.year,
                  value.month,
                  value.day,
                  due.hour,
                  due.minute,
                );
                if (!weekly) weekday = value.weekday;
              });
            }
          },
        ),
      ],
    ),
  );

  List<Json> checks() {
    final old = widget.item?.list('checks') ?? [];
    return fieldController('checkText').text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .map(
          (s) => {
            'title': s,
            'done': old.any((x) => x['title'] == s && x['done'] == true),
          },
        )
        .toList();
  }

  Future<void> save(BuildContext c) async {
    if (saving || !form.currentState!.validate()) return;
    final store = c.campus;
    if (store.activeId == 0) {
      setState(
        () => error = c.tr(
          'ابتدا یک نیم‌سال ایجاد کنید.',
          'Create a semester first.',
        ),
      );
      return;
    }
    final type = widget.type;
    if (type == 'session' && start >= end) {
      setState(
        () => error = c.tr(
          'پایان باید بعد از شروع باشد.',
          'End must follow start.',
        ),
      );
      return;
    }
    if (type != 'course' && type != 'event' && course == null) {
      setState(() => error = c.tr('درس را انتخاب کنید.', 'Select a course.'));
      return;
    }
    setState(() => saving = true);
    for (final entry in fields.entries) {
      if (entry.key != 'checkText') data[entry.key] = entry.value.text.trim();
    }
    switch (type) {
      case 'course':
        final rawGrade = fields['grade']?.text.trim() ?? '';
        final normalizedGrade = rawGrade
            .replaceAllMapped(
              RegExp('[۰-۹]'),
              (m) => '${'۰۱۲۳۴۵۶۷۸۹'.indexOf(m[0]!)}',
            )
            .replaceAllMapped(
              RegExp('[٠-٩]'),
              (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}',
            )
            .replaceAll('٫', '.')
            .replaceAll(',', '.');
        final parsedGrade = normalizedGrade.isEmpty
            ? null
            : double.tryParse(normalizedGrade);
        data.remove('grade');
        if (parsedGrade != null) {
          data['grade'] = double.parse(parsedGrade.toStringAsFixed(2));
        }
        data.addAll({
          'term': widget.item?.number('term') ?? store.activeId,
          'credits': credits,
          'color': color,
        });
      case 'session':
        data.addAll({
          'course': course,
          'weekday': weekday,
          'startMinute': start,
          'endMinute': end,
          'repeat': weekly,
          'due': due.millisecondsSinceEpoch,
        });
      default:
        data.addAll({
          if (type == 'event')
            'term': widget.item?.number('term') ?? store.activeId
          else
            'course': course,
          'due': due.millisecondsSinceEpoch,
          'reminder': reminder,
          if (type == 'assignment') 'checks': checks(),
        });
        if (type == 'assignment' &&
            data['extended'] is int &&
            (data['extended'] as int) <= (data['due'] as int)) {
          data.remove('extended');
        }
    }
    if (type == 'event') data['category'] ??= 'academic';
    if (kinds.contains(type)) {
      data['createdAt'] ??= DateTime.now().millisecondsSinceEpoch;
    }
    try {
      await store.put(Item(widget.item?.id ?? store.nextId, type, data));
      if (c.mounted) Navigator.pop(c);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = c.tr('ذخیره انجام نشد.', 'Could not save.');
        });
      }
    }
  }

  @override
  void dispose() {
    for (final controller in fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final type = widget.type;
    final courses = c.campus.courses;
    final activity = kinds.contains(type);
    final courseChoices = <Item>[
      ...courses,
      if (course != null &&
          !courses.any((e) => e.id == course) &&
          c.campus.byId(course!) != null)
        c.campus.byId(course!)!,
    ];
    if (course == null && courseChoices.length == 1) {
      course = courseChoices.first.id;
    }
    return Screen(
      TopBar(
        widget.item == null
            ? c.tr('افزودن ${kindLabel(c, type)}', 'Add ${kindLabel(c, type)}')
            : c.tr(
                'ویرایش ${kindLabel(c, type)}',
                'Edit ${kindLabel(c, type)}',
              ),
        '',
        back: true,
      ),
      Form(
        key: form,
        child: Body([
          if (type != 'session')
            field(c, 'title', c.tr('عنوان', 'Title'), required: true),
          if (type != 'course' && type != 'event') ...[
            DropdownButtonFormField<int>(
              initialValue: courseChoices.any((e) => e.id == course)
                  ? course
                  : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: c.tr('درس', 'Course')),
              items: [
                for (final e in courseChoices)
                  DropdownMenuItem(
                    value: e.id,
                    child: Text(e.title(c.fa), overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) => setState(() {
                final oldDefault = c.campus.byId(course ?? -1)?.text('location') ?? '';
                course = value;
                if (type == 'session' && widget.item == null) {
                  final loc = fields['location'];
                  final nextDefault = c.campus.byId(value ?? -1)?.text('location') ?? '';
                  if (loc != null &&
                      (loc.text.trim().isEmpty || loc.text.trim() == oldDefault)) {
                    loc.text = nextDefault;
                  }
                }
              }),
            ),
            const SizedBox(height: 12),
          ],
          if (type == 'course') ...[
            field(c, 'code', c.tr('کد درس', 'Course code'), required: true),
            field(c, 'instructor', c.tr('استاد', 'Instructor')),
            field(
              c,
              'location',
              c.tr('مکان پیش‌فرض کلاس', 'Default classroom'),
            ),
            DropdownButtonFormField<int>(
              initialValue: credits,
              decoration: InputDecoration(
                labelText: c.tr('تعداد واحد', 'Credits'),
              ),
              items: [
                for (var i = 1; i <= 6; i++)
                  DropdownMenuItem(value: i, child: Text(c.num(i))),
              ],
              onChanged: (value) => setState(() => credits = value ?? credits),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextFormField(
                controller: fieldController(
                  'grade',
                  data['grade'] is num
                      ? (data['grade'] as num).toString()
                      : '',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: c.tr(
                    'نمره (۰ تا ۲۰، اختیاری)',
                    'Grade (0–20, optional)',
                  ),
                ),
                validator: (value) {
                  final raw = (value ?? '').trim();
                  if (raw.isEmpty) return null;
                  final normalized = raw
                      .replaceAllMapped(
                        RegExp('[۰-۹]'),
                        (m) => '${'۰۱۲۳۴۵۶۷۸۹'.indexOf(m[0]!)}',
                      )
                      .replaceAllMapped(
                        RegExp('[٠-٩]'),
                        (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}',
                      )
                      .replaceAll('٫', '.')
                      .replaceAll(',', '.');
                  final parsed = double.tryParse(normalized);
                  if (parsed == null || parsed < 0 || parsed > 20) {
                    return c.tr(
                      'نمره باید بین ۰ تا ۲۰ باشد.',
                      'Grade must be between 0 and 20.',
                    );
                  }
                  return null;
                },
              ),
            ),
            Heading(c.tr('رنگ درس', 'Course color')),
            Wrap(
              spacing: 10,
              children: [
                for (final hex in swatches)
                  IconButton.filled(
                    onPressed: () => setState(() => color = hex),
                    tooltip: c.tr(
                      'رنگ ${swatches.indexOf(hex) + 1}',
                      'Color ${swatches.indexOf(hex) + 1}',
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: Color(hex),
                      foregroundColor: Colors.white,
                    ),
                    icon: Icon(
                      color == hex ? Icons.check : Icons.circle,
                      size: color == hex ? 20 : 8,
                    ),
                  ),
              ],
            ),
          ],
          if (type == 'session') ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c.tr('تکرار هفتگی', 'Repeat weekly')),
              value: weekly,
              onChanged: (v) => setState(() => weekly = v),
            ),
            if (weekly)
              DropdownButtonFormField<int>(
                initialValue: weekday,
                decoration: InputDecoration(
                  labelText: c.tr('روز هفته', 'Weekday'),
                ),
                items: [
                  for (final i in [6, 7, 1, 2, 3, 4, 5])
                    DropdownMenuItem(value: i, child: Text(weekdayLabel(c, i))),
                ],
                onChanged: (v) => setState(() => weekday = v ?? weekday),
              )
            else
              dateRow(c, c.tr('تاریخ کلاس', 'Class date')),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              children: [
                OutlinedButton(
                  onPressed: () => time(c, start, (v) => start = v),
                  child: Text(
                    '${c.tr('شروع', 'Start')}  ${c.num(timeLabel(start))}',
                  ),
                ),
                OutlinedButton(
                  onPressed: () => time(c, end, (v) => end = v),
                  child: Text(
                    '${c.tr('پایان', 'End')}  ${c.num(timeLabel(end))}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (activity) ...[
            dateRow(
              c,
              c.tr(
                type == 'assignment' || type == 'project' ? 'مهلت' : 'تاریخ',
                'Date',
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.schedule, size: 17),
                onPressed: () => time(
                  c,
                  due.hour * 60 + due.minute,
                  (v) => due = DateTime(
                    due.year,
                    due.month,
                    due.day,
                    v ~/ 60,
                    v % 60,
                  ),
                ),
                label: Text(c.num(timeLabel(due.hour * 60 + due.minute))),
              ),
            ),
            const SizedBox(height: 12),
            field(c, 'description', c.tr('توضیحات', 'Description'), lines: 3),
            if (type == 'assignment')
              field(
                c,
                'checkText',
                c.tr('سؤال‌ها، هر سؤال در یک خط', 'Questions, one per line'),
                initial: (widget.item?.list('checks') ?? [])
                    .map((x) => x['title'])
                    .join('\n'),
                lines: 4,
              ),
            if (type == 'quiz' || type == 'exam') ...[
              field(c, 'topics', c.tr('محدودهٔ مطالب', 'Topics')),
              field(c, 'seat', c.tr('شماره صندلی', 'Seat number')),
              if (type == 'exam')
                DropdownButtonFormField<String>(
                  initialValue: data['examType'] as String? ?? 'midterm',
                  decoration: InputDecoration(
                    labelText: c.tr('نوع آزمون', 'Exam type'),
                  ),
                  onChanged: (v) => setState(() => data['examType'] = v),
                  items: [
                    DropdownMenuItem(
                      value: 'midterm',
                      child: Text(c.tr('میان‌ترم', 'Midterm')),
                    ),
                    DropdownMenuItem(
                      value: 'final',
                      child: Text(c.tr('پایان‌ترم', 'Final')),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
            ],
            if (type == 'event') ...[
              DropdownButtonFormField<String>(
                initialValue: data['category'] as String? ?? 'academic',
                decoration: InputDecoration(
                  labelText: c.tr('دسته‌بندی', 'Category'),
                ),
                items: [
                  for (final key in eventCategories)
                    DropdownMenuItem(
                      value: key,
                      child: Text(eventCategory(c, key)),
                    ),
                ],
                onChanged: (value) => setState(() => data['category'] = value),
              ),
              const SizedBox(height: 12),
              field(c, 'organizer', c.tr('برگزارکننده', 'Organizer')),
              OutlinedButton.icon(
                onPressed: () async {
                  final photo = await ImagePicker().pickImage(
                    source: ImageSource.gallery,
                    maxWidth: 800,
                    imageQuality: 75,
                  );
                  if (photo != null) {
                    final bytes = await photo.readAsBytes();
                    if (mounted) {
                      setState(() => data['poster'] = base64Encode(bytes));
                    }
                  }
                },
                icon: const Icon(Icons.photo_outlined),
                label: Text(c.tr('انتخاب پوستر', 'Choose poster')),
              ),
              if (data['poster'] is String)
                TextButton(
                  onPressed: () => setState(() => data.remove('poster')),
                  child: Text(c.tr('حذف پوستر', 'Remove poster')),
                ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c.tr('یادآور', 'Reminder')),
              value: reminder,
              onChanged: (v) async {
                final ask = c.campus.notificationPermission;
                if (v && ask != null && !await ask()) {
                  if (c.mounted) {
                    message(
                      c,
                      c.tr(
                        'مجوز اعلان داده نشد.',
                        'Notification permission denied.',
                      ),
                    );
                  }
                  return;
                }
                if (mounted) setState(() => reminder = v);
              },
            ),
            if (reminder)
              DropdownButtonFormField<int>(
                initialValue: data['minutes'] as int? ?? 0,
                decoration: InputDecoration(
                  labelText: c.tr('زمان یادآوری پیش از موعد', 'Remind before'),
                ),
                onChanged: (v) => setState(() {
                  if (v == 0) {
                    data.remove('minutes');
                  } else {
                    data['minutes'] = v;
                  }
                }),
                items: [
                  DropdownMenuItem(
                    value: 0,
                    child: Text(c.tr('پیش‌فرض برنامه', 'App default')),
                  ),
                  for (final i in [15, 30, 60, 1440])
                    DropdownMenuItem(
                      value: i,
                      child: Text(
                        i == 1440
                            ? c.tr('یک روز', 'One day')
                            : c.tr('${c.num(i)} دقیقه', '$i min'),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 12),
          ],
          if (['session', 'event', 'exam', 'quiz'].contains(type))
            field(
              c,
              'location',
              c.tr('مکان', 'Location'),
              initial: type == 'session'
                  ? data['location'] as String? ??
                        c.campus.byId(course ?? -1)?.text('location')
                  : null,
            ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(c).colorScheme.error),
            ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: saving ? null : () => save(c),
            child: Text(c.tr('ذخیره', 'Save')),
          ),
        ]),
      ),
    );
  }
}
