import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';

import 'common.dart';

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime daysFrom(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

DateTime monthStart(DateTime date, bool fa) {
  final j = Jalali.fromDateTime(date);
  return fa
      ? Jalali(j.year, j.month).toDateTime()
      : DateTime(date.year, date.month);
}

DateTime shiftMonth(DateTime start, int delta, bool fa) {
  if (!fa) return DateTime(start.year, start.month + delta);
  final j = Jalali.fromDateTime(start);
  final offset = j.year * 12 + j.month - 1 + delta;
  return Jalali(offset ~/ 12, offset % 12 + 1).toDateTime();
}

String monthTitle(BuildContext c, DateTime date) {
  if (!c.fa) return MaterialLocalizations.of(c).formatMonthYear(date);
  final j = Jalali.fromDateTime(date);
  return c.num('${j.formatter.mN} ${j.year}');
}

class CalendarGrid extends StatelessWidget {
  const CalendarGrid({
    required this.start,
    required this.selected,
    required this.onSelect,
    this.week = false,
    this.markers,
    super.key,
  });
  final DateTime start, selected;
  final ValueChanged<DateTime> onSelect;
  final bool week;
  final List<Color> Function(DateTime)? markers;
  @override
  Widget build(BuildContext c) {
    final first = c.campus.weekStart;
    final end = shiftMonth(start, 1, c.fa);
    final offset = (start.weekday - first + 7) % 7;
    final from = daysFrom(start, -offset);
    final monthCount = c.fa
        ? Jalali.fromDateTime(start).monthLength
        : DateTime(start.year, start.month + 1, 0).day;
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Small(
                    weekdayLabel(c, (first + i - 1) % 7 + 1, short: true),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (
          var row = 0;
          row < (week ? 1 : (monthCount + offset + 6) ~/ 7);
          row++
        )
          Row(
            children: [
              for (var i = row * 7; i < row * 7 + 7; i++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final d = daysFrom(from, i);
                      final inMonth =
                          week || (!d.isBefore(start) && d.isBefore(end));
                      final active = DateUtils.isSameDay(d, selected);
                      final today = DateUtils.isSameDay(d, DateTime.now());
                      final dots = markers?.call(d).take(3) ?? [];
                      final count = c.fa ? Jalali.fromDateTime(d).day : d.day;
                      return Semantics(
                        label: dateLabel(c, d, year: true),
                        selected: active,
                        button: true,
                        child: InkWell(
                          onTap: () => onSelect(d),
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            height: 42,
                            margin: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: active ? c.blue : Colors.transparent,
                              border: today && !active
                                  ? Border.all(color: c.blue)
                                  : null,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  c.num(count),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: active
                                        ? Theme.of(c).colorScheme.onPrimary
                                        : inMonth
                                        ? c.ink
                                        : c.muted.withValues(alpha: .55),
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  spacing: 3,
                                  children: [
                                    for (final color in dots)
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: active ? Colors.white : color,
                                        ),
                                        child: const SizedBox.square(
                                          dimension: 4,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class MonthHeader extends StatelessWidget {
  const MonthHeader(
    this.title, {
    required this.previous,
    required this.next,
    super.key,
  });
  final String title;
  final VoidCallback previous, next;
  @override
  Widget build(BuildContext c) => Row(
    children: [
      IconButton(
        icon: Icon(c.fa ? Icons.chevron_right : Icons.chevron_left),
        onPressed: previous,
        tooltip: c.tr('بازهٔ قبل', 'Previous period'),
      ),
      Expanded(
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      IconButton(
        icon: Icon(c.fa ? Icons.chevron_left : Icons.chevron_right),
        onPressed: next,
        tooltip: c.tr('بازهٔ بعد', 'Next period'),
      ),
    ],
  );
}

Future<DateTime?> pickDay(BuildContext c, DateTime initial) =>
    showDialog<DateTime>(context: c, builder: (_) => _DayPicker(initial));

class _DayPicker extends StatefulWidget {
  const _DayPicker(this.initial);
  final DateTime initial;
  @override
  State<_DayPicker> createState() => _DayPickerState();
}

class _DayPickerState extends State<_DayPicker> {
  late DateTime selected = widget.initial;
  DateTime? month;
  @override
  Widget build(BuildContext c) {
    final start = month ?? monthStart(selected, c.fa);
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      title: Text(c.tr('انتخاب تاریخ', 'Select date')),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            children: [
              MonthHeader(
                monthTitle(c, start),
                previous: () =>
                    setState(() => month = shiftMonth(start, -1, c.fa)),
                next: () => setState(() => month = shiftMonth(start, 1, c.fa)),
              ),
              CalendarGrid(
                start: start,
                selected: selected,
                onSelect: (day) => setState(() {
                  selected = day;
                  month = monthStart(day, c.fa);
                }),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: Text(c.tr('انصراف', 'Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, selected),
          child: Text(c.tr('انتخاب', 'Select')),
        ),
      ],
    );
  }
}
