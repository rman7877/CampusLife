import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../data/store.dart';

class CampusScope extends InheritedNotifier<CampusStore> {
  const CampusScope({
    required CampusStore store,
    required super.child,
    super.key,
  }) : super(notifier: store);
  static CampusStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CampusScope>()!.notifier!;
}

String normalizeQuery(String value) => value
    .toLowerCase()
    .replaceAll('ي', 'ی')
    .replaceAll('ك', 'ک')
    .replaceAll('\u200c', ' ')
    .trim();

extension CampusContext on BuildContext {
  CampusStore get campus => CampusScope.of(this);
  bool get fa => campus.fa;
  String tr(String persian, String english) => fa ? persian : english;
  String num(Object value) {
    if (!fa) return '$value';
    return '$value'.replaceAllMapped(
      RegExp('[0-9]'),
      (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)],
    );
  }

  Color get blue => Theme.of(this).colorScheme.primary;
  Color get ink => Theme.of(this).colorScheme.onSurface;
  Color get muted => Theme.of(this).colorScheme.onSurfaceVariant;
  Color get card => Theme.of(this).colorScheme.surface;
  Color get border => Theme.of(this).colorScheme.outlineVariant;
}

String dateLabel(BuildContext c, DateTime day, {bool year = false}) {
  if (!c.fa) {
    return year
        ? MaterialLocalizations.of(c).formatMediumDate(day)
        : MaterialLocalizations.of(c).formatShortMonthDay(day);
  }
  final j = Jalali.fromDateTime(day);
  return c.num('${j.day} ${j.formatter.mN}${year ? ' ${j.year}' : ''}');
}

String timeLabel(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

String weekdayLabel(BuildContext c, int weekday, {bool short = false}) {
  final names = c.fa
      ? (short
            ? ['د', 'س', 'چ', 'پ', 'ج', 'ش', 'ی']
            : [
                'دوشنبه',
                'سه‌شنبه',
                'چهارشنبه',
                'پنجشنبه',
                'جمعه',
                'شنبه',
                'یکشنبه',
              ])
      : (short
            ? ['M', 'T', 'W', 'T', 'F', 'S', 'S']
            : ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']);
  return names[weekday - 1];
}

String weekdayCompact(BuildContext c, int weekday) {
  final names = c.fa
      ? ['۲شنبه', '۳شنبه', '۴شنبه', '۵شنبه', 'جمعه', 'شنبه', '۱شنبه']
      : ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return names[weekday - 1];
}

const kindIcons = {
  'assignment': Icons.assignment_outlined,
  'project': Icons.account_tree_outlined,
  'exam': Icons.school_outlined,
  'quiz': Icons.quiz_outlined,
  'event': Icons.event_outlined,
  'session': Icons.calendar_view_week_outlined,
  'course': Icons.book_outlined,
};

Color kindColor(String type) => switch (type) {
  'project' => const Color(0xff7c3aed),
  'exam' || 'quiz' => const Color(0xffb45309),
  'event' => const Color(0xff0d9488),
  _ => const Color(0xff2563eb),
};

String kindLabel(BuildContext c, String type) => switch (type) {
  'assignment' => c.tr('تمرین', 'Assignment'),
  'project' => c.tr('پروژه', 'Project'),
  'exam' => c.tr('امتحان', 'Exam'),
  'quiz' => c.tr('کوییز', 'Quiz'),
  'event' => c.tr('رویداد', 'Event'),
  'session' => c.tr('کلاس', 'Class'),
  _ => c.tr('درس', 'Course'),
};

String statusLabel(BuildContext c, String status) => switch (status) {
  'done' => c.tr('تکمیل‌شده', 'Completed'),
  'late' => c.tr('دیرکرده', 'Overdue'),
  'extended' => c.tr('تمدید شده', 'Extended'),
  'doing' => c.tr('در حال انجام', 'In progress'),
  _ => c.tr('شروع نشده', 'Not started'),
};

Color statusColor(String status) => switch (status) {
  'done' => const Color(0xff15803d),
  'late' => const Color(0xffb91c1c),
  'extended' => const Color(0xffb45309),
  'doing' => const Color(0xff1d4ed8),
  _ => const Color(0xff475569),
};

ThemeData campusTheme(bool dark, bool fa) {
  final color =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff2563eb),
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: Color(dark ? 0xff8ab4f8 : 0xff2563eb),
        onPrimary: Color(dark ? 0xff10141d : 0xffffffff),
        surface: Color(dark ? 0xff171e2a : 0xffffffff),
        onSurface: Color(dark ? 0xfff1f5f9 : 0xff0f172a),
        onSurfaceVariant: Color(dark ? 0xffa6b5c9 : 0xff526277),
        outlineVariant: Color(dark ? 0xff303b4c : 0xffe2e8f0),
      );
  return ThemeData(
    fontFamily: fa ? 'NotoNaskh' : 'Inter',
    fontFamilyFallback: const ['NotoNaskh', 'Inter'],
    colorScheme: color,
    scaffoldBackgroundColor: Color(dark ? 0xff10141d : 0xfff8fafc),
    useMaterial3: true,
    visualDensity: VisualDensity.standard,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: color.surface,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
  );
}

void push(BuildContext context, Widget route) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => route));

class TopBar extends StatelessWidget {
  const TopBar(
    this.title,
    this.subtitle, {
    this.back = false,
    this.actions = const [],
    super.key,
  });
  final String title, subtitle;
  final bool back;
  final List<Widget> actions;
  @override
  Widget build(BuildContext c) => Container(
    constraints: const BoxConstraints(minHeight: 72),
    decoration: BoxDecoration(
      color: c.card,
      border: Border(bottom: BorderSide(color: c.border)),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
    child: Row(
      children: [
        if (back) const BackButton(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: c.fa ? 18 : 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle.isNotEmpty) Small(subtitle),
            ],
          ),
        ),
        ...actions,
      ],
    ),
  );
}

class Screen extends StatelessWidget {
  const Screen(this.bar, this.body, {super.key});
  final Widget bar, body;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          bar,
          Expanded(child: body),
        ],
      ),
    ),
  );
}

class Body extends StatelessWidget {
  const Body(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext c) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
        children: children,
      ),
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.onTap,
    this.color,
    this.padding = const EdgeInsets.all(13),
    this.radius = 14,
    super.key,
  });
  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsetsGeometry padding;
  final double radius;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: color ?? c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

class Small extends StatelessWidget {
  const Small(this.text, {this.color, super.key});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext c) => Text(
    text,
    style: TextStyle(fontSize: c.fa ? 13 : 11, color: color ?? c.muted),
  );
}

class Heading extends StatelessWidget {
  const Heading(this.text, {this.action, this.onAction, super.key});
  final String text;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(top: 3, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(action!, style: const TextStyle(fontSize: 12)),
          ),
      ],
    ),
  );
}

class CampusBadge extends StatelessWidget {
  const CampusBadge(this.text, this.color, {super.key});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext c) {
    final tone = Theme.of(c).brightness == Brightness.dark
        ? Color.lerp(color, Colors.white, .45)!
        : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .13),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: tone,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class Options extends StatelessWidget {
  const Options({
    required this.labels,
    required this.value,
    required this.onChange,
    this.equal = false,
    super.key,
  });
  final List<String> labels;
  final int value;
  final ValueChanged<int> onChange;
  final bool equal;
  @override
  Widget build(BuildContext c) {
    Widget option(int i) => Semantics(
      selected: i == value,
      button: true,
      child: Material(
        color: i == value ? c.blue : c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: i == value ? c.blue : c.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => onChange(i),
          child: Container(
            constraints: const BoxConstraints(minHeight: 42),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
              horizontal: equal ? 1 : 13,
              vertical: 6,
            ),
            child: Text(
              labels[i],
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: equal ? 11 : 12,
                color: i == value ? Theme.of(c).colorScheme.onPrimary : c.ink,
              ),
            ),
          ),
        ),
      ),
    );
    if (!equal) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 6,
          children: [for (var i = 0; i < labels.length; i++) option(i)],
        ),
      );
    }
    return Row(
      spacing: 5,
      children: [
        for (var i = 0; i < labels.length; i++) Expanded(child: option(i)),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(
    this.label, {
    this.icon = Icons.event_available_outlined,
    super.key,
  });
  final String label;
  final IconData icon;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 14),
    child: Center(
      child: Column(
        children: [
          Icon(icon, color: c.blue, size: 38),
          const SizedBox(height: 7),
          Small(label),
        ],
      ),
    ),
  );
}

Future<bool> confirm(
  BuildContext c,
  String title,
  String description, [
  String? accept,
]) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(description),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(c.tr('انصراف', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(accept ?? c.tr('تأیید', 'Confirm')),
          ),
        ],
      ),
    ) ??
    false;

void message(BuildContext c, String text) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(text)));
