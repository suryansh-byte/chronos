import 'dart:async';
import 'package:flutter/material.dart';

import 'app_store.dart';
import 'assistant.dart';
import 'clock.dart';
import 'route_names.dart';
import 'schedule.dart';
import 'tasks.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  static const homeIndex = 0;
  static const clockIndex = 1;
  static const scheduleIndex = 2;
  static const tasksIndex = 3;
  static const assistantIndex = 4;

  int selectedIndex = homeIndex;
  late Timer timer;
  DateTime currentTime = DateTime.now();
  final GlobalKey<ClockPageState> _clockKey = GlobalKey<ClockPageState>();
  final GlobalKey<TasksPageState> _tasksKey = GlobalKey<TasksPageState>();
  final GlobalKey<SchedulePageState> _scheduleKey =
      GlobalKey<SchedulePageState>();

  @override
  void initState() {
    super.initState();

    timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          currentTime = DateTime.now();
        });
      }
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  String get formattedTime {
    int hour = currentTime.hour;
    int minute = currentTime.minute;
    String period = hour >= 12 ? 'PM' : 'AM';

    hour = hour % 12;
    if (hour == 0) hour = 12;

    return '${hour.toString().padLeft(2, '0')}:'
        '${minute.toString().padLeft(2, '0')} $period';
  }

  String get formattedDate {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];

    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];

    return '${weekdays[currentTime.weekday - 1]}, '
        '${currentTime.day} ${months[currentTime.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: IndexedStack(
          index: selectedIndex,
          children: [
            buildHomePage(context),
            ClockPage(key: _clockKey),
            SchedulePage(key: _scheduleKey),
            TasksPage(key: _tasksKey),
            const AssistantPage(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        backgroundColor: theme.bottomAppBarTheme.color ?? theme.cardColor,
        indicatorColor: primary.withValues(alpha: 0.12),
        elevation: 0,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.access_time_rounded),
            label: 'Clock',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Schedule',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_rounded),
            label: 'Tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            label: 'AI',
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // HOME DASHBOARD
  // --------------------------------------------------

  Widget buildHomePage(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return AnimatedBuilder(
      animation: ChronosStore.instance,
      builder: (context, child) {
        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // HEADER
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 10),
                child: Row(
                  children: [
                    Text(
                      'CHRONOS',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.5,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Notification settings',
                      onPressed: _openProfile,
                      icon: const Icon(Icons.notifications_none_rounded),
                    ),
                    const SizedBox(width: 5),
                    InkWell(
                      onTap: _openProfile,
                      borderRadius: BorderRadius.circular(25),
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: primary.withValues(alpha: 0.12),
                        child: Icon(
                          Icons.person_outline_rounded,
                          color: primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // GREETING
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      getGreeting(),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      formattedDate,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // LIVE CLOCK
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: buildClockCard(context),
              ),
            ),

            // NEXT ALARM
            SliverToBoxAdapter(
              child: sectionTitle(
                context,
                'Next Alarm',
                'View all',
                () {
                  setState(() {
                    selectedIndex = clockIndex;
                  });
                },
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: buildAlarmCard(context),
              ),
            ),

            // TODAY'S SCHEDULE
            SliverToBoxAdapter(
              child: sectionTitle(
                context,
                "Today's Schedule",
                'See all',
                () {
                  setState(() {
                    selectedIndex = scheduleIndex;
                  });
                },
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: buildScheduleCard(context),
              ),
            ),

            // AI DAILY INSIGHT
            SliverToBoxAdapter(
              child: sectionTitle(context, 'AI Daily Insight'),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: buildAIInsight(context),
              ),
            ),

            // TASK PROGRESS
            SliverToBoxAdapter(
              child: sectionTitle(
                context,
                "Today's Tasks",
                'View tasks',
                () {
                  setState(() {
                    selectedIndex = tasksIndex;
                  });
                },
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: buildTaskCard(context),
              ),
            ),

            // QUICK ACTIONS
            SliverToBoxAdapter(
              child: sectionTitle(context, 'Quick Actions'),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                child: buildQuickActions(context),
              ),
            ),
          ],
        );
      },
    );
  }

  // --------------------------------------------------
  // LIVE CLOCK CARD
  // --------------------------------------------------

  Widget buildClockCard(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: 28,
        horizontal: 22,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: theme.dividerColor,
        ),
      ),
      child: Column(
        children: [
          Text(
            'CURRENT TIME',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 2,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formattedTime,
              style: TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.circle,
                size: 8,
                color: primary,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'Your day, perfectly timed.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // NEXT ALARM CARD
  // --------------------------------------------------

  Widget buildAlarmCard(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final activeAlarms =
        ChronosStore.instance.alarms.where((alarm) => alarm.enabled);
    final ChronosAlarm? alarm =
        activeAlarms.isEmpty ? null : activeAlarms.first;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              Icons.alarm_rounded,
              color: primary,
              size: 27,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alarm == null
                      ? 'No alarm set'
                      : TimeOfDay(hour: alarm.hour, minute: alarm.minute)
                          .format(context),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  alarm?.label ?? 'Add an alarm to get started',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (alarm != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: primary,
                  size: 20,
                ),
                const SizedBox(height: 5),
                Text(
                  'Enabled',
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // TODAY'S SCHEDULE
  // --------------------------------------------------

  Widget buildScheduleCard(BuildContext context) {
    final theme = Theme.of(context);
    final today = DateUtils.dateOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));
    final events = ChronosStore.instance.events
        .where(
          (event) =>
              !event.startsAt.isBefore(today) &&
              event.startsAt.isBefore(tomorrow),
        )
        .toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: events.isEmpty
          ? const Align(
              alignment: Alignment.centerLeft,
              child: Text('No events scheduled for today.'),
            )
          : Column(
              children:
                  List.generate(events.length > 3 ? 3 : events.length, (index) {
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == events.length - 1 || index == 2 ? 0 : 22,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 80,
                        child: Text(
                          TimeOfDay.fromDateTime(events[index].startsAt)
                              .format(context),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(top: 3),
                        decoration: BoxDecoration(
                          color: events[index].startsAt.isBefore(DateTime.now())
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              events[index].title,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              events[index].startsAt.isBefore(DateTime.now())
                                  ? 'In progress'
                                  : 'Upcoming',
                              style: TextStyle(
                                fontSize: 11,
                                color: events[index]
                                        .startsAt
                                        .isBefore(DateTime.now())
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
    );
  }

  // --------------------------------------------------
  // AI DAILY INSIGHT
  // --------------------------------------------------

  Widget buildAIInsight(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: primary.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                color: primary,
                size: 21,
              ),
              const SizedBox(width: 9),
              Text(
                'CHRONOS AI',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  color: primary,
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              Text(
                'ON-DEVICE',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            'Plan with your real schedule.',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Get a practical plan from your saved tasks, deadlines, and events. '
            'Your data stays in CHRONOS.',
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.5,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 15),
          GestureDetector(
            onTap: () {
              setState(() {
                selectedIndex = assistantIndex;
              });
            },
            child: Row(
              children: [
                Text(
                  'Plan with CHRONOS AI',
                  style: TextStyle(
                    color: primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 7),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 17,
                  color: primary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // TASK PROGRESS
  // --------------------------------------------------

  Widget buildTaskCard(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    final tasks = ChronosStore.instance.tasks
        .where((task) => DateUtils.isSameDay(task.dueDate, DateTime.now()))
        .toList();
    final completed = tasks.where((task) => task.isCompleted).length;
    final total = tasks.length;
    final progress = total == 0 ? 0.0 : completed / total;

    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                total == 0
                    ? 'No tasks due today'
                    : '$completed of $total tasks completed',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '${(progress * 100).round()}%',
                style: TextStyle(
                  color: primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: theme.dividerColor,
              color: primary,
            ),
          ),
          const SizedBox(height: 15),
          if (tasks.isEmpty)
            Text(
              'Create a task to track your progress here.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            ...tasks.take(5).map(
                  (task) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: taskRow(context, task.title, task.isCompleted),
                  ),
                ),
        ],
      ),
    );
  }

  Widget taskRow(BuildContext context, String title, bool isDone) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Row(
      children: [
        Icon(
          isDone ? Icons.check_circle_rounded : Icons.circle_outlined,
          size: 19,
          color: isDone ? primary : theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              color: theme.colorScheme.onSurface,
              decoration:
                  isDone ? TextDecoration.lineThrough : TextDecoration.none,
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // QUICK ACTIONS
  // --------------------------------------------------

  Widget buildQuickActions(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 2.7,
      children: [
        quickAction(
          context,
          Icons.alarm_add_rounded,
          'Add Alarm',
          () => _openDestination(
            clockIndex,
            () => _clockKey.currentState?.addAlarm(),
          ),
        ),
        quickAction(
          context,
          Icons.add_task_rounded,
          'Add Task',
          () => _openDestination(
            tasksIndex,
            () => _tasksKey.currentState?.showTaskForm(),
          ),
        ),
        quickAction(
          context,
          Icons.event_available_rounded,
          'Add Event',
          () => _openDestination(
            scheduleIndex,
            () => _scheduleKey.currentState?.showEventForm(),
          ),
        ),
        quickAction(
          context,
          Icons.auto_awesome_rounded,
          'Ask AI',
          () => _openDestination(assistantIndex),
        ),
        quickAction(
          context,
          Icons.insights_rounded,
          'Analytics',
          () {
            Navigator.pushNamed(context, ChronosRoutes.analytics);
          },
        ),
      ],
    );
  }

  void _openDestination(int index, [VoidCallback? afterFrame]) {
    setState(() => selectedIndex = index);
    if (afterFrame != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) afterFrame();
      });
    }
  }

  void _openProfile() {
    Navigator.pushNamed(context, ChronosRoutes.profile);
  }

  Widget quickAction(
    BuildContext context,
    IconData icon,
    String title,
    VoidCallback onTap,
  ) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Row(
          children: [
            Icon(icon, color: primary, size: 21),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                title,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // SECTION TITLE
  // --------------------------------------------------

  Widget sectionTitle(
    BuildContext context,
    String title, [
    String? action,
    VoidCallback? onTap,
  ]) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (action != null)
            GestureDetector(
              onTap: onTap,
              child: Text(
                action,
                style: TextStyle(
                  color: primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // HELPER FUNCTIONS
  // --------------------------------------------------

  String getGreeting() {
    int hour = currentTime.hour;

    if (hour < 12) {
      return 'Good Morning!';
    } else if (hour < 17) {
      return 'Good Afternoon!';
    } else {
      return 'Good Evening!';
    }
  }

  void showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
