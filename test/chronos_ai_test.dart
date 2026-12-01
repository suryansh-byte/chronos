import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chronos/app_store.dart';
import 'package:chronos/assistant.dart';
import 'package:chronos/chronos_ai.dart';

void main() {
  final store = ChronosStore.instance;
  final now = DateTime(2026, 12, 2, 8);
  late ChronosAi ai;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.reloadForTesting();
    ai = ChronosAi(store: store, clock: () => now);
  });

  test('natural-language reminder creates and persists a dated task', () async {
    final response =
        await ai.respond('Remind me to submit assignment on Friday.');

    expect(response, contains('Added “Submit assignment”'));
    expect(store.tasks, hasLength(1));
    expect(store.tasks.single.category, 'Study');
    expect(store.tasks.single.priority, TaskPriority.medium);
    expect(store.tasks.single.dueDate, DateTime(2026, 12, 4));
    await store.reloadForTesting();
    expect(store.tasks.single.title, 'Submit assignment');
  });

  test('day plan places estimated work around saved calendar events', () async {
    final day = DateTime(2026, 12, 3);
    await store.saveEvent(
      ChronosEvent(
        id: 'college',
        title: 'College',
        description: '',
        startsAt: day.add(const Duration(hours: 9)),
        endsAt: day.add(const Duration(hours: 14)),
      ),
    );
    await store.saveTask(
      ChronosTask(
        id: 'dsa',
        title: 'DSA practice',
        description: '',
        category: 'Study',
        dueDate: day,
        priority: TaskPriority.high,
        estimatedMinutes: 120,
      ),
    );
    await store.saveTask(
      ChronosTask(
        id: 'math',
        title: 'Math practice',
        description: '',
        category: 'Study',
        dueDate: day,
        priority: TaskPriority.medium,
        estimatedMinutes: 60,
      ),
    );

    final response = await ai.respond('Plan my day tomorrow.');

    expect(response, contains('EVENT: College'));
    expect(response, contains('TASK: DSA practice'));
    expect(response, contains('TASK: Math practice'));
    expect(response, contains('BREAK: Short break'));
    expect(response, contains('2:00 PM–4:00 PM'));
    expect(response, contains('have not changed your calendar'));
  });

  test('focus recommendation ranks urgent deadlines and explains why',
      () async {
    await store.saveTask(
      ChronosTask(
        id: 'later',
        title: 'Read chapter',
        description: '',
        category: 'Study',
        dueDate: DateTime(2026, 12, 9),
        priority: TaskPriority.high,
      ),
    );
    await store.saveTask(
      ChronosTask(
        id: 'urgent',
        title: 'Submit assignment',
        description: '',
        category: 'Study',
        dueDate: DateTime(2026, 12, 3),
        priority: TaskPriority.medium,
      ),
    );

    final response = await ai.respond('What should I focus on?');

    expect(response, contains('Submit assignment'));
    expect(response, contains('due tomorrow'));
  });

  test('study plan understands a deadline described in words', () async {
    final response =
        await ai.respond('Make a study plan for my exam in five days.');

    expect(response, contains('07/12/2026'));
  });

  test('today summary includes overdue and today tasks but not later tasks',
      () async {
    await store.saveTask(
      ChronosTask(
        id: 'overdue',
        title: 'Overdue report',
        description: '',
        category: 'Work',
        dueDate: DateTime(2026, 12, 1),
        priority: TaskPriority.high,
      ),
    );
    await store.saveTask(
      ChronosTask(
        id: 'later',
        title: 'Future task',
        description: '',
        category: 'Personal',
        dueDate: DateTime(2026, 12, 5),
        priority: TaskPriority.low,
      ),
    );

    final response = await ai.respond('What do I need to finish today?');

    expect(response, contains('Overdue report'));
    expect(response, contains('overdue'));
    expect(response, isNot(contains('Future task')));
  });

  test('productivity insights report insufficient data instead of guessing',
      () async {
    final response = await ai.respond('Give me a productivity insight.');

    expect(response, contains('not enough saved activity'));
    expect(response, contains('avoid guessing'));
  });

  test('unsupported general questions are answered honestly', () async {
    final response = await ai.respond('What is the weather in London?');

    expect(response, contains('web-search'));
  });

  testWidgets('assistant screen replies with the on-device task priority',
      (tester) async {
    await store.saveTask(
      ChronosTask(
        id: 'ui-task',
        title: 'Review DSA',
        description: '',
        category: 'Study',
        dueDate: DateTime(2026, 12, 3),
        priority: TaskPriority.high,
      ),
    );
    await tester.pumpWidget(
      const MaterialApp(home: AssistantPage()),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField),
      'What should I focus on?',
    );
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();

    expect(find.textContaining('Review DSA'), findsOneWidget);
    expect(find.text('On-device planner'), findsOneWidget);
  });
}
