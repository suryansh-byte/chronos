import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum TaskPriority { low, medium, high }

class ChronosUser {
  const ChronosUser({
    required this.id,
    required this.name,
    required this.email,
  });

  final String id;
  final String name;
  final String email;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'email': email,
      };

  factory ChronosUser.fromJson(Map<String, dynamic> json) => ChronosUser(
        id: json['id'] as String? ?? 'local-user',
        name: json['name'] as String? ?? 'CHRONOS User',
        email: json['email'] as String? ?? '',
      );
}

class ChronosChatMessage {
  const ChronosChatMessage({
    required this.text,
    required this.isUser,
    required this.time,
    this.isError = false,
  });

  final String text;
  final bool isUser;
  final DateTime time;
  final bool isError;

  Map<String, Object?> toJson() => {
        'text': text,
        'isUser': isUser,
        'time': time.toIso8601String(),
        'isError': isError,
      };

  factory ChronosChatMessage.fromJson(Map<String, dynamic> json) =>
      ChronosChatMessage(
        text: json['text'] as String,
        isUser: json['isUser'] as bool,
        time: DateTime.parse(json['time'] as String),
        isError: json['isError'] as bool? ?? false,
      );
}

class ChronosTask {
  const ChronosTask({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.dueDate,
    required this.priority,
    this.estimatedMinutes = 60,
    this.isCompleted = false,
    this.completedAt,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final DateTime dueDate;
  final TaskPriority priority;
  final int estimatedMinutes;
  final bool isCompleted;
  final DateTime? completedAt;

  ChronosTask copyWith({
    String? title,
    String? description,
    String? category,
    DateTime? dueDate,
    TaskPriority? priority,
    int? estimatedMinutes,
    bool? isCompleted,
    DateTime? completedAt,
  }) {
    return ChronosTask(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      dueDate: dueDate ?? this.dueDate,
      priority: priority ?? this.priority,
      estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt:
          completedAt ?? (isCompleted == false ? null : this.completedAt),
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'category': category,
        'dueDate': dueDate.toIso8601String(),
        'priority': priority.name,
        'estimatedMinutes': estimatedMinutes,
        'isCompleted': isCompleted,
        'completedAt': completedAt?.toIso8601String(),
      };

  factory ChronosTask.fromJson(Map<String, dynamic> json) => ChronosTask(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        category: json['category'] as String? ?? 'Other',
        dueDate: DateTime.parse(json['dueDate'] as String),
        priority: TaskPriority.values.firstWhere(
          (value) => value.name == json['priority'],
          orElse: () => TaskPriority.medium,
        ),
        estimatedMinutes: json['estimatedMinutes'] as int? ?? 60,
        isCompleted: json['isCompleted'] as bool? ?? false,
        completedAt: json['completedAt'] == null
            ? null
            : DateTime.parse(json['completedAt'] as String),
      );
}

class ChronosEvent {
  const ChronosEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.startsAt,
    required this.endsAt,
    this.reminderMinutes = 10,
  });

  final String id;
  final String title;
  final String description;
  final DateTime startsAt;
  final DateTime endsAt;
  final int reminderMinutes;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'startsAt': startsAt.toIso8601String(),
        'endsAt': endsAt.toIso8601String(),
        'reminderMinutes': reminderMinutes,
      };

  factory ChronosEvent.fromJson(Map<String, dynamic> json) => ChronosEvent(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        startsAt: DateTime.parse(json['startsAt'] as String),
        endsAt: DateTime.parse(json['endsAt'] as String),
        reminderMinutes: json['reminderMinutes'] as int? ?? 10,
      );
}

class ChronosFocusInterval {
  const ChronosFocusInterval({
    required this.startedAt,
    required this.endedAt,
  });

  final DateTime startedAt;
  final DateTime endedAt;

  Duration elapsedBetween(DateTime start, DateTime end) {
    final clippedStart = startedAt.isAfter(start) ? startedAt : start;
    final clippedEnd = endedAt.isBefore(end) ? endedAt : end;
    return clippedEnd.isAfter(clippedStart)
        ? clippedEnd.difference(clippedStart)
        : Duration.zero;
  }

  Map<String, Object?> toJson() => {
        'startedAt': startedAt.toIso8601String(),
        'endedAt': endedAt.toIso8601String(),
      };

  factory ChronosFocusInterval.fromJson(Map<String, dynamic> json) =>
      ChronosFocusInterval(
        startedAt: DateTime.parse(json['startedAt'] as String),
        endedAt: DateTime.parse(json['endedAt'] as String),
      );
}

class ChronosFocusSession {
  const ChronosFocusSession({
    required this.id,
    required this.startedAt,
    this.intervals = const [],
    this.activeSince,
    this.finishedAt,
  });

  final String id;
  final DateTime startedAt;
  final List<ChronosFocusInterval> intervals;
  final DateTime? activeSince;
  final DateTime? finishedAt;

  bool get isRunning => activeSince != null && finishedAt == null;
  bool get isFinished => finishedAt != null;

  Duration elapsedDuration([DateTime? at]) {
    final now = at ?? DateTime.now();
    return intervals.fold<Duration>(
          Duration.zero,
          (total, interval) =>
              total + interval.endedAt.difference(interval.startedAt),
        ) +
        (activeSince == null || !now.isAfter(activeSince!)
            ? Duration.zero
            : now.difference(activeSince!));
  }

  Duration durationBetween(DateTime start, DateTime end, {DateTime? now}) {
    var duration = intervals.fold<Duration>(
      Duration.zero,
      (total, interval) => total + interval.elapsedBetween(start, end),
    );
    final runningFrom = activeSince;
    final currentEnd = now ?? DateTime.now();
    if (runningFrom != null && currentEnd.isAfter(runningFrom)) {
      duration += ChronosFocusInterval(
        startedAt: runningFrom,
        endedAt: currentEnd,
      ).elapsedBetween(start, end);
    }
    return duration;
  }

  ChronosFocusSession copyWith({
    List<ChronosFocusInterval>? intervals,
    DateTime? activeSince,
    bool clearActiveSince = false,
    DateTime? finishedAt,
  }) =>
      ChronosFocusSession(
        id: id,
        startedAt: startedAt,
        intervals: intervals ?? this.intervals,
        activeSince: clearActiveSince ? null : activeSince ?? this.activeSince,
        finishedAt: finishedAt ?? this.finishedAt,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'startedAt': startedAt.toIso8601String(),
        'intervals': intervals.map((interval) => interval.toJson()).toList(),
        'activeSince': activeSince?.toIso8601String(),
        'finishedAt': finishedAt?.toIso8601String(),
      };

  factory ChronosFocusSession.fromJson(Map<String, dynamic> json) =>
      ChronosFocusSession(
        id: json['id'] as String,
        startedAt: DateTime.parse(json['startedAt'] as String),
        intervals: (json['intervals'] as List<dynamic>? ?? const [])
            .map(
              (value) => ChronosFocusInterval.fromJson(
                value as Map<String, dynamic>,
              ),
            )
            .toList(),
        activeSince: json['activeSince'] == null
            ? null
            : DateTime.parse(json['activeSince'] as String),
        finishedAt: json['finishedAt'] == null
            ? null
            : DateTime.parse(json['finishedAt'] as String),
      );
}

class ChronosAlarm {
  const ChronosAlarm({
    required this.id,
    required this.hour,
    required this.minute,
    required this.label,
    required this.enabled,
    this.weekdays = const [],
  });

  final String id;
  final int hour;
  final int minute;
  final String label;
  final bool enabled;
  final List<int> weekdays;

  ChronosAlarm copyWith({
    int? hour,
    int? minute,
    String? label,
    bool? enabled,
    List<int>? weekdays,
  }) =>
      ChronosAlarm(
        id: id,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        label: label ?? this.label,
        enabled: enabled ?? this.enabled,
        weekdays: weekdays ?? this.weekdays,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'label': label,
        'enabled': enabled,
        'weekdays': weekdays,
      };

  factory ChronosAlarm.fromJson(Map<String, dynamic> json) => ChronosAlarm(
        id: json['id'] as String,
        hour: json['hour'] as int,
        minute: json['minute'] as int,
        label: json['label'] as String,
        enabled: json['enabled'] as bool? ?? false,
        weekdays: (json['weekdays'] as List<dynamic>? ?? const [])
            .whereType<int>()
            .toList(),
      );
}

class ChronosSettings {
  const ChronosSettings({
    this.notificationsEnabled = false,
    this.alarmNotifications = true,
    this.scheduleReminders = true,
    this.taskReminders = true,
    this.aiSuggestions = true,
    this.smartRescheduling = false,
    this.name = 'CHRONOS User',
    this.email = '',
  });

  final bool notificationsEnabled;
  final bool alarmNotifications;
  final bool scheduleReminders;
  final bool taskReminders;
  final bool aiSuggestions;
  final bool smartRescheduling;
  final String name;
  final String email;

  ChronosSettings copyWith({
    bool? notificationsEnabled,
    bool? alarmNotifications,
    bool? scheduleReminders,
    bool? taskReminders,
    bool? aiSuggestions,
    bool? smartRescheduling,
    String? name,
    String? email,
  }) =>
      ChronosSettings(
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
        alarmNotifications: alarmNotifications ?? this.alarmNotifications,
        scheduleReminders: scheduleReminders ?? this.scheduleReminders,
        taskReminders: taskReminders ?? this.taskReminders,
        aiSuggestions: aiSuggestions ?? this.aiSuggestions,
        smartRescheduling: smartRescheduling ?? this.smartRescheduling,
        name: name ?? this.name,
        email: email ?? this.email,
      );

  Map<String, Object?> toJson() => {
        'notificationsEnabled': notificationsEnabled,
        'alarmNotifications': alarmNotifications,
        'scheduleReminders': scheduleReminders,
        'taskReminders': taskReminders,
        'aiSuggestions': aiSuggestions,
        'smartRescheduling': smartRescheduling,
        'name': name,
        'email': email,
      };

  factory ChronosSettings.fromJson(Map<String, dynamic> json) =>
      ChronosSettings(
        notificationsEnabled: json['notificationsEnabled'] as bool? ?? false,
        alarmNotifications: json['alarmNotifications'] as bool? ?? true,
        scheduleReminders: json['scheduleReminders'] as bool? ?? true,
        taskReminders: json['taskReminders'] as bool? ?? true,
        aiSuggestions: json['aiSuggestions'] as bool? ?? true,
        smartRescheduling: json['smartRescheduling'] as bool? ?? false,
        name: json['name'] as String? ?? 'CHRONOS User',
        email: json['email'] as String? ?? '',
      );
}

class ChronosStore extends ChangeNotifier {
  ChronosStore._();

  static final ChronosStore instance = ChronosStore._();

  static const _tasksKey = 'chronos.tasks.v1';
  static const _eventsKey = 'chronos.events.v1';
  static const _alarmsKey = 'chronos.alarms.v1';
  static const _settingsKey = 'chronos.settings.v1';
  static const _timerEndsAtKey = 'chronos.timer.endsAt';
  static const _chatMessagesKey = 'chronos.assistant.messages.v1';
  static const _userKey = 'chronos.user.v1';
  static const _focusSessionsKey = 'chronos.focusSessions.v1';

  List<ChronosTask> tasks = [];
  List<ChronosEvent> events = [];
  List<ChronosAlarm> alarms = [];
  ChronosSettings settings = const ChronosSettings();
  ThemeMode themeMode = ThemeMode.system;
  ChronosUser user = const ChronosUser(
    id: 'local-user',
    name: 'CHRONOS User',
    email: '',
  );
  List<ChronosChatMessage> chatMessages = [];
  List<ChronosFocusSession> focusSessions = [];
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    final preferences = await SharedPreferences.getInstance();
    tasks = _decodeList(
      preferences.getString(_tasksKey),
      ChronosTask.fromJson,
    );
    events = _decodeList(
      preferences.getString(_eventsKey),
      ChronosEvent.fromJson,
    );
    alarms = _decodeList(
      preferences.getString(_alarmsKey),
      ChronosAlarm.fromJson,
    );
    final savedSettings = preferences.getString(_settingsKey);
    if (savedSettings != null) {
      settings = ChronosSettings.fromJson(
        jsonDecode(savedSettings) as Map<String, dynamic>,
      );
    }
    themeMode = ThemeMode.values.firstWhere(
      (mode) => mode.name == preferences.getString('chronos.theme'),
      orElse: () => ThemeMode.system,
    );
    final savedUser = preferences.getString(_userKey);
    user = savedUser == null
        ? ChronosUser(
            id: 'local-user',
            name: settings.name,
            email: settings.email,
          )
        : ChronosUser.fromJson(
            jsonDecode(savedUser) as Map<String, dynamic>,
          );
    chatMessages = _decodeList(
      preferences.getString(_chatMessagesKey),
      ChronosChatMessage.fromJson,
    );
    focusSessions = _decodeList(
      preferences.getString(_focusSessionsKey),
      ChronosFocusSession.fromJson,
    );
    _loaded = true;
    notifyListeners();
  }

  @visibleForTesting
  Future<void> reloadForTesting() async {
    _loaded = false;
    await load();
  }

  ChronosFocusSession? get activeFocusSession {
    for (final session in focusSessions.reversed) {
      if (!session.isFinished) return session;
    }
    return null;
  }

  Duration focusDurationBetween(
    DateTime start,
    DateTime end, {
    DateTime? now,
  }) =>
      focusSessions.fold<Duration>(
        Duration.zero,
        (total, session) =>
            total + session.durationBetween(start, end, now: now),
      );

  Future<ChronosFocusSession> startFocusSession({DateTime? at}) async {
    await load();
    if (activeFocusSession != null) {
      throw StateError(
          'Finish the current focus session before starting another.');
    }
    final startedAt = at ?? DateTime.now();
    final session = ChronosFocusSession(
      id: 'focus-${startedAt.microsecondsSinceEpoch}',
      startedAt: startedAt,
      activeSince: startedAt,
    );
    await saveFocusSession(session);
    return session;
  }

  Future<void> saveFocusSession(ChronosFocusSession session) async {
    await load();
    final next = [...focusSessions];
    final index = next.indexWhere((value) => value.id == session.id);
    if (index < 0) {
      next.add(session);
    } else {
      next[index] = session;
    }
    await _persistList(
      _focusSessionsKey,
      next,
      (value) => value.toJson(),
    );
    focusSessions = next;
    notifyListeners();
  }

  Future<void> pauseFocusSession({DateTime? at}) async {
    final session = activeFocusSession;
    if (session == null || !session.isRunning) return;
    final pausedAt = at ?? DateTime.now();
    final activeSince = session.activeSince!;
    final intervals = pausedAt.isAfter(activeSince)
        ? [
            ...session.intervals,
            ChronosFocusInterval(
              startedAt: activeSince,
              endedAt: pausedAt,
            ),
          ]
        : session.intervals;
    await saveFocusSession(
      session.copyWith(
        intervals: intervals,
        clearActiveSince: true,
      ),
    );
  }

  Future<void> resumeFocusSession({DateTime? at}) async {
    final session = activeFocusSession;
    if (session == null || session.isRunning) return;
    await saveFocusSession(session.copyWith(activeSince: at ?? DateTime.now()));
  }

  Future<void> finishFocusSession({DateTime? at}) async {
    final session = activeFocusSession;
    if (session == null) return;
    final finishedAt = at ?? DateTime.now();
    final activeSince = session.activeSince;
    final intervals = activeSince != null && finishedAt.isAfter(activeSince)
        ? [
            ...session.intervals,
            ChronosFocusInterval(
              startedAt: activeSince,
              endedAt: finishedAt,
            ),
          ]
        : session.intervals;
    await saveFocusSession(
      session.copyWith(
        intervals: intervals,
        clearActiveSince: true,
        finishedAt: finishedAt,
      ),
    );
  }

  List<T> _decodeList<T>(
    String? source,
    T Function(Map<String, dynamic>) create,
  ) {
    if (source == null) return [];
    final values = jsonDecode(source);
    if (values is! List) {
      throw const FormatException('Stored CHRONOS data must be a list.');
    }
    return values
        .map((value) => create(value as Map<String, dynamic>))
        .toList();
  }

  Future<void> _persistList<T>(
    String key,
    List<T> values,
    Map<String, Object?> Function(T) encode,
  ) async {
    await load();
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      key,
      jsonEncode(values.map(encode).toList()),
    );
    if (!saved) throw StateError('Could not save CHRONOS data.');
  }

  Future<void> saveTask(ChronosTask task) async {
    await load();
    final index = tasks.indexWhere((value) => value.id == task.id);
    final next = [...tasks];
    if (index < 0) {
      next.add(task);
    } else {
      next[index] = task;
    }
    await _persistList(_tasksKey, next, (value) => value.toJson());
    tasks = next;
    notifyListeners();
  }

  Future<void> deleteTask(String id) async {
    await load();
    final next = tasks.where((value) => value.id != id).toList();
    await _persistList(_tasksKey, next, (value) => value.toJson());
    tasks = next;
    notifyListeners();
  }

  Future<void> saveEvent(ChronosEvent event) async {
    final index = events.indexWhere((value) => value.id == event.id);
    final next = [...events];
    if (index < 0) {
      next.add(event);
    } else {
      next[index] = event;
    }
    await _persistList(_eventsKey, next, (value) => value.toJson());
    events = next;
    notifyListeners();
  }

  Future<void> deleteEvent(String id) async {
    final next = events.where((value) => value.id != id).toList();
    await _persistList(_eventsKey, next, (value) => value.toJson());
    events = next;
    notifyListeners();
  }

  Future<void> saveAlarm(ChronosAlarm alarm) async {
    final index = alarms.indexWhere((value) => value.id == alarm.id);
    final next = [...alarms];
    if (index < 0) {
      next.add(alarm);
    } else {
      next[index] = alarm;
    }
    await _persistList(_alarmsKey, next, (value) => value.toJson());
    alarms = next;
    notifyListeners();
  }

  Future<void> deleteAlarm(String id) async {
    final next = alarms.where((value) => value.id != id).toList();
    await _persistList(_alarmsKey, next, (value) => value.toJson());
    alarms = next;
    notifyListeners();
  }

  Future<void> updateSettings(ChronosSettings value) async {
    await load();
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _settingsKey,
      jsonEncode(value.toJson()),
    );
    if (!saved) throw StateError('Could not save CHRONOS settings.');
    settings = value;
    if (user.id == 'local-user') {
      user = ChronosUser(
        id: user.id,
        name: value.name,
        email: value.email,
      );
    }
    final userSaved = await preferences.setString(
      _userKey,
      jsonEncode(user.toJson()),
    );
    if (!userSaved) throw StateError('Could not save the CHRONOS profile.');
    notifyListeners();
  }

  Future<void> setAuthenticatedUser(ChronosUser? value) async {
    await load();
    final authenticatedUser = value ??
        ChronosUser(
          id: 'local-user',
          name: settings.name,
          email: settings.email,
        );
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _userKey,
      jsonEncode(authenticatedUser.toJson()),
    );
    if (!saved) throw StateError('Could not save the CHRONOS account.');
    user = authenticatedUser;
    notifyListeners();
  }

  Future<void> replaceCloudData({
    required List<ChronosTask> cloudTasks,
    required List<ChronosEvent> cloudEvents,
    required List<ChronosAlarm> cloudAlarms,
    required List<ChronosChatMessage> cloudChatMessages,
    required List<ChronosFocusSession> cloudFocusSessions,
    required ChronosSettings cloudSettings,
    required ChronosUser cloudUser,
    required ThemeMode cloudThemeMode,
    required DateTime? cloudTimerEnd,
  }) async {
    await load();
    final preferences = await SharedPreferences.getInstance();
    final values = <String, String>{
      _tasksKey: jsonEncode(cloudTasks.map((value) => value.toJson()).toList()),
      _eventsKey:
          jsonEncode(cloudEvents.map((value) => value.toJson()).toList()),
      _alarmsKey:
          jsonEncode(cloudAlarms.map((value) => value.toJson()).toList()),
      _chatMessagesKey: jsonEncode(
        cloudChatMessages.map((value) => value.toJson()).toList(),
      ),
      _focusSessionsKey: jsonEncode(
        cloudFocusSessions.map((value) => value.toJson()).toList(),
      ),
      _settingsKey: jsonEncode(cloudSettings.toJson()),
      _userKey: jsonEncode(cloudUser.toJson()),
    };
    for (final entry in values.entries) {
      if (!await preferences.setString(entry.key, entry.value)) {
        throw StateError('Could not update local CHRONOS data.');
      }
    }

    final timerSaved = cloudTimerEnd == null
        ? await preferences.remove(_timerEndsAtKey)
        : await preferences.setString(
            _timerEndsAtKey,
            cloudTimerEnd.toIso8601String(),
          );
    if (!timerSaved) throw StateError('Could not update the countdown state.');

    final themeSaved =
        await preferences.setString('chronos.theme', cloudThemeMode.name);
    if (!themeSaved) throw StateError('Could not update the selected theme.');

    tasks = cloudTasks;
    events = cloudEvents;
    alarms = cloudAlarms;
    chatMessages = cloudChatMessages;
    focusSessions = cloudFocusSessions;
    settings = cloudSettings;
    user = cloudUser;
    themeMode = cloudThemeMode;
    notifyListeners();
  }

  Future<void> saveChatMessage(ChronosChatMessage message) async {
    await load();
    final next = [...chatMessages, message];
    await _persistList(
      _chatMessagesKey,
      next,
      (value) => value.toJson(),
    );
    chatMessages = next;
    notifyListeners();
  }

  Future<void> clearChatMessages() async {
    await load();
    await _persistList<ChronosChatMessage>(
      _chatMessagesKey,
      const [],
      (value) => value.toJson(),
    );
    chatMessages = [];
    notifyListeners();
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString('chronos.theme', mode.name);
    if (!saved) throw StateError('Could not save the selected theme.');
    themeMode = mode;
    notifyListeners();
  }

  Future<ThemeMode> loadThemeMode() async {
    await load();
    return themeMode;
  }

  Future<void> saveTimerEnd(DateTime? end) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = end == null
        ? await preferences.remove(_timerEndsAtKey)
        : await preferences.setString(
            _timerEndsAtKey,
            end.toIso8601String(),
          );
    if (!saved) throw StateError('Could not save the countdown state.');
  }

  Future<DateTime?> loadTimerEnd() async {
    final preferences = await SharedPreferences.getInstance();
    final value = preferences.getString(_timerEndsAtKey);
    return value == null ? null : DateTime.tryParse(value);
  }
}
