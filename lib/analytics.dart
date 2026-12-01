import 'package:flutter/material.dart';

import 'app_store.dart';

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key});

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  String selectedPeriod = 'Week';
  String? _loadError;

  ChronosStore get _store => ChronosStore.instance;

  DateTime get _periodStart {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (selectedPeriod) {
      'Day' => today,
      'Month' => DateTime(now.year, now.month),
      _ => today.subtract(Duration(days: today.weekday - 1)),
    };
  }

  DateTime get _periodEnd => switch (selectedPeriod) {
        'Day' => _periodStart.add(const Duration(days: 1)),
        'Month' => DateTime(_periodStart.year, _periodStart.month + 1),
        _ => _periodStart.add(const Duration(days: 7)),
      };

  bool _isInPeriod(DateTime date) =>
      !date.isBefore(_periodStart) && date.isBefore(_periodEnd);

  List<ChronosTask> get _dueTasks =>
      _store.tasks.where((task) => _isInPeriod(task.dueDate)).toList();

  List<ChronosEvent> get _periodEvents => _store.events.where((event) {
        return event.startsAt.isBefore(_periodEnd) &&
            event.endsAt.isAfter(_periodStart);
      }).toList();

  int get completedTasks => _dueTasks.where((task) => task.isCompleted).length;

  int get totalTasks => _dueTasks.length;

  int get completedActivityCount => _store.tasks.where((task) {
        final completedAt = task.completedAt;
        return task.isCompleted &&
            completedAt != null &&
            _isInPeriod(completedAt);
      }).length;

  int get scheduledMinutes => _periodEvents.fold(0, (total, event) {
        final start = event.startsAt.isBefore(_periodStart)
            ? _periodStart
            : event.startsAt;
        final end =
            event.endsAt.isAfter(_periodEnd) ? _periodEnd : event.endsAt;
        return total + end.difference(start).inMinutes;
      });

  Duration get focusDuration =>
      _store.focusDurationBetween(_periodStart, _periodEnd);

  String get focusTimeText {
    final minutes = focusDuration.inMinutes;
    if (minutes == 0 && focusDuration > Duration.zero) return '<1m';
    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;
    if (hours == 0) return '${remainingMinutes}m';
    if (remainingMinutes == 0) return '${hours}h';
    return '${hours}h ${remainingMinutes}m';
  }

  String get scheduledTimeText {
    final hours = scheduledMinutes ~/ 60;
    final minutes = scheduledMinutes % 60;
    if (hours == 0) return '${minutes}m';
    if (minutes == 0) return '${hours}h';
    return '${hours}h ${minutes}m';
  }

  List<CategoryData> get categories {
    final counts = <String, int>{};
    for (final task in _dueTasks) {
      final category = task.category.trim().isEmpty ? 'Other' : task.category;
      counts.update(category, (count) => count + 1, ifAbsent: () => 1);
    }

    final total = _dueTasks.length;
    return counts.entries
        .map(
          (entry) => CategoryData(
            name: entry.key,
            taskCount: entry.value,
            percentage: total == 0 ? 0 : entry.value / total,
            color: _categoryColor(entry.key),
            icon: _categoryIcon(entry.key),
          ),
        )
        .toList()
      ..sort((a, b) => b.taskCount.compareTo(a.taskCount));
  }

  Color _categoryColor(String category) => switch (category.toLowerCase()) {
        'study' || 'education' => Colors.blue,
        'work' || 'job' => Colors.deepPurple,
        'personal' => Colors.orange,
        'health' || 'fitness' => Colors.green,
        _ => Colors.teal,
      };

  IconData _categoryIcon(String category) => switch (category.toLowerCase()) {
        'study' || 'education' => Icons.school_rounded,
        'work' || 'job' => Icons.work_rounded,
        'personal' => Icons.person_rounded,
        'health' || 'fitness' => Icons.favorite_rounded,
        _ => Icons.category_rounded,
      };

  List<ActivityBucket> get activityBuckets {
    final buckets = <ActivityBucket>[];
    if (selectedPeriod == 'Day') {
      for (var hour = 0; hour < 24; hour += 4) {
        final start = _periodStart.add(Duration(hours: hour));
        buckets.add(
          ActivityBucket(
            label: '${hour.toString().padLeft(2, '0')}:00',
            start: start,
            end: start.add(const Duration(hours: 4)),
          ),
        );
      }
    } else if (selectedPeriod == 'Week') {
      const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      for (var day = 0; day < 7; day++) {
        final start = _periodStart.add(Duration(days: day));
        buckets.add(
          ActivityBucket(
            label: labels[day],
            start: start,
            end: start.add(const Duration(days: 1)),
          ),
        );
      }
    } else {
      for (var week = 0; week < 5; week++) {
        final start = _periodStart.add(Duration(days: week * 7));
        if (!start.isBefore(_periodEnd)) break;
        final end = DateTime(
          start.year,
          start.month,
          start.day + 7,
        );
        buckets.add(
          ActivityBucket(
            label: '${start.day}-${end.subtract(const Duration(days: 1)).day}',
            start: start,
            end: end.isAfter(_periodEnd) ? _periodEnd : end,
          ),
        );
      }
    }
    return buckets;
  }

  int _completedInBucket(ActivityBucket bucket) => _store.tasks.where((task) {
        final completedAt = task.completedAt;
        return task.isCompleted &&
            completedAt != null &&
            !completedAt.isBefore(bucket.start) &&
            completedAt.isBefore(bucket.end);
      }).length;

  double get completionRate {
    return totalTasks == 0 ? 0 : completedTasks / totalTasks;
  }

  @override
  void initState() {
    super.initState();
    _store.addListener(_storeChanged);
    _store.load().catchError((Object error) {
      if (!mounted) return;
      setState(() => _loadError = '$error');
    });
  }

  @override
  void dispose() {
    _store.removeListener(_storeChanged);
    super.dispose();
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  // ---------------- MAIN SCREEN ----------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          'CHRONOS',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            letterSpacing: 2.5,
            color: theme.colorScheme.onSurface,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh analytics',
            onPressed: () {
              setState(() {});
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 35),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildPageHeading(context),
            if (_loadError != null) ...[
              const SizedBox(height: 12),
              Text(
                'Could not load saved activity: $_loadError',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 20),
            buildPeriodSelector(context),
            const SizedBox(height: 22),
            buildOverviewCard(context),
            const SizedBox(height: 25),
            buildSectionHeading(
              context,
              'Productivity Overview',
              'Your activity at a glance',
            ),
            const SizedBox(height: 14),
            buildMetricsGrid(context),
            const SizedBox(height: 27),
            buildSectionHeading(
              context,
              'Activity Trends',
              'Your productivity over time',
            ),
            const SizedBox(height: 14),
            buildActivityChart(context),
            const SizedBox(height: 27),
            buildSectionHeading(
              context,
              'Task Categories',
              'Tasks due in this period, grouped by category',
            ),
            const SizedBox(height: 14),
            buildCategoryCard(context),
            const SizedBox(height: 27),
            buildSectionHeading(
              context,
              'Task Performance',
              'Completion breakdown',
            ),
            const SizedBox(height: 14),
            buildTaskPerformance(context),
            const SizedBox(height: 27),
            buildSectionHeading(
              context,
              'Productivity Insights',
              'Observations from your activity',
            ),
            const SizedBox(height: 14),
            buildInsights(context),
          ],
        ),
      ),
    );
  }

  // ---------------- PAGE HEADING ----------------

  Widget buildPageHeading(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Analytics',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Understand your time. Improve your productivity.',
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'BASED ON SAVED TASKS, EVENTS, AND FOCUS SESSIONS',
          style: TextStyle(
            fontSize: 9,
            letterSpacing: 0.8,
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  // ---------------- PERIOD SELECTOR ----------------

  Widget buildPeriodSelector(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: ['Day', 'Week', 'Month'].map((period) {
          final selected = selectedPeriod == period;

          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  selectedPeriod = period;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: selected ? primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  period,
                  style: TextStyle(
                    color: selected
                        ? Colors.white
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ---------------- OVERVIEW CARD ----------------

  Widget buildOverviewCard(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Overall Productivity',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(
                Icons.auto_graph_rounded,
                color: primary,
                size: 22,
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                height: 112,
                width: 112,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: completionRate,
                        strokeWidth: 10,
                        strokeCap: StrokeCap.round,
                        backgroundColor: theme.dividerColor,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          primary,
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(completionRate * 100).round()}%',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Completed',
                          style: TextStyle(
                            fontSize: 9,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(width: MediaQuery.sizeOf(context).width < 400 ? 14 : 25),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    buildLegend(
                      context,
                      Colors.green,
                      'Completed',
                      '$completedTasks tasks',
                    ),
                    const SizedBox(height: 14),
                    buildLegend(
                      context,
                      Colors.orange,
                      'Remaining',
                      '${totalTasks - completedTasks} tasks',
                    ),
                    const SizedBox(height: 14),
                    buildLegend(
                      context,
                      theme.dividerColor,
                      'Total',
                      '$totalTasks tasks',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildLegend(
    BuildContext context,
    Color color,
    String title,
    String value,
  ) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Container(
          height: 9,
          width: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 11,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // ---------------- SECTION HEADING ----------------

  Widget buildSectionHeading(
    BuildContext context,
    String title,
    String subtitle,
  ) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 11,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  // ---------------- METRICS GRID ----------------

  Widget buildMetricsGrid(BuildContext context) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: MediaQuery.sizeOf(context).width < 400 ? 1.18 : 1.55,
      children: [
        buildMetricCard(
          context,
          'Tasks Due',
          '$totalTasks',
          Icons.assignment_outlined,
          Colors.deepPurple,
        ),
        buildMetricCard(
          context,
          'Tasks Done',
          '$completedTasks',
          Icons.task_alt_rounded,
          Colors.green,
        ),
        buildMetricCard(
          context,
          'Scheduled Hours',
          scheduledTimeText,
          Icons.calendar_month_rounded,
          Colors.deepPurple,
        ),
        buildMetricCard(
          context,
          'Completion Rate',
          '${(completionRate * 100).round()}%',
          Icons.trending_up_rounded,
          Colors.orange,
        ),
        buildMetricCard(
          context,
          'Focus Time',
          focusTimeText,
          Icons.center_focus_strong_rounded,
          Colors.teal,
        ),
        buildMetricCard(
          context,
          'Scheduled Time',
          scheduledTimeText,
          Icons.calendar_month_rounded,
          Colors.deepPurple,
        ),
      ],
    );
  }

  Widget buildMetricCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 21),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                style: TextStyle(
                  fontSize: 10,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------- ACTIVITY CHART ----------------

  Widget buildActivityChart(BuildContext context) {
    final theme = Theme.of(context);
    final buckets = activityBuckets;
    final counts = buckets.map(_completedInBucket).toList();
    final maxCount =
        counts.fold<int>(0, (max, count) => count > max ? count : max);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tasks completed',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Counts use each task’s saved completion time.',
            style: TextStyle(
              fontSize: 10,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 25),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(buckets.length, (index) {
                final count = counts[index];
                final value = maxCount == 0 ? 0.0 : count / maxCount;
                final isHighest = count > 0 && count == maxCount;

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          '$count',
                          style: TextStyle(
                            fontSize: 8,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              heightFactor: value,
                              child: Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: isHighest
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.primary
                                          .withOpacity(0.35),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(7),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          buckets[index].label,
                          style: TextStyle(
                            fontSize: 8,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- CATEGORY DISTRIBUTION ----------------

  Widget buildCategoryCard(BuildContext context) {
    final theme = Theme.of(context);

    if (categories.isEmpty) {
      return _emptyDataCard(
        context,
        'No tasks are due in this period.',
      );
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        children: categories.map((category) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 19),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      height: 34,
                      width: 34,
                      decoration: BoxDecoration(
                        color: category.color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        category.icon,
                        color: category.color,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        category.name,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${category.taskCount} ${category.taskCount == 1 ? 'task' : 'tasks'}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: category.percentage,
                    minHeight: 7,
                    backgroundColor: theme.dividerColor,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      category.color,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ---------------- TASK PERFORMANCE ----------------

  Widget buildTaskPerformance(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tasks with a due date in this period',
            style: TextStyle(
              fontSize: 10,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Task completion',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '$completedTasks / $totalTasks',
                style: TextStyle(
                  color: primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: completionRate,
              minHeight: 11,
              backgroundColor: theme.dividerColor,
              valueColor: AlwaysStoppedAnimation<Color>(primary),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: buildPerformanceStat(
                  context,
                  'Completed',
                  '$completedTasks',
                  Colors.green,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: buildPerformanceStat(
                  context,
                  'Remaining',
                  '${totalTasks - completedTasks}',
                  Colors.orange,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildPerformanceStat(
    BuildContext context,
    String title,
    String value,
    Color color,
  ) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- PRODUCTIVITY INSIGHTS ----------------

  Widget buildInsights(BuildContext context) {
    final theme = Theme.of(context);

    final insights = <Map<String, Object>>[];
    if (totalTasks == 0 &&
        _periodEvents.isEmpty &&
        focusDuration == Duration.zero) {
      insights.add({
        'icon': Icons.insights_outlined,
        'title': 'No activity recorded yet',
        'description':
            'Add tasks, schedule events, or record a focus session to see insights.',
        'color': Colors.blue,
      });
    } else {
      if (totalTasks > 0) {
        insights.add({
          'icon': Icons.task_alt_rounded,
          'title': '$completedTasks of $totalTasks due tasks completed',
          'description':
              'Completion rate for tasks with due dates in the selected period.',
          'color': Colors.green,
        });
      }
      if (_periodEvents.isNotEmpty) {
        insights.add({
          'icon': Icons.calendar_month_rounded,
          'title':
              '${_periodEvents.length} scheduled ${_periodEvents.length == 1 ? 'event' : 'events'}',
          'description':
              'These events account for $scheduledTimeText in your saved schedule.',
          'color': Colors.deepPurple,
        });
      }
      if (focusDuration > Duration.zero) {
        insights.add({
          'icon': Icons.center_focus_strong_rounded,
          'title': '$focusTimeText of focus time recorded',
          'description':
              'Counts only time spent in saved focus-session intervals during this period.',
          'color': Colors.teal,
        });
      }
      if (completedActivityCount == 0) {
        insights.add({
          'icon': Icons.history_rounded,
          'title': 'No completions recorded in this period',
          'description':
              'Mark tasks complete to record activity and populate the completion trend.',
          'color': Colors.orange,
        });
      }
    }

    return Column(
      children: insights.map((insight) {
        final color = insight['color'] as Color;

        return Container(
          margin: const EdgeInsets.only(bottom: 11),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 38,
                width: 38,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  insight['icon'] as IconData,
                  color: color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      insight['title'] as String,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      insight['description'] as String,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _emptyDataCard(BuildContext context, String message) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Text(
        message,
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class ActivityBucket {
  const ActivityBucket({
    required this.label,
    required this.start,
    required this.end,
  });

  final String label;
  final DateTime start;
  final DateTime end;
}

class CategoryData {
  final String name;
  final int taskCount;
  final double percentage;
  final Color color;
  final IconData icon;

  CategoryData({
    required this.name,
    required this.taskCount,
    required this.percentage,
    required this.color,
    required this.icon,
  });
}
