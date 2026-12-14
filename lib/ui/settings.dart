import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';

import '../data/store.dart';
import 'academic.dart';
import 'calendar_grid.dart';
import 'common.dart';
import 'planner.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({required this.requestNotifications, super.key});
  final Future<bool> Function() requestNotifications;

  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final p = store.settings;
    final photo = p['photo'] as String?;
    final theme = const [
      'light',
      'dark',
      'system',
    ].indexOf(p['theme'] as String? ?? 'light');
    final lock = p['lock'] as String? ?? 'off';
    final faculty = (p[c.fa ? 'faculty' : 'facultyEn'] as String? ?? '').trim();
    return Column(
      children: [
        TopBar(
          c.tr('پروفایل دانشجو', 'Student profile'),
          c.tr(
            'اطلاعات تحصیلی و ترجیحات',
            'Academic information and preferences',
          ),
        ),
        Expanded(
          child: Body([
            Panel(
              onTap: () => push(c, const EditProfile()),
              child: Row(
                spacing: 12,
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: c.blue.withValues(alpha: .13),
                    foregroundImage: photo == null
                        ? null
                        : MemoryImage(base64Decode(photo)),
                    child: Icon(Icons.person_outline, color: c.blue),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (p[c.fa ? 'name' : 'nameEn'] as String? ?? ''),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Small(
                          '${c.fa ? (p['major'] ?? '') : (p['majorEn'] ?? 'Computer Engineering')} • ${c.tr('معدل', 'GPA')} ${c.num(p['gpa'] ?? '—')}',
                        ),
                        if (faculty.isNotEmpty) Small(faculty),
                        if ((p['student'] as String? ?? '').isNotEmpty)
                          Small(
                            c.tr(
                              'شمارهٔ دانشجویی: ${c.num(p['student']!)}',
                              'Student ID: ${p['student']}',
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(Icons.edit_outlined, size: 18, color: c.blue),
                ],
              ),
            ),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Heading(c.tr('پوسته ظاهری', 'Appearance')),
                  Options(
                    labels: [
                      c.tr('روشن', 'Light'),
                      c.tr('تاریک', 'Dark'),
                      c.tr('سیستم', 'System'),
                    ],
                    value: theme,
                    onChange: (i) => store.updateSettings({
                      'theme': ['light', 'dark', 'system'][i],
                    }),
                    equal: true,
                  ),
                ],
              ),
            ),
            _option(
              c,
              Icons.school_outlined,
              c.tr('مدیریت نیم‌سال‌ها', 'Manage semesters'),
              store.byId(store.activeId)?.title(c.fa) ??
                  c.tr('بدون نیم‌سال فعال', 'No active semester'),
              () => push(c, const SemestersPage()),
            ),
            _option(
              c,
              Icons.language,
              c.tr('زبان و تقویم', 'Language and calendar'),
              c.tr('فارسی • تقویم شمسی', 'English • Gregorian calendar'),
              () => push(c, const LanguagePage()),
            ),
            _option(
              c,
              Icons.storage_outlined,
              c.tr('پشتیبان‌گیری', 'Backup'),
              c.tr('پشتیبان و بازیابی', 'Export and restore'),
              () => push(c, const BackupPage()),
            ),
            _option(
              c,
              Icons.notifications_none,
              c.tr('اعلان‌ها', 'Notifications'),
              c.tr('یادآورهای محلی', 'Local reminders'),
              () => push(c, const NotificationCenter()),
            ),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: p['notifications'] == true,
                    title: Text(
                      c.tr('اعلان یادآورها', 'Reminder notifications'),
                    ),
                    onChanged: (v) async {
                      if (v && !await requestNotifications()) {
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
                      await store.updateSettings({'notifications': v});
                    },
                  ),
                  DropdownButtonFormField<int>(
                    initialValue: p['minutes'] as int? ?? 60,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: c.tr(
                        'زمان پیش‌فرض یادآوری',
                        'Default reminder lead time',
                      ),
                    ),
                    items: [
                      for (final m in [15, 30, 60, 1440])
                        DropdownMenuItem(
                          value: m,
                          child: Text(
                            m == 1440
                                ? c.tr('یک روز', 'One day')
                                : c.tr('${c.num(m)} دقیقه', '$m minutes'),
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) store.updateSettings({'minutes': v});
                    },
                  ),
                ],
              ),
            ),
            Heading(c.tr('امنیت و ورود', 'Security and access')),
            Panel(
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(Icons.dialpad_outlined, color: c.blue),
                    title: Text(c.tr('قفل با پین ۴ رقمی', '4-digit PIN lock')),
                    value: lock == 'pin',
                    onChanged: (enabled) async {
                      if (!enabled) {
                        await store.updateSettings({
                          'lock': 'off',
                          'pinHash': null,
                        });
                        return;
                      }
                      final pin = await _pickPin(c);
                      if (pin != null && c.mounted) {
                        await store.updateSettings({
                          'lock': 'pin',
                          'pinHash': hashPin(pin),
                        });
                        if (c.mounted) {
                          message(
                            c,
                            c.tr('قفل پین ۴ رقمی فعال شد.', '4-digit PIN lock enabled.'),
                          );
                        }
                      }
                    },
                  ),
                  _lockRow(
                    c,
                    lock,
                    'device',
                    Icons.pin_outlined,
                    c.tr('قفل با رمز دستگاه', 'Device PIN lock'),
                  ),
                  _lockRow(
                    c,
                    lock,
                    'bio',
                    Icons.fingerprint,
                    c.tr('قفل بیومتریک', 'Biometric lock'),
                  ),
                ],
              ),
            ),
          ]),
        ),
      ],
    );
  }

  Widget _lockRow(
    BuildContext c,
    String current,
    String mode,
    IconData icon,
    String label,
  ) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    secondary: Icon(icon, color: c.blue),
    title: Text(label),
    value: current == mode,
    onChanged: (enabled) async {
      final store = c.campus;
      if (!enabled) {
        await store.updateSettings({'lock': 'off', 'pinHash': null});
        return;
      }
      try {
        final auth = LocalAuthentication();
        if (mode == 'bio' && (await auth.getAvailableBiometrics()).isEmpty) {
          if (c.mounted) {
            message(
              c,
              c.tr(
                'ابتدا اثر انگشت را در تنظیمات دستگاه ثبت کنید.',
                'Enroll a fingerprint in device settings first.',
              ),
            );
          }
          return;
        }
        if (!c.mounted) return;
        if (await auth.authenticate(
          localizedReason: c.tr(
            'برای قفل کمپس‌لایف تأیید کنید.',
            'Verify to enable CampusLife locking.',
          ),
          biometricOnly: mode == 'bio',
        )) {
          await store.updateSettings({'lock': mode, 'pinHash': null});
        }
      } catch (_) {
        if (c.mounted) {
          message(
            c,
            c.tr(
              'قفل دستگاه را در تنظیمات اندروید فعال کنید.',
              'Set a screen lock in Android settings.',
            ),
          );
        }
      }
    },
  );

  Future<String?> _pickPin(BuildContext c) => showDialog<String>(
    context: c,
    builder: (_) => const _PinSetupDialog(),
  );

  Widget _option(
    BuildContext c,
    IconData icon,
    String title,
    String state,
    VoidCallback onTap,
  ) => Panel(
    onTap: onTap,
    child: Row(
      spacing: 9,
      children: [
        Icon(icon, color: c.blue, size: 20),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Flexible(child: Small(state)),
        Icon(c.fa ? Icons.chevron_left : Icons.chevron_right, size: 17),
      ],
    ),
  );
}

class EditProfile extends StatefulWidget {
  const EditProfile({super.key});
  @override
  State<EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<EditProfile> {
  final fields = <String, TextEditingController>{};
  late String? photo = context.campus.settings['photo'] as String?;
  @override
  void dispose() {
    for (final f in fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final labels = {
      'name': c.tr('نام', 'Name'),
      'nameEn': c.tr('نام انگلیسی', 'English name'),
      'major': c.tr('رشته', 'Major (Persian)'),
      'majorEn': c.tr('رشته به انگلیسی', 'Major (English)'),
      'faculty': c.tr('دانشکده', 'Faculty (Persian)'),
      'facultyEn': c.tr('دانشکده به انگلیسی', 'Faculty (English)'),
      'student': c.tr('شمارهٔ دانشجویی', 'Student ID'),
      'gpa': c.tr('معدل', 'GPA'),
    };
    return Screen(
      TopBar(c.tr('ویرایش پروفایل', 'Edit profile'), '', back: true),
      Body([
        OutlinedButton.icon(
          icon: const Icon(Icons.photo_outlined),
          label: Text(c.tr('انتخاب تصویر پروفایل', 'Choose profile photo')),
          onPressed: () async {
            final pick = await ImagePicker().pickImage(
              source: ImageSource.gallery,
              maxWidth: 400,
              imageQuality: 76,
            );
            if (pick != null) {
              final bytes = await pick.readAsBytes();
              if (mounted) setState(() => photo = base64Encode(bytes));
            }
          },
        ),
        if (photo != null) ...[
          CircleAvatar(
            radius: 36,
            foregroundImage: MemoryImage(base64Decode(photo!)),
          ),
          TextButton(
            onPressed: () => setState(() => photo = null),
            child: Text(c.tr('حذف تصویر', 'Remove photo')),
          ),
        ],
        const SizedBox(height: 10),
        for (final e in labels.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 11),
            child: TextField(
              controller: fields.putIfAbsent(
                e.key,
                () => TextEditingController(
                  text: store.settings[e.key] as String?,
                ),
              ),
              decoration: InputDecoration(labelText: e.value),
              keyboardType: e.key == 'gpa' || e.key == 'student'
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
            ),
          ),
        FilledButton(
          onPressed: () async {
            if (fields['name']!.text.trim().isEmpty) {
              message(c, c.tr('نام را وارد کنید.', 'Enter a name.'));
              return;
            }
            await store.updateSettings({
              'photo': photo,
              for (final field in fields.entries)
                field.key: field.value.text.trim(),
            });
            if (c.mounted) Navigator.pop(c);
          },
          child: Text(c.tr('ذخیره', 'Save')),
        ),
      ]),
    );
  }
}

class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});
  @override
  Widget build(BuildContext c) => Screen(
    TopBar(c.tr('زبان و تقویم', 'Language and calendar'), '', back: true),
    Body([
      for (final (code, title, description) in [
        ('fa', 'فارسی', 'تقویم شمسی • راست‌چین'),
        ('en', 'English', 'Gregorian • Left to right'),
      ])
        Panel(
          onTap: () => c.campus.updateSettings({'language': code}),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text(title), Small(description)],
                ),
              ),
              Icon(
                (c.fa ? 'fa' : 'en') == code
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: c.blue,
              ),
            ],
          ),
        ),
      DropdownButtonFormField<int>(
        initialValue: c.campus.settings['weekStart'] as int? ?? 0,
        decoration: InputDecoration(
          labelText: c.tr('روز آغاز هفته', 'Week starts on'),
        ),
        onChanged: (v) =>
            c.campus.updateSettings({'weekStart': v == 0 ? null : v}),
        items: [
          DropdownMenuItem(
            value: 0,
            child: Text(c.tr('پیش‌فرض زبان', 'Language default')),
          ),
          for (final i in [DateTime.saturday, DateTime.sunday, DateTime.monday])
            DropdownMenuItem(value: i, child: Text(weekdayLabel(c, i))),
        ],
      ),
    ]),
  );
}

class SemestersPage extends StatelessWidget {
  const SemestersPage({super.key});
  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final active = store.byId(store.activeId);
    final activeCredits = store.courses.fold<int>(
      0,
      (sum, e) => sum + e.number('credits'),
    );
    final archived = store
        .of('semester')
        .where((s) => s.id != store.activeId)
        .toList()
        .reversed;
    return Screen(
      TopBar(
        c.tr('مدیریت نیم‌سال‌ها', 'Manage semesters'),
        c.tr('آرشیو و ترم جدید', 'Archive and start a term'),
        back: true,
      ),
      Body([
        if (active != null)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        active.title(c.fa),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    CampusBadge(c.tr('ترم جاری', 'Active'), c.blue),
                  ],
                ),
                Small(
                  '${dateLabel(c, active.date('start'))} – ${dateLabel(c, active.date('end'))}',
                ),
                Small(
                  [
                    c.tr(
                      '${c.num(store.courses.length)} درس • ${c.num(activeCredits)} واحد',
                      '${store.courses.length} courses • $activeCredits credits',
                    ),
                    if (store.computedGpaFor(store.activeId) != null)
                      c.tr(
                        'معدل ${c.num(store.computedGpaFor(store.activeId)!.toStringAsFixed(2))}',
                        'GPA ${store.computedGpaFor(store.activeId)!.toStringAsFixed(2)}',
                      ),
                  ].join(' • '),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    if (store.courses.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => push(c, const GpaCalculatorPage()),
                        icon: const Icon(Icons.calculate_outlined, size: 17),
                        label: Text(c.tr('محاسبه‌گر معدل', 'GPA calculator')),
                      ),
                    OutlinedButton(
                      onPressed: () async {
                        if (await confirm(
                          c,
                          c.tr('اتمام نیم‌سال', 'Archive semester'),
                          c.tr(
                            'فعالیت‌ها در آرشیو همین ترم باقی می‌مانند.',
                            'All activities will stay in this semester’s archive.',
                          ),
                          c.tr('آرشیو', 'Archive'),
                        )) {
                          await store.updateSettings({'active': 0});
                        }
                      },
                      child: Text(c.tr('اتمام نیم‌سال', 'Archive semester')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        Heading(c.tr('ترم‌های پیشین', 'Previous semesters')),
        if (archived.isEmpty)
          EmptyState(c.tr('ترم آرشیوشده‌ای نیست.', 'No archived semesters.')),
        for (final term in archived)
          Builder(
            builder: (context) {
              final termCourses = store.coursesFor(term.id);
              final termCredits = termCourses.fold<int>(
                0,
                (sum, e) => sum + e.number('credits'),
              );
              final computedGpa = store.computedGpaFor(term.id);
              final gpa = computedGpa != null
                  ? computedGpa.toStringAsFixed(2)
                  : term.text('gpa');
              return Panel(
                onTap: () => push(c, _ArchivedTerm(term.id)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      term.title(c.fa),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Small(
                      [
                        if (gpa.isNotEmpty)
                          c.tr('معدل ${c.num(gpa)}', 'GPA $gpa'),
                        if (termCourses.isNotEmpty)
                          c.tr(
                            '${c.num(termCourses.length)} درس • ${c.num(termCredits)} واحد',
                            '${termCourses.length} courses • $termCredits cr',
                          ),
                        dateLabel(c, term.date('end')),
                      ].join(' • '),
                    ),
                  ],
                ),
              );
            },
          ),
        FilledButton.tonalIcon(
          icon: const Icon(Icons.add),
          onPressed: () async {
            if (active != null &&
                !await confirm(
                  c,
                  c.tr('نیم‌سال جدید', 'New semester'),
                  c.tr(
                    'با ایجاد نیم‌سال جدید، نیم‌سال فعلی آرشیو می‌شود.',
                    'Creating a new semester archives the current semester.',
                  ),
                )) {
              return;
            }
            if (c.mounted) push(c, const _NewSemester());
          },
          label: Text(c.tr('ایجاد نیم‌سال جدید', 'Create semester')),
        ),
      ]),
    );
  }
}

class GpaCalculatorPage extends StatefulWidget {
  const GpaCalculatorPage({super.key});
  @override
  State<GpaCalculatorPage> createState() => _GpaCalculatorPageState();
}

class _GpaCalculatorPageState extends State<GpaCalculatorPage> {
  final controllers = <int, TextEditingController>{};
  bool saving = false;

  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? _parseGrade(String raw) {
    final clean = raw
        .trim()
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
    if (clean.isEmpty) return null;
    final val = double.tryParse(clean);
    if (val == null || val < 0 || val > 20) return null;
    return val;
  }

  double? _previewGpa(List<Item> courses) {
    var sum = 0.0;
    var credits = 0;
    for (final course in courses) {
      final ctrl = controllers[course.id];
      final grade = ctrl == null
          ? (course.data['grade'] is num
                ? (course.data['grade'] as num).toDouble()
                : null)
          : _parseGrade(ctrl.text);
      if (grade == null) continue;
      final cr = course.number('credits');
      final w = cr > 0 ? cr : 1;
      sum += grade * w;
      credits += w;
    }
    if (credits == 0) return null;
    return sum / credits;
  }

  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final courses = store.courses;
    final preview = _previewGpa(courses);
    return Screen(
      TopBar(
        c.tr('محاسبه‌گر معدل ترم', 'Term GPA calculator'),
        store.byId(store.activeId)?.title(c.fa) ?? '',
        back: true,
      ),
      Body([
        Panel(
          color: Color.alphaBlend(c.blue.withValues(alpha: .07), c.card),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Small(c.tr('معدل وزنی پیش‌بینی‌شده', 'Weighted GPA preview')),
                    Text(
                      preview == null ? '—' : c.num(preview.toStringAsFixed(2)),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: c.blue,
                      ),
                    ),
                  ],
                ),
              ),
              CampusBadge(
                c.tr(
                  '${c.num(courses.fold<int>(0, (s, e) => s + e.number('credits')))} واحد',
                  '${courses.fold<int>(0, (s, e) => s + e.number('credits'))} credits',
                ),
                c.blue,
              ),
            ],
          ),
        ),
        if (courses.isEmpty)
          EmptyState(c.tr('درسی در این ترم ثبت نشده است.', 'No active courses.')),
        for (final course in courses)
          Panel(
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        course.title(c.fa),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Small(
                        c.tr(
                          '${c.num(course.number('credits'))} واحد • ${course.text('code')}',
                          '${course.number('credits')} cr • ${course.text('code')}',
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: TextField(
                    controller: controllers.putIfAbsent(
                      course.id,
                      () => TextEditingController(
                        text: course.data['grade'] is num
                            ? (course.data['grade'] as num).toString()
                            : '',
                      ),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.center,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: c.tr('نمره', 'Grade'),
                      hintText: '0-20',
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (courses.isNotEmpty)
          FilledButton(
            onPressed: saving
                ? null
                : () async {
                    for (final course in courses) {
                      final raw = controllers[course.id]?.text.trim() ?? '';
                      if (raw.isNotEmpty && _parseGrade(raw) == null) {
                        message(
                          c,
                          c.tr(
                            'نمرهٔ واردشده باید بین ۰ تا ۲۰ باشد.',
                            'Grades must be between 0 and 20.',
                          ),
                        );
                        return;
                      }
                    }
                    setState(() => saving = true);
                    for (final course in courses) {
                      final grade = _parseGrade(
                        controllers[course.id]?.text ?? '',
                      );
                      final nextData = Map<String, dynamic>.from(course.data);
                      if (grade == null) {
                        nextData.remove('grade');
                      } else {
                        nextData['grade'] = double.parse(
                          grade.toStringAsFixed(2),
                        );
                      }
                      await store.put(Item(course.id, course.type, nextData));
                    }
                    if (c.mounted) {
                      message(
                        c,
                        c.tr('نمرات و معدل ترم ذخیره شد.', 'Grades saved.'),
                      );
                      Navigator.pop(c);
                    }
                  },
            child: Text(c.tr('ذخیره نمرات', 'Save grades')),
          ),
      ]),
    );
  }
}

class _ArchivedTerm extends StatelessWidget {
  const _ArchivedTerm(this.id);
  final int id;
  @override
  Widget build(BuildContext c) {
    final courses = c.campus.coursesFor(id);
    return Screen(
      TopBar(
        c.campus.byId(id)?.title(c.fa) ?? '',
        c.tr('آرشیو نیم‌سال', 'Semester archive'),
        back: true,
      ),
      Body([
        if (courses.isEmpty) EmptyState(c.tr('درسی ثبت نشده.', 'No courses.')),
        for (final e in courses) CourseCard(e),
        for (final e
            in c.campus.of('event').where((e) => e.number('term') == id))
          ActivityCard(e),
      ]),
    );
  }
}

class _NewSemester extends StatefulWidget {
  const _NewSemester();
  @override
  State<_NewSemester> createState() => _NewSemesterState();
}

class _NewSemesterState extends State<_NewSemester> {
  final name = TextEditingController();
  DateTime start = dayOnly(DateTime.now());
  late DateTime end = daysFrom(start, 120);
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Screen(
    TopBar(c.tr('نیم‌سال جدید', 'New semester'), '', back: true),
    Body([
      TextField(
        controller: name,
        decoration: InputDecoration(
          labelText: c.tr('نام نیم‌سال', 'Semester name'),
        ),
      ),
      const SizedBox(height: 12),
      for (final isStart in [true, false])
        OutlinedButton(
          onPressed: () async {
            final result = await pickDay(c, isStart ? start : end);
            if (result != null && mounted) {
              setState(() {
                if (isStart) {
                  start = result;
                } else {
                  end = result;
                }
              });
            }
          },
          child: Text(
            '${isStart ? c.tr('شروع', 'Start') : c.tr('پایان', 'End')} • ${dateLabel(c, isStart ? start : end, year: true)}',
          ),
        ),
      FilledButton(
        onPressed: () async {
          if (name.text.trim().isEmpty || end.isBefore(start)) {
            message(
              c,
              c.tr(
                'نام و بازهٔ درست را وارد کنید.',
                'Enter a name and valid date range.',
              ),
            );
            return;
          }
          await c.campus.newSemester(name.text.trim(), start, end);
          if (c.mounted) Navigator.pop(c);
        },
        child: Text(c.tr('ایجاد نیم‌سال', 'Create semester')),
      ),
    ]),
  );
}

class BackupPage extends StatelessWidget {
  const BackupPage({super.key});
  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final bytes = Uint8List.fromList(utf8.encode(store.export()));
    final courseCount = store.of('course').length;
    final activityCount = store.items
        .where(
          (i) => [
            'assignment',
            'project',
            'exam',
            'quiz',
            'event',
          ].contains(i.type),
        )
        .length;
    return Screen(
      TopBar(
        c.tr('مدیریت داده‌ها', 'Data management'),
        c.tr('ذخیره‌سازی آفلاین SQLite', 'Offline SQLite storage'),
        back: true,
      ),
      Body([
        Panel(
          color: Color.alphaBlend(c.blue.withValues(alpha: .08), c.card),
          child: Row(
            spacing: 9,
            children: [
              Icon(Icons.privacy_tip_outlined, color: c.blue),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.tr('حریم خصوصی محلی', 'Local privacy'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Small(
                      c.tr(
                        'تمام داده‌ها روی گوشی شما ذخیره می‌شوند.',
                        'All data is stored on this device.',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Heading(c.tr('وضعیت حافظه', 'Storage')),
              Small(
                c.tr(
                  '${c.num(courseCount)} درس • ${c.num(activityCount)} فعالیت • ${c.num(store.items.length)} رکورد کل (${c.num((bytes.length / 1024).toStringAsFixed(1))} کیلوبایت)',
                  '$courseCount courses • $activityCount activities • ${store.items.length} records (${(bytes.length / 1024).toStringAsFixed(1)} KB)',
                ),
              ),
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Heading(c.tr('خروجی پشتیبان', 'Export backup')),
              FilledButton.icon(
                icon: const Icon(Icons.download_outlined),
                label: Text(c.tr('دریافت فایل JSON', 'Save JSON file')),
                onPressed: () async {
                  try {
                    final result = await FilePicker.saveFile(
                      fileName: 'campuslife-backup.json',
                      bytes: bytes,
                    );
                    if (result != null && c.mounted) {
                      message(
                        c,
                        c.tr('فایل پشتیبان ذخیره شد.', 'Backup saved.'),
                      );
                    }
                  } catch (_) {
                    if (c.mounted) {
                      message(
                        c,
                        c.tr(
                          'ذخیرهٔ پشتیبان انجام نشد.',
                          'Cannot save backup.',
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Heading(c.tr('بازیابی اطلاعات', 'Restore backup')),
              OutlinedButton.icon(
                icon: const Icon(Icons.upload_file_outlined),
                label: Text(c.tr('انتخاب فایل JSON', 'Choose JSON file')),
                onPressed: () async {
                  try {
                    final files = await FilePicker.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['json'],
                    );
                    if (files.isEmpty || !c.mounted) return;
                    final data = await files.single.readAsBytes();
                    if (!c.mounted) return;
                    if (!await confirm(
                          c,
                          c.tr('بازیابی پشتیبان', 'Restore backup'),
                          c.tr(
                            'فایل انتخاب‌شده جایگزین داده‌های فعلی می‌شود.',
                            'The selected backup replaces current data.',
                          ),
                        ) ||
                        !c.mounted) {
                      return;
                    }
                    await store.restore(utf8.decode(data));
                    if (c.mounted) {
                      message(c, c.tr('بازیابی انجام شد.', 'Backup restored.'));
                    }
                  } catch (_) {
                    if (c.mounted) {
                      message(
                        c,
                        c.tr(
                          'فایل پشتیبان معتبر نیست.',
                          'Invalid backup file.',
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

class _PinSetupDialog extends StatefulWidget {
  const _PinSetupDialog();

  @override
  State<_PinSetupDialog> createState() => _PinSetupDialogState();
}

class _PinSetupDialogState extends State<_PinSetupDialog> {
  final first = TextEditingController();
  final confirmPin = TextEditingController();
  String? error;

  @override
  void dispose() {
    first.dispose();
    confirmPin.dispose();
    super.dispose();
  }

  String _asciiDigits(String raw) => raw
      .trim()
      .replaceAllMapped(
        RegExp('[۰-۹]'),
        (m) => '${'۰۱۲۳۴۵۶۷۸۹'.indexOf(m[0]!)}',
      )
      .replaceAllMapped(
        RegExp('[٠-٩]'),
        (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}',
      );

  @override
  Widget build(BuildContext c) => AlertDialog(
    title: Text(c.tr('تنظیم پین ۴ رقمی', 'Set 4-digit PIN')),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: first,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 4,
            decoration: InputDecoration(
              labelText: c.tr('پین ۴ رقمی', '4-digit PIN'),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: confirmPin,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 4,
            decoration: InputDecoration(
              labelText: c.tr('تکرار پین', 'Confirm PIN'),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Small(
                error!,
                color: Theme.of(c).colorScheme.error,
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(c),
        child: Text(c.tr('انصراف', 'Cancel')),
      ),
      FilledButton(
        onPressed: () {
          final a = _asciiDigits(first.text);
          final b = _asciiDigits(confirmPin.text);
          if (!RegExp(r'^\d{4}$').hasMatch(a)) {
            setState(
              () => error = c.tr(
                'پین باید دقیقاً ۴ رقم باشد.',
                'PIN must be 4 digits.',
              ),
            );
            return;
          }
          if (a != b) {
            setState(
              () => error = c.tr(
                'پین‌ها با هم مطابقت ندارند.',
                'PINs do not match.',
              ),
            );
            return;
          }
          Navigator.pop(c, a);
        },
        child: Text(c.tr('ذخیره', 'Save')),
      ),
    ],
  );
}
