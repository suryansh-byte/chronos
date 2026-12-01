import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chronos/analytics.dart';
import 'package:chronos/app_store.dart';

void main() {
  final store = ChronosStore.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.reloadForTesting();
  });

  test('focus sessions save, reload, and resume with actual elapsed time',
      () async {
    final start = DateTime(2026, 12, 1, 9);
    await store.startFocusSession(at: start);
    await store.pauseFocusSession(at: start.add(const Duration(minutes: 15)));
    await store.resumeFocusSession(at: start.add(const Duration(minutes: 20)));

    await store.reloadForTesting();

    final restored = store.activeFocusSession!;
    expect(restored.isRunning, isTrue);
    expect(
      restored.elapsedDuration(start.add(const Duration(minutes: 25))),
      const Duration(minutes: 20),
    );

    await store.finishFocusSession(at: start.add(const Duration(minutes: 30)));
    await store.reloadForTesting();

    expect(store.activeFocusSession, isNull);
    expect(store.focusSessions.single.isFinished, isTrue);
    expect(
      store.focusSessions.single.elapsedDuration(),
      const Duration(minutes: 25),
    );
  });

  test('tasks persist across reloads, edits, and deletes', () async {
    final task = ChronosTask(
      id: 'persistent-task',
      title: 'Review notes',
      description: 'Chapter 4',
      category: 'Study',
      dueDate: DateTime(2026, 12, 2),
      priority: TaskPriority.high,
    );

    await store.saveTask(task);
    await store.reloadForTesting();
    expect(store.tasks.single.title, 'Review notes');

    await store.saveTask(store.tasks.single.copyWith(title: 'Finish notes'));
    await store.reloadForTesting();
    expect(store.tasks.single.title, 'Finish notes');

    await store.deleteTask(task.id);
    await store.reloadForTesting();
    expect(store.tasks, isEmpty);
  });

  testWidgets('analytics shows real focus duration for selected periods',
      (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 9);
    await store.saveFocusSession(
      ChronosFocusSession(
        id: 'analytics-focus',
        startedAt: today,
        intervals: [
          ChronosFocusInterval(
            startedAt: today,
            endedAt: today.add(const Duration(minutes: 35)),
          ),
        ],
        finishedAt: today.add(const Duration(minutes: 35)),
      ),
    );

    await tester.pumpWidget(
      const MaterialApp(home: AnalyticsPage()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Focus Time'), findsOneWidget);
    expect(find.text('35m'), findsOneWidget);

    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.text('35m'), findsOneWidget);

    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.text('35m'), findsOneWidget);
  });
}
