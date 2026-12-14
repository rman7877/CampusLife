import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'store.dart';

class Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void> _pending = Future.value();

  Future<void> init() async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_reminder'),
      ),
    );
  }

  Future<bool> permission() async =>
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission() ??
      true;

  void reschedule(CampusStore store) {
    _pending = _pending
        .then((_) async {
          final previouslyScheduled = await _plugin
              .pendingNotificationRequests();
          for (final entry in previouslyScheduled) {
            await _plugin.cancel(id: entry.id);
          }
          if (store.settings['notifications'] != true) return;
          final now = DateTime.now();
          final base = store.settings['minutes'] as int? ?? 60;
          Future<void> schedule(
            int id,
            String title,
            DateTime due,
            int minutes,
          ) async {
            final time = due.subtract(Duration(minutes: minutes)).toUtc();
            if (!time.isAfter(now)) return;
            await _plugin.zonedSchedule(
              id: id,
              title: title,
              body: store.fa ? 'یادآور کمپس‌لایف' : 'CampusLife reminder',
              scheduledDate: tz.TZDateTime.from(time, tz.UTC),
              notificationDetails: const NotificationDetails(
                android: AndroidNotificationDetails(
                  'campus-reminders',
                  'CampusLife reminders',
                  importance: Importance.high,
                ),
              ),
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            );
          }

          for (final activity in store.activities.where(
            (a) => !a.done && a.data['reminder'] == true,
          )) {
            if (activity.type == 'project' &&
                activity.list('phases').isNotEmpty) {
              var index = 0;
              for (final phase in activity.list('phases').take(100)) {
                index++;
                if (phase['done'] != true) {
                  await schedule(
                    activity.id * 101 + index,
                    phase['title'] as String,
                    DateTime.fromMillisecondsSinceEpoch(phase['due'] as int),
                    activity.data['minutes'] as int? ?? base,
                  );
                }
              }
            } else {
              await schedule(
                activity.id * 101,
                activity.title(store.fa),
                activity.deadline,
                activity.data['minutes'] as int? ?? base,
              );
            }
          }
        })
        .catchError((Object _) {});
  }
}
