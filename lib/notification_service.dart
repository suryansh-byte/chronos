import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'app_store.dart';

class ChronosNotifications {
  ChronosNotifications._();

  static final ChronosNotifications instance = ChronosNotifications._();
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final Map<int, Timer> _webTimers = {};
  bool _initialized = false;
  Future<void>? _initialization;

  Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    return _initialization ??= _initialize().whenComplete(() {
      _initialization = null;
    });
  }

  Future<void> _initialize() async {
    tz_data.initializeTimeZones();
    final timezoneInfo = await FlutterTimezone.getLocalTimezone();
    final identifier = timezoneInfo.identifier == 'Asia/Calcutta'
        ? 'Asia/Kolkata'
        : timezoneInfo.identifier;
    tz.setLocalLocation(tz.getLocation(identifier));

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        linux: LinuxInitializationSettings(
          defaultActionName: 'Open CHRONOS',
        ),
        windows: WindowsInitializationSettings(
          appName: 'CHRONOS',
          appUserModelId: 'app.chronos.chronos',
          guid: 'e621e8ac-3b4c-4f89-9abe-67909cbd88ab',
        ),
        web: WebInitializationSettings(),
      ),
    );
    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    await initialize();
    if (kIsWeb) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                  WebFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final granted =
            await android?.requestNotificationsPermission() ?? false;
        if (granted) {
          await android?.requestExactAlarmsPermission();
        }
        return granted;
      case TargetPlatform.iOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                    IOSFlutterLocalNotificationsPlugin>()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
      case TargetPlatform.macOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                    MacOSFlutterLocalNotificationsPlugin>()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        return true;
    }
  }

  Future<void> scheduleAlarm(ChronosAlarm alarm) async {
    await initialize();
    await cancelAlarm(alarm.id);
    if (!alarm.enabled) return;

    final daily = alarm.weekdays.isEmpty || alarm.weekdays.length == 7;
    final days = daily ? [DateTime.now().weekday] : alarm.weekdays;
    for (final weekday in days) {
      final next = _nextAlarmDate(alarm.hour, alarm.minute, weekday);
      final id = _notificationId(
        daily ? 'alarm-${alarm.id}-daily' : 'alarm-${alarm.id}-$weekday',
      );
      await _scheduleNotification(
        id: id,
        title: alarm.label,
        body: 'Your CHRONOS alarm is due.',
        scheduledDate: next,
        payload: 'alarm:${alarm.id}',
        repeat: daily ? const Duration(days: 1) : const Duration(days: 7),
        matchDateTimeComponents: daily
            ? DateTimeComponents.time
            : DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  Future<void> cancelAlarm(String id) async {
    await initialize();
    await _cancel(_notificationId('alarm-$id-daily'));
    for (var weekday = 1; weekday <= 7; weekday++) {
      await _cancel(_notificationId('alarm-$id-$weekday'));
    }
  }

  Future<void> scheduleEvent(ChronosEvent event) async {
    await initialize();
    if (event.reminderMinutes <= 0) {
      await cancelEvent(event.id);
      return;
    }
    final reminderAt =
        event.startsAt.subtract(Duration(minutes: event.reminderMinutes));
    final id = _notificationId('event-${event.id}');
    if (reminderAt.isBefore(DateTime.now())) {
      await _cancel(id);
      return;
    }
    await _scheduleNotification(
      id: id,
      title: 'Upcoming: ${event.title}',
      body: event.description.isEmpty
          ? 'Your schedule event is starting soon.'
          : event.description,
      scheduledDate: tz.TZDateTime.from(reminderAt, tz.local),
      payload: 'event:${event.id}',
    );
  }

  Future<void> cancelEvent(String id) async {
    await initialize();
    await _cancel(_notificationId('event-$id'));
  }

  Future<void> scheduleTask(ChronosTask task) async {
    await initialize();
    final dueAt = DateTime(
      task.dueDate.year,
      task.dueDate.month,
      task.dueDate.day,
      9,
    );
    final id = _notificationId('task-${task.id}');
    if (task.isCompleted || dueAt.isBefore(DateTime.now())) {
      await _cancel(id);
      return;
    }
    await _scheduleNotification(
      id: id,
      title: 'Task due today',
      body: task.title,
      scheduledDate: tz.TZDateTime.from(dueAt, tz.local),
      payload: 'task:${task.id}',
    );
  }

  Future<void> cancelTask(String id) async {
    await initialize();
    await _cancel(_notificationId('task-$id'));
  }

  Future<void> scheduleTimer(DateTime end) async {
    await initialize();
    await _scheduleNotification(
      id: _notificationId('countdown'),
      title: 'Timer finished',
      body: 'Your CHRONOS countdown has completed.',
      scheduledDate: tz.TZDateTime.from(end, tz.local),
      payload: 'countdown',
    );
  }

  Future<void> cancelTimer() async {
    await initialize();
    await _cancel(_notificationId('countdown'));
  }

  Future<void> syncManagedNotifications() async {
    final store = ChronosStore.instance;
    await store.load();
    final timerEnd = await store.loadTimerEnd();
    if (!store.settings.notificationsEnabled) {
      await cancelTimer();
    } else if (timerEnd != null && timerEnd.isAfter(DateTime.now())) {
      await scheduleTimer(timerEnd);
    }
    for (final alarm in store.alarms) {
      if (store.settings.notificationsEnabled &&
          store.settings.alarmNotifications) {
        await scheduleAlarm(alarm);
      } else {
        await cancelAlarm(alarm.id);
      }
    }
    for (final event in store.events) {
      if (store.settings.notificationsEnabled &&
          store.settings.scheduleReminders) {
        await scheduleEvent(event);
      } else {
        await cancelEvent(event.id);
      }
    }
    for (final task in store.tasks) {
      if (store.settings.notificationsEnabled && store.settings.taskReminders) {
        await scheduleTask(task);
      } else {
        await cancelTask(task.id);
      }
    }
  }

  Future<AndroidScheduleMode> _androidScheduleMode() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
    final exactAllowed = await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.canScheduleExactNotifications() ??
        false;
    return exactAllowed
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  Future<void> _scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    required String payload,
    Duration? repeat,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    await _cancel(id);
    if (kIsWeb) {
      final delay = scheduledDate.difference(DateTime.now());
      if (delay.isNegative) return;
      _webTimers[id] = Timer(delay, () {
        _webTimers.remove(id);
        _plugin
            .show(
          id: id,
          title: title,
          body: body,
          notificationDetails: _details,
          payload: payload,
        )
            .then((_) {
          if (repeat != null) {
            _scheduleNotification(
              id: id,
              title: title,
              body: body,
              scheduledDate: scheduledDate.add(repeat),
              payload: payload,
              repeat: repeat,
              matchDateTimeComponents: matchDateTimeComponents,
            );
          }
        });
      });
      return;
    }

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(scheduledDate, tz.local),
      notificationDetails: _details,
      androidScheduleMode: await _androidScheduleMode(),
      payload: payload,
      matchDateTimeComponents: matchDateTimeComponents,
    );
  }

  Future<void> _cancel(int id) async {
    _webTimers.remove(id)?.cancel();
    await _plugin.cancel(id: id);
  }

  tz.TZDateTime _nextAlarmDate(int hour, int minute, int weekday) {
    final now = tz.TZDateTime.now(tz.local);
    var daysAhead = (weekday - now.weekday) % 7;
    var target = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day + daysAhead,
      hour,
      minute,
    );
    if (!target.isAfter(now)) {
      target = target.add(const Duration(days: 7));
    }
    return target;
  }

  int _notificationId(String source) {
    var hash = 0;
    for (final codeUnit in source.codeUnits) {
      hash = (hash * 31 + codeUnit) & 0x7fffffff;
    }
    return hash;
  }

  NotificationDetails get _details => const NotificationDetails(
        android: AndroidNotificationDetails(
          'chronos_reminders',
          'CHRONOS reminders',
          channelDescription: 'Alarms, event reminders, and task reminders',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
        macOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
        linux: LinuxNotificationDetails(),
        windows: WindowsNotificationDetails(),
        web: WebNotificationDetails(),
      );
}
