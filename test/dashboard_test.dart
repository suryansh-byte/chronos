import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:chronos/analytics.dart';
import 'package:chronos/app_store.dart';
import 'package:chronos/assistant.dart';
import 'package:chronos/auth_service.dart';
import 'package:chronos/clock.dart';
import 'package:chronos/copilot_service.dart';
import 'package:chronos/dashboard.dart';
import 'package:chronos/firebase_sync_service.dart';
import 'package:chronos/login.dart';
import 'package:chronos/main.dart' as app;
import 'package:chronos/profile.dart';
import 'package:chronos/route_names.dart';
import 'package:chronos/schedule.dart';
import 'package:chronos/signup.dart';
import 'package:chronos/tasks.dart';
import 'package:chronos/theme_controller.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ChronosStore.instance.load();
  });
  test('Copilot service sends a prompt and returns its reply', () async {
    final service = CopilotService(
      baseUri: Uri.parse('http://127.0.0.1:4317'),
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/chat');
        expect(jsonDecode(request.body), {'message': 'Plan my day'});
        return http.Response(
          jsonEncode({'reply': 'Here is a plan.'}),
          200,
        );
      }),
    );
    addTearDown(service.close);

    expect(await service.sendMessage('Plan my day'), 'Here is a plan.');
  });

  test('Copilot service surfaces backend errors', () async {
    final service = CopilotService(
      baseUri: Uri.parse('http://127.0.0.1:4317'),
      client: MockClient((_) async => http.Response(
            jsonEncode({'error': 'Copilot sign-in is required.'}),
            502,
          )),
    );
    addTearDown(service.close);

    await expectLater(
      service.sendMessage('Hello'),
      throwsA(
        isA<CopilotServiceException>().having(
          (error) => error.message,
          'message',
          'Copilot sign-in is required.',
        ),
      ),
    );
  });

  testWidgets('all nine screens render without exceptions', (tester) async {
    final screens = <Widget>[
      const LoginPage(),
      const SignupPage(),
      const Dashboard(),
      const ClockPage(),
      const SchedulePage(),
      const TasksPage(),
      const AssistantPage(),
      const ProfilePage(),
      const AnalyticsPage(),
    ];

    for (final screen in screens) {
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '${screen.runtimeType}');
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('all nine screens adapt to phone and tablet sizes', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final screens = <Widget>[
      const LoginPage(),
      const SignupPage(),
      const Dashboard(),
      const ClockPage(),
      const SchedulePage(),
      const TasksPage(),
      const AssistantPage(),
      const ProfilePage(),
      const AnalyticsPage(),
    ];

    for (final size in [const Size(320, 568), const Size(1024, 768)]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;

      for (final screen in screens) {
        await tester.pumpWidget(MaterialApp(home: screen));
        await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: '${screen.runtimeType} at $size',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    }
  });

  testWidgets('dashboard tabs match their stack positions', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Dashboard()));

    const destinations = ['Home', 'Clock', 'Schedule', 'Tasks', 'AI'];
    for (var index = 0; index < destinations.length; index++) {
      await tester.tap(find.text(destinations[index]).first);
      await tester.pump();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        index,
      );
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('central route table opens app destinations', (tester) async {
    await tester.pumpWidget(
      app.ChronosApp(
        authService: _FakeAuthService(Stream.value(null)),
        cloudSync: _FakeCloudSync(),
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));

    navigator.pushNamed(ChronosRoutes.dashboard);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);

    navigator.pushNamed(ChronosRoutes.profile);
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);

    navigator.pushNamed(ChronosRoutes.analytics);
    await tester.pumpAndSettle();
    expect(find.text('Analytics'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('authenticated sessions open the dashboard', (tester) async {
    const user = ChronosUser(
      id: 'firebase-user-id',
      name: 'Chronos Tester',
      email: 'tester@example.com',
    );
    await tester.pumpWidget(
      app.ChronosApp(
        authService: _FakeAuthService(Stream.value(user)),
        cloudSync: _FakeCloudSync(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(ChronosStore.instance.user.id, user.id);

    await tester.pumpWidget(const SizedBox.shrink());
    await ChronosStore.instance.setAuthenticatedUser(null);
  });

  testWidgets('Google account identity appears in Profile', (tester) async {
    const user = ChronosUser(
      id: 'firebase-user-id',
      name: 'Chronos Tester',
      email: 'tester@example.com',
    );
    await ChronosStore.instance.setAuthenticatedUser(user);

    await tester.pumpWidget(const MaterialApp(home: ProfilePage()));
    expect(find.text('Chronos Tester'), findsOneWidget);
    expect(find.text('tester@example.com'), findsOneWidget);
    expect(find.text('Account ID: firebase-user-id'), findsOneWidget);

    await ChronosStore.instance.setAuthenticatedUser(null);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('analytics reflects saved task and schedule activity', (
    tester,
  ) async {
    final now = DateTime.now();
    final dueDate = DateTime(now.year, now.month, now.day, 23, 59);
    final completedTask = ChronosTask(
      id: 'analytics-completed',
      title: 'Completed analytics test',
      description: '',
      category: 'Study',
      dueDate: dueDate,
      priority: TaskPriority.medium,
      isCompleted: true,
      completedAt: now,
    );
    final pendingTask = ChronosTask(
      id: 'analytics-pending',
      title: 'Pending analytics test',
      description: '',
      category: 'Work',
      dueDate: dueDate,
      priority: TaskPriority.high,
    );
    final event = ChronosEvent(
      id: 'analytics-event',
      title: 'Analytics test event',
      description: '',
      startsAt: now,
      endsAt: now.add(const Duration(hours: 1)),
    );

    await ChronosStore.instance.saveTask(completedTask);
    await ChronosStore.instance.saveTask(pendingTask);
    await ChronosStore.instance.saveEvent(event);

    await tester.pumpWidget(const MaterialApp(home: AnalyticsPage()));
    await tester.pumpAndSettle();

    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('1h'), findsNWidgets(2));
    expect(find.text('1 task'), findsNWidgets(2));
    expect(
      find.text('BASED ON SAVED TASKS, EVENTS, AND FOCUS SESSIONS'),
      findsOneWidget,
    );
    expect(
        find.text('DEMO DATA · NOT CONNECTED TO YOUR ACTIVITY'), findsNothing);

    await ChronosStore.instance.deleteTask(completedTask.id);
    await ChronosStore.instance.deleteTask(pendingTask.id);
    await ChronosStore.instance.deleteEvent(event.id);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('dashboard opens Profile and Analytics from Home', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(
      home: const Dashboard(),
      routes: {
        ChronosRoutes.profile: (_) => ProfilePage(onLogout: () async {}),
        ChronosRoutes.analytics: (_) => const AnalyticsPage(),
      },
    ));

    final profileAvatar = find.ancestor(
      of: find.byType(CircleAvatar).first,
      matching: find.byType(InkWell),
    );
    await tester.tap(profileAvatar);
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Analytics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Analytics').first);
    await tester.pumpAndSettle();
    expect(find.text('Analytics'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Profile theme selection updates the app theme', (tester) async {
    chronosThemeMode.value = ThemeMode.system;

    await tester.pumpWidget(
      ValueListenableBuilder<ThemeMode>(
        valueListenable: chronosThemeMode,
        builder: (context, mode, child) => MaterialApp(
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          themeMode: mode,
          home: const ProfilePage(),
        ),
      ),
    );

    await tester.ensureVisible(find.text('Theme'));
    await tester.pumpAndSettle();
    const themeOptions = {
      'Dark': ThemeMode.dark,
      'Light': ThemeMode.light,
      'System Default': ThemeMode.system,
    };

    for (final option in themeOptions.entries) {
      await tester.ensureVisible(find.text('Theme'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Theme'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(option.key));
      await tester.pumpAndSettle();

      expect(chronosThemeMode.value, option.value);
      expect(
        Theme.of(tester.element(find.byType(ProfilePage))).brightness,
        option.value == ThemeMode.dark ? Brightness.dark : Brightness.light,
      );
    }

    chronosThemeMode.value = ThemeMode.system;
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Login and signup follow the selected app theme', (tester) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      final theme =
          brightness == Brightness.light ? ThemeData.light() : ThemeData.dark();
      final mode =
          brightness == Brightness.light ? ThemeMode.light : ThemeMode.dark;
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(brightness),
        theme: ThemeData.light(),
        darkTheme: ThemeData.dark(),
        themeMode: mode,
        home: const LoginPage(),
      ));
      final loginHeading = tester.widget<Text>(find.text('Log in').first);
      expect(loginHeading.style?.color, theme.colorScheme.onSurface);

      await tester.pumpWidget(MaterialApp(
        key: ValueKey(brightness),
        theme: ThemeData.light(),
        darkTheme: ThemeData.dark(),
        themeMode: mode,
        home: const SignupPage(),
      ));
      final signupHeading = tester.widget<Text>(find.text('Sign Up'));
      expect(signupHeading.style?.color, theme.colorScheme.onSurface);
    }

    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('store persists profiles and assistant conversation history', () async {
    final store = ChronosStore.instance;
    final originalSettings = store.settings;
    final preferences = await SharedPreferences.getInstance();

    await store.updateSettings(
      store.settings.copyWith(name: 'Test User', email: 'test@example.com'),
    );
    expect(store.user.name, 'Test User');
    expect(store.user.email, 'test@example.com');
    expect(preferences.getString('chronos.user.v1'), contains('Test User'));

    final message = ChronosChatMessage(
      text: 'Plan my day',
      isUser: true,
      time: DateTime.utc(2026, 12, 1),
    );
    await store.saveChatMessage(message);
    expect(store.chatMessages.last.text, 'Plan my day');
    expect(
      preferences.getString('chronos.assistant.messages.v1'),
      contains('Plan my day'),
    );

    await store.clearChatMessages();
    expect(store.chatMessages, isEmpty);
    await store.updateSettings(originalSettings);
  });

  test('completed tasks retain their completion timestamp', () {
    final completedAt = DateTime.utc(2026, 12, 1, 8);
    final task = ChronosTask(
      id: 'test-task',
      title: 'Test task',
      description: '',
      category: 'Study',
      dueDate: DateTime.utc(2026, 12, 2),
      priority: TaskPriority.high,
      isCompleted: true,
      completedAt: completedAt,
    );

    final restored = ChronosTask.fromJson(task.toJson());
    expect(restored.isCompleted, isTrue);
    expect(restored.completedAt, completedAt);
    expect(
      restored.copyWith(isCompleted: false).completedAt,
      isNull,
    );
  });
}

class _FakeAuthService implements ChronosAuthService {
  _FakeAuthService(this._authStateChanges);

  final Stream<ChronosUser?> _authStateChanges;

  @override
  Stream<ChronosUser?> get authStateChanges => _authStateChanges;

  @override
  Future<ChronosUser?> signInWithGoogle() async => null;

  @override
  Future<void> signOut() async {}
}

class _FakeCloudSync implements ChronosCloudSync {
  @override
  final ValueNotifier<String?> status = ValueNotifier(null);

  @override
  Future<void> startForUser(ChronosUser user) async {}

  @override
  Future<void> stop() async {}
}
