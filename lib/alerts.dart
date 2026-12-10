import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import 'journal.dart';

class Alerts {
  static final plugin = FlutterLocalNotificationsPlugin();
  static Future<void> init() async {
    zones.initializeTimeZones();
    tz.setLocalLocation(
      tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier),
    );
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }

  static Future<bool> allow() async =>
      await plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission() ??
      false;
  static Future<void> cancel(Entry e) async {
    for (final pending in await plugin.pendingNotificationRequests()) {
      if (pending.payload == 'entry.${e.id}' ||
          (pending.payload == null && pending.id == e.id)) {
        await plugin.cancel(id: pending.id);
      }
    }
  }

  static Future<void> update(Entry e) async {
    if (![Area.appointments, Area.medicines].contains(e.area)) return;
    await cancel(e);
    if (!e.remind ||
        e.area == Area.medicines && e.values['Course status'] != 'Active') {
      return;
    }
    final used = (await plugin.pendingNotificationRequests())
        .map((n) => n.id)
        .toSet();
    var id = e.id;
    final now = tz.TZDateTime.now(tz.local);
    Future<void> schedule(
      tz.TZDateTime when, {
      bool daily = false,
      String body = 'Open WellHealth to review your schedule.',
    }) async {
      if (!when.isAfter(now)) return;
      while (!used.add(id)) {
        id = (id + 1) % 2147483647;
      }
      await plugin.zonedSchedule(
        id: id,
        scheduledDate: when,
        matchDateTimeComponents: daily ? DateTimeComponents.time : null,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'WellHealth reminder',
        body: body,
        payload: 'entry.${e.id}',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'health_schedule',
            'Health reminders',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    }

    if (e.values['Reminder pattern'] == 'Daily') {
      final first = tz.TZDateTime.from(e.time, tz.local);
      final start = first.isAfter(now) ? first : now;
      final end = DateTime.tryParse(e.values['End date'] ?? '');
      for (final clock
          in (e.values['Daily times'] ?? '')
              .split(',')
              .map((v) => v.trim())
              .toSet()) {
        final parts = clock.split(':').map(int.tryParse).toList();
        if (parts.length != 2 || parts.any((n) => n == null)) continue;
        var t = tz.TZDateTime(
          tz.local,
          start.year,
          start.month,
          start.day,
          parts[0]!,
          parts[1]!,
        );
        if (!t.isAfter(now) || t.isBefore(first)) {
          t = tz.TZDateTime(
            tz.local,
            t.year,
            t.month,
            t.day + 1,
            t.hour,
            t.minute,
          );
        }
        if (end == null) {
          await schedule(t, daily: true);
        } else {
          for (
            var i = 0;
            i < 30 && dayKey(t).compareTo(dayKey(end)) <= 0;
            i++
          ) {
            await schedule(t);
            t = tz.TZDateTime(
              tz.local,
              t.year,
              t.month,
              t.day + 1,
              t.hour,
              t.minute,
            );
          }
        }
      }
    } else {
      await schedule(tz.TZDateTime.from(e.time, tz.local));
    }
    final refill = DateTime.tryParse(e.values['Refill date'] ?? '');
    if (refill != null) {
      await schedule(
        tz.TZDateTime(
          tz.local,
          refill.year,
          refill.month,
          refill.day,
          e.time.hour,
          e.time.minute,
        ),
        body: 'Review your refill reminder in WellHealth.',
      );
    }
  }
}
