import 'dart:async';

import 'package:flutter/material.dart';

import '../data/store.dart';
import 'common.dart';

class StudyTimerPage extends StatefulWidget {
  const StudyTimerPage({this.courseId, this.activityId, super.key});
  final int? courseId;
  final int? activityId;

  @override
  State<StudyTimerPage> createState() => _StudyTimerPageState();
}

class _StudyTimerPageState extends State<StudyTimerPage> {
  static const presets = [25, 45, 15, 5];
  int presetIndex = 0;
  int remainingSeconds = presets[0] * 60;
  int elapsedSeconds = 0;
  bool running = false;
  int? selectedCourseId;
  bool initializedCourse = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _selectPreset(int index) {
    _timer?.cancel();
    setState(() {
      presetIndex = index;
      remainingSeconds = presets[index] * 60;
      elapsedSeconds = 0;
      running = false;
    });
  }

  void _toggle() {
    if (running) {
      _timer?.cancel();
      setState(() => running = false);
      return;
    }
    if (remainingSeconds <= 0) {
      remainingSeconds = presets[presetIndex] * 60;
      elapsedSeconds = 0;
    }
    setState(() => running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (remainingSeconds <= 1) {
        _timer?.cancel();
        setState(() {
          remainingSeconds = 0;
          elapsedSeconds += 1;
          running = false;
        });
        _logSession(auto: true);
      } else {
        setState(() {
          remainingSeconds -= 1;
          elapsedSeconds += 1;
        });
      }
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      remainingSeconds = presets[presetIndex] * 60;
      elapsedSeconds = 0;
      running = false;
    });
  }

  Future<void> _logSession({bool auto = false}) async {
    final store = context.campus;
    final courseId = selectedCourseId;
    final minutes = elapsedSeconds >= 60 ? elapsedSeconds ~/ 60 : (auto ? presets[presetIndex] : 0);
    if (courseId == null || minutes <= 0) {
      if (!auto && mounted) {
        message(
          context,
          context.tr(
            'حداقل یک دقیقه مطالعه یا یک درس انتخاب کنید.',
            'Select a course and study for at least 1 minute.',
          ),
        );
      }
      return;
    }
    final course = store.byId(courseId);
    if (course == null) return;
    await store.put(
      Item.withData(course, {
        'studyMinutes': course.number('studyMinutes') + minutes,
      }),
    );
    if (!mounted) return;
    setState(() => elapsedSeconds = 0);
    message(
      context,
      context.tr(
        '${context.num(minutes)} دقیقه مطالعه برای ${course.title(context.fa)} ثبت شد.',
        'Logged $minutes min for ${course.title(context.fa)}.',
      ),
    );
  }

  String _formatClock(BuildContext c, int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return c.num('$m:$s');
  }

  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final courses = store.courses;
    final activity = widget.activityId == null ? null : store.byId(widget.activityId!);
    if (!initializedCourse) {
      initializedCourse = true;
      selectedCourseId =
          widget.courseId ??
          (activity != null && activity.number('course') != 0
              ? activity.number('course')
              : (courses.isNotEmpty ? courses.first.id : null));
    }
    if (selectedCourseId != null && !courses.any((e) => e.id == selectedCourseId)) {
      selectedCourseId = courses.isNotEmpty ? courses.first.id : null;
    }
    final selectedCourse = selectedCourseId == null ? null : store.byId(selectedCourseId!);
    final total = presets[presetIndex] * 60;
    final progress = total == 0 ? 0.0 : remainingSeconds / total;

    return Screen(
      TopBar(
        c.tr('تایمر مطالعه', 'Focus timer'),
        activity?.title(c.fa) ??
            c.tr('جلسه تمرکز پومودورو', 'Pomodoro focus session'),
        back: true,
      ),
      Body([
        Options(
          labels: [
            c.tr('۲۵ دقیقه', '25 min'),
            c.tr('۴۵ دقیقه', '45 min'),
            c.tr('۱۵ دقیقه', '15 min'),
            c.tr('۵ دقیقه استراحت', '5 min break'),
          ],
          value: presetIndex,
          onChange: _selectPreset,
          equal: true,
        ),
        const SizedBox(height: 14),
        if (courses.isNotEmpty)
          DropdownButtonFormField<int>(
            initialValue: selectedCourseId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: c.tr('درس مرتبط', 'Course'),
            ),
            items: [
              for (final course in courses)
                DropdownMenuItem(
                  value: course.id,
                  child: Text(course.title(c.fa), overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() => selectedCourseId = v),
          ),
        const SizedBox(height: 14),
        Panel(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                SizedBox(
                  width: 210,
                  height: 210,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.square(
                        dimension: 204,
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 10,
                          backgroundColor: c.border,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              _formatClock(c, remainingSeconds),
                              style: const TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Small(
                            running
                                ? c.tr('در حال تمرکز...', 'Focusing...')
                                : elapsedSeconds > 0
                                ? c.tr('متوقف شده', 'Paused')
                                : c.tr('آماده شروع', 'Ready'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: _toggle,
                      icon: Icon(running ? Icons.pause : Icons.play_arrow),
                      label: Text(
                        running
                            ? c.tr('توقف موقت', 'Pause')
                            : c.tr('شروع', 'Start'),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _reset,
                      icon: const Icon(Icons.refresh),
                      label: Text(c.tr('بازنشانی', 'Reset')),
                    ),
                    if (selectedCourse != null && elapsedSeconds >= 60)
                      FilledButton.tonalIcon(
                        onPressed: () => _logSession(),
                        icon: const Icon(Icons.bookmark_added_outlined),
                        label: Text(c.tr('ثبت زمان مطالعه', 'Log study time')),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (selectedCourse != null)
          Panel(
            color: Color.alphaBlend(c.blue.withValues(alpha: .06), c.card),
            child: Row(
              spacing: 10,
              children: [
                Icon(Icons.timer_outlined, color: c.blue),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedCourse.title(c.fa),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Small(
                        c.tr(
                          'مجموع مطالعه ثبت‌شده: ${c.num(selectedCourse.number('studyMinutes'))} دقیقه',
                          'Total logged study: ${selectedCourse.number('studyMinutes')} min',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ]),
    );
  }
}
