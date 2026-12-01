import 'package:flutter/material.dart';

import 'app_store.dart';

class ChronosAi {
  ChronosAi({
    ChronosStore? store,
    DateTime Function()? clock,
  })  : _store = store ?? ChronosStore.instance,
        _clock = clock ?? DateTime.now;

  final ChronosStore _store;
  final DateTime Function() _clock;

  static const _weekdays = <String, int>{
    'monday': DateTime.monday,
    'tuesday': DateTime.tuesday,
    'wednesday': DateTime.wednesday,
    'thursday': DateTime.thursday,
    'friday': DateTime.friday,
    'saturday': DateTime.saturday,
    'sunday': DateTime.sunday,
  };
  static const _numberWords = <String, int>{
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'eleven': 11,
    'twelve': 12,
    'thirteen': 13,
    'fourteen': 14,
    'fifteen': 15,
    'sixteen': 16,
    'seventeen': 17,
    'eighteen': 18,
    'nineteen': 19,
    'twenty': 20,
  };

  Future<String> respond(String prompt) async {
    await _store.load();
    final text = prompt.trim();
    final normalized = text.toLowerCase();
    final now = _clock();

    if (_isTaskCreationRequest(normalized)) {
      return _createTask(text, now);
    }
    if ((_isPlanRequest(normalized) ||
            _isTodayRequest(normalized) ||
            _isPriorityRequest(normalized) ||
            _isInsightRequest(normalized)) &&
        !_store.settings.aiSuggestions) {
      return 'Personalized planning is turned off. Enable it in Profile to '
          'let CHRONOS AI use your saved tasks, events, and focus records on '
          'this device. Your data is not sent to an AI service.';
    }
    if (_isPlanRequest(normalized)) {
      return _buildDayPlan(_requestedDay(normalized, now));
    }
    if (_isTodayRequest(normalized)) {
      return _summarizeToday(now);
    }
    if (_isPriorityRequest(normalized)) {
      return _recommendNextTask(now);
    }
    if (_isInsightRequest(normalized)) {
      return _buildProductivityInsight(now);
    }
    if (_isRescheduleRequest(normalized)) {
      return 'I found the request to change your schedule, but I will not move '
          'or replace saved events without showing you a proposed change first. '
          'For now, open Schedule to make the change. I can plan around events '
          'that are already saved there.';
    }
    if (_isGreeting(normalized)) {
      return 'Hi! I am CHRONOS AI. I can plan a day around your saved events, '
          'prioritize tasks, show what is due, and save a task from a message. '
          'Try “Plan my day tomorrow” or “Remind me to submit my assignment '
          'on Friday.”';
    }

    return 'I am CHRONOS AI, your on-device planning assistant. I can work '
        'with the tasks, deadlines, focus sessions, and calendar events saved '
        'in this app. Try asking me to plan a day, prioritize your tasks, '
        'show what is due today, or remind you to do something. I do not have '
        'general web-search or open-ended language-model knowledge.';
  }

  bool _isTaskCreationRequest(String text) =>
      text.startsWith('remind me to ') ||
      text.startsWith('add task ') ||
      text.startsWith('add a task ') ||
      text.startsWith('create task ') ||
      text.startsWith('create a task ') ||
      text.startsWith('remember to ');

  bool _isPlanRequest(String text) =>
      text.contains('plan my day') ||
      text.contains('make a study plan') ||
      text.contains('make me a plan') ||
      text.contains('organize my day') ||
      text.contains('schedule my day') ||
      text.contains('plan my schedule') ||
      text.contains('find time for');

  bool _isTodayRequest(String text) =>
      text.contains('finish today') ||
      text.contains('due today') ||
      text.contains('tasks for today') ||
      text.contains('what do i need to do today');

  bool _isPriorityRequest(String text) =>
      text.contains('what should i focus') ||
      text.contains('what should i work on') ||
      text.contains('prioritize') ||
      text.contains('priority') ||
      text.contains('next task') ||
      text.contains('what should i do first') ||
      text.contains('help me organize my tasks');

  bool _isInsightRequest(String text) =>
      text.contains('how productive') ||
      text.contains('productivity insight') ||
      text.contains('productivity report') ||
      text.contains('my productivity');

  bool _isRescheduleRequest(String text) =>
      text.contains('move ') ||
      text.contains('reschedule') ||
      text.contains('couldn\'t complete') ||
      text.contains('could not complete');

  bool _isGreeting(String text) =>
      text == 'hi' ||
      text == 'hello' ||
      text == 'hey' ||
      text == 'hi chronos' ||
      text == 'hello chronos';

  Future<String> _createTask(String prompt, DateTime now) async {
    var title = prompt.trim();
    title = title.replaceFirst(
      RegExp(
        r'^(?:please\s+)?(?:remind me to|add a? task|create a? task|remember to)\s*',
        caseSensitive: false,
      ),
      '',
    );

    DateTime? dueDate;
    final dateMatch = _dateToken.firstMatch(title);
    if (dateMatch != null) {
      dueDate = _parseDateToken(dateMatch.group(0)!, now);
      title = title.replaceRange(dateMatch.start, dateMatch.end, ' ');
      title = title.replaceFirst(
        RegExp(
          r'\s+\b(?:by|due|on)\s*[,.!?]*\s*$',
          caseSensitive: false,
        ),
        '',
      );
    }

    var estimatedMinutes = 60;
    final durationMatch = _durationToken.firstMatch(title);
    if (durationMatch != null) {
      final amount = double.parse(durationMatch.group(1)!);
      estimatedMinutes = durationMatch.group(2)!.startsWith('hour')
          ? (amount * 60).round()
          : amount.round();
      estimatedMinutes = estimatedMinutes.clamp(15, 240);
      title = title.replaceRange(durationMatch.start, durationMatch.end, ' ');
    }

    title = title
        .replaceAll(RegExp(r'^[\s,.:;!?-]+|[\s,.:;!?-]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (title.isEmpty) {
      return 'What task should I add? For example: “Remind me to submit my '
          'assignment on Friday.”';
    }

    final deadline = dueDate ?? DateUtils.dateOnly(now);
    final task = ChronosTask(
      id: now.microsecondsSinceEpoch.toString(),
      title: _capitalize(title),
      description: '',
      category: _categoryFor(title),
      dueDate: deadline,
      priority: _priorityFor(title),
      estimatedMinutes: estimatedMinutes,
    );
    await _store.saveTask(task);

    final dateLabel = _formatDate(deadline);
    final defaultNote = dueDate == null
        ? ' I used today as the deadline; you can edit it in Tasks.'
        : '';
    return 'Added “${task.title}” to your tasks, due $dateLabel. '
        'I estimated ${_formatDuration(estimatedMinutes)} of work.$defaultNote';
  }

  String _summarizeToday(DateTime now) {
    final today = DateUtils.dateOnly(now);
    final due = _store.tasks
        .where(
          (task) =>
              !task.isCompleted &&
              !DateUtils.dateOnly(task.dueDate).isAfter(today),
        )
        .toList()
      ..sort((a, b) => _compareTasks(a, b, today));
    if (due.isEmpty) return 'You have no open tasks due today or overdue.';

    final lines = due.take(8).map((task) {
      final overdue = DateUtils.dateOnly(task.dueDate).isBefore(today);
      final urgency = overdue ? 'overdue' : 'due today';
      return '• ${task.title} — $urgency, ${task.priority.name} priority '
          '(${_formatDuration(task.estimatedMinutes)})';
    }).join('\n');
    return 'Here are your open tasks due today or overdue:\n$lines';
  }

  String _recommendNextTask(DateTime now) {
    final today = DateUtils.dateOnly(now);
    final openTasks = _store.tasks.where((task) => !task.isCompleted).toList()
      ..sort((a, b) => _compareTasks(a, b, today));
    if (openTasks.isEmpty) {
      return 'You have no open tasks saved. Add a task and I can help decide '
          'what to work on first.';
    }

    final task = openTasks.first;
    final daysUntilDue =
        DateUtils.dateOnly(task.dueDate).difference(today).inDays;
    final reason = daysUntilDue < 0
        ? 'it is ${-daysUntilDue} day${daysUntilDue == -1 ? '' : 's'} overdue'
        : daysUntilDue == 0
            ? 'it is due today'
            : daysUntilDue == 1
                ? 'it is due tomorrow'
                : 'it is due ${_formatDate(task.dueDate)}';
    return 'Start with “${task.title}” (${task.priority.name} priority, '
        '${_formatDuration(task.estimatedMinutes)}). I ranked it first because '
        '$reason.';
  }

  String _buildDayPlan(DateTime day) {
    final startOfDay = DateUtils.dateOnly(day).add(const Duration(hours: 8));
    final endOfDay = DateUtils.dateOnly(day).add(const Duration(hours: 21));
    final fixedEvents = _store.events
        .where(
          (event) =>
              event.startsAt.isBefore(endOfDay) &&
              event.endsAt.isAfter(startOfDay),
        )
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    final today = DateUtils.dateOnly(day);
    final tasks = _store.tasks
        .where(
          (task) =>
              !task.isCompleted &&
              !DateUtils.dateOnly(task.dueDate).isAfter(today.add(
                const Duration(days: 7),
              )),
        )
        .toList()
      ..sort((a, b) => _compareTasks(a, b, today));

    final blocks = <_PlanBlock>[
      for (final event in fixedEvents)
        _PlanBlock(
          title: event.title,
          start: event.startsAt,
          end: event.endsAt,
          isFixed: true,
        ),
    ];
    var cursor = startOfDay;
    var plannedTaskCount = 0;
    for (final task in tasks) {
      final duration = Duration(
        minutes: task.estimatedMinutes.clamp(15, 240),
      );
      final slot = _findSlot(
        cursor,
        endOfDay,
        duration,
        blocks,
      );
      if (slot == null) continue;

      blocks.add(
        _PlanBlock(
          title: task.title,
          start: slot,
          end: slot.add(duration),
          isFixed: false,
        ),
      );
      cursor = slot.add(duration);
      if (++plannedTaskCount % 2 == 0) {
        final breakStart = _findSlot(
          cursor,
          endOfDay,
          const Duration(minutes: 10),
          blocks,
        );
        if (breakStart != null) {
          final breakEnd = breakStart.add(const Duration(minutes: 10));
          blocks.add(
            _PlanBlock(
              title: 'Short break',
              start: breakStart,
              end: breakEnd,
              isFixed: false,
              isBreak: true,
            ),
          );
          cursor = breakEnd;
        }
      }
    }

    blocks.sort((a, b) => a.start.compareTo(b.start));
    final planned =
        blocks.where((block) => !block.isFixed && !block.isBreak).toList();
    final skipped = tasks.length - planned.length;
    final label = DateUtils.isSameDay(day, _clock())
        ? 'today'
        : DateUtils.isSameDay(day, _clock().add(const Duration(days: 1)))
            ? 'tomorrow'
            : _formatDate(day);

    if (blocks.isEmpty) {
      return 'Your calendar and task list are empty for $label. Add events and '
          'tasks first, and I can build a plan around them.';
    }

    final lines = blocks
        .map(
          (block) => '• ${_formatTime(block.start)}–${_formatTime(block.end)} '
              '${block.isFixed ? 'EVENT' : block.isBreak ? 'BREAK' : 'TASK'}: '
              '${block.title}',
        )
        .join('\n');
    final notes = <String>[
      'I planned $label using your saved events and tasks. Working hours are '
          'a default 8:00 AM–9:00 PM; task lengths use their estimates, or '
          '60 minutes when unspecified. Short breaks follow every two tasks, '
          'and any unscheduled gaps remain free.',
      'This is a suggestion only; I have not changed your calendar.',
      if (skipped > 0)
        '$skipped task${skipped == 1 ? '' : 's'} did not fit in the available '
            'time.',
      if (fixedEvents.isEmpty)
        'No fixed events are saved for this day, so add any commitments that '
            'are not yet in Schedule before relying on the plan.',
    ];
    return '${_capitalize(label)} plan:\n$lines\n\n${notes.join(' ')}';
  }

  DateTime? _findSlot(
    DateTime from,
    DateTime endOfDay,
    Duration duration,
    List<_PlanBlock> blocks,
  ) {
    var candidate = from;
    final ordered = [...blocks]..sort((a, b) => a.start.compareTo(b.start));
    while (candidate.add(duration).isBefore(endOfDay) ||
        candidate.add(duration).isAtSameMomentAs(endOfDay)) {
      _PlanBlock? conflict;
      for (final block in ordered) {
        if (candidate.isBefore(block.end) &&
            candidate.add(duration).isAfter(block.start)) {
          conflict = block;
          break;
        }
      }
      if (conflict == null) return candidate;
      candidate = conflict.end;
    }
    return null;
  }

  String _buildProductivityInsight(DateTime now) {
    final completed = _store.tasks.where((task) => task.isCompleted).length;
    final sessions = _store.focusSessions.where((session) {
      return session.isFinished &&
          session.finishedAt!.isAfter(now.subtract(const Duration(days: 30)));
    }).toList();
    final focus = sessions.fold<Duration>(
      Duration.zero,
      (total, session) => total + session.elapsedDuration(),
    );

    if (completed < 3 && sessions.length < 3) {
      return 'There is not enough saved activity for a reliable productivity '
          'pattern yet. CHRONOS currently has $completed completed task(s) '
          'and ${sessions.length} finished focus session(s) in the last 30 '
          'days. I will avoid guessing about your most productive hours.';
    }
    return 'From your saved activity, you have completed $completed task(s) '
        'and recorded ${sessions.length} focus session(s) in the last 30 days '
        '(${_formatDuration(focus.inMinutes)} total focus time). This is a '
        'summary of recorded activity, not a prediction.';
  }

  int _compareTasks(ChronosTask a, ChronosTask b, DateTime today) {
    final scoreDifference =
        _priorityScore(b, today).compareTo(_priorityScore(a, today));
    if (scoreDifference != 0) return scoreDifference;
    return a.dueDate.compareTo(b.dueDate);
  }

  int _priorityScore(ChronosTask task, DateTime today) {
    final days = DateUtils.dateOnly(task.dueDate).difference(today).inDays;
    final urgency = days < 0
        ? 100
        : days == 0
            ? 80
            : days == 1
                ? 65
                : days <= 7
                    ? 40
                    : 10;
    final priority = switch (task.priority) {
      TaskPriority.low => 0,
      TaskPriority.medium => 15,
      TaskPriority.high => 30,
    };
    return urgency + priority;
  }

  DateTime _requestedDay(String text, DateTime now) {
    if (text.contains('tomorrow')) {
      return DateUtils.dateOnly(now.add(const Duration(days: 1)));
    }
    if (text.contains('today')) return DateUtils.dateOnly(now);
    if (text.contains('next week')) {
      return DateUtils.dateOnly(now.add(const Duration(days: 7)));
    }

    final relativeDays = _relativeDays(text);
    if (relativeDays != null) {
      return DateUtils.dateOnly(
        now.add(Duration(days: relativeDays)),
      );
    }
    for (final entry in _weekdays.entries) {
      if (text.contains(entry.key)) {
        var daysAhead = (entry.value - now.weekday) % 7;
        if (daysAhead == 0 || text.contains('next ${entry.key}')) {
          daysAhead += 7;
        }
        return DateUtils.dateOnly(now.add(Duration(days: daysAhead)));
      }
    }
    return DateUtils.dateOnly(now);
  }

  static final _dateToken = RegExp(
    r'\b(today|tomorrow|next week|in (?:\d{1,2}|one|two|three|four|five|six|'
    r'seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|'
    r'seventeen|eighteen|nineteen|twenty) days?|next monday|next tuesday|'
    r'next wednesday|next thursday|next friday|next saturday|next sunday|'
    r'monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b',
    caseSensitive: false,
  );
  static final _durationToken = RegExp(
    r'\bfor\s+(\d+(?:\.\d+)?)\s*(hours?|hrs?|minutes?|mins?)\b',
    caseSensitive: false,
  );

  DateTime _parseDateToken(String token, DateTime now) {
    final value = token.toLowerCase();
    if (value == 'today') return DateUtils.dateOnly(now);
    if (value == 'tomorrow') {
      return DateUtils.dateOnly(now.add(const Duration(days: 1)));
    }
    final inDays = _relativeDays(value);
    if (inDays != null) {
      return DateUtils.dateOnly(
        now.add(Duration(days: inDays)),
      );
    }
    if (value == 'next week') {
      return DateUtils.dateOnly(now.add(const Duration(days: 7)));
    }

    final weekdayName = value.replaceFirst('next ', '');
    final weekday = _weekdays[weekdayName];
    if (weekday == null) return DateUtils.dateOnly(now);
    var daysAhead = (weekday - now.weekday) % 7;
    if (daysAhead == 0 || value.startsWith('next ')) daysAhead += 7;
    return DateUtils.dateOnly(now.add(Duration(days: daysAhead)));
  }

  int? _relativeDays(String text) {
    final match = RegExp(
      r'\bin\s+(\d{1,2}|[a-z]+)\s+days?\b',
    ).firstMatch(text);
    if (match == null) return null;
    final value = match.group(1)!;
    return int.tryParse(value) ?? _numberWords[value];
  }

  TaskPriority _priorityFor(String title) {
    final lower = title.toLowerCase();
    if (lower.contains('urgent') ||
        lower.contains('important') ||
        lower.contains('exam') ||
        lower.contains('deadline')) {
      return TaskPriority.high;
    }
    return TaskPriority.medium;
  }

  String _categoryFor(String title) {
    final lower = title.toLowerCase();
    if (RegExp(r'\b(study|exam|assignment|dsa|math|revision|class)\b')
        .hasMatch(lower)) {
      return 'Study';
    }
    if (RegExp(r'\b(work|meeting|project|office|report)\b').hasMatch(lower)) {
      return 'Work';
    }
    if (RegExp(r'\b(gym|run|exercise|health|doctor)\b').hasMatch(lower)) {
      return 'Health';
    }
    return 'Personal';
  }

  String _capitalize(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

  String _formatDate(DateTime date) => '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    return '$hour:${date.minute.toString().padLeft(2, '0')} '
        '${date.hour < 12 ? 'AM' : 'PM'}';
  }

  String _formatDuration(int minutes) {
    if (minutes < 60) return '${minutes}m';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    return remaining == 0 ? '${hours}h' : '${hours}h ${remaining}m';
  }
}

class _PlanBlock {
  const _PlanBlock({
    required this.title,
    required this.start,
    required this.end,
    required this.isFixed,
    this.isBreak = false,
  });

  final String title;
  final DateTime start;
  final DateTime end;
  final bool isFixed;
  final bool isBreak;
}
