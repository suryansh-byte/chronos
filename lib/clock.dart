import 'dart:async';
import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import 'app_store.dart';
import 'notification_service.dart';

class ClockPage extends StatefulWidget {
  const ClockPage({super.key});

  @override
  State<ClockPage> createState() => ClockPageState();
}

class ClockPageState extends State<ClockPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController tabController;
  late Timer updateTimer;

  List<ChronosAlarm> get alarms => ChronosStore.instance.alarms;

  DateTime currentTime = DateTime.now();

  // Stopwatch
  final Stopwatch stopwatch = Stopwatch();
  Duration stopwatchDuration = Duration.zero;
  final List<String> laps = [];

  // Countdown timer
  int remainingSeconds = 300;
  int selectedSeconds = 300;
  bool timerRunning = false;
  DateTime? timerEndsAt;

  @override
  void initState() {
    super.initState();

    tabController = TabController(length: 5, vsync: this);
    WidgetsBinding.instance.addObserver(this);
    ChronosStore.instance.addListener(_storeChanged);
    ChronosStore.instance.load();
    _restoreTimer();

    updateTimer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!mounted) return;

        setState(() {
          currentTime = DateTime.now();

          if (stopwatch.isRunning) {
            stopwatchDuration = stopwatch.elapsed;
          }

          if (timerRunning && timerEndsAt != null) {
            remainingSeconds =
                timerEndsAt!.difference(DateTime.now()).inSeconds;
            if (remainingSeconds <= 0) {
              remainingSeconds = 0;
              timerRunning = false;
              timerEndsAt = null;
              _finishTimer();
            }
          }
        });
      },
    );
  }

  @override
  void dispose() {
    updateTimer.cancel();
    stopwatch.stop();
    WidgetsBinding.instance.removeObserver(this);
    ChronosStore.instance.removeListener(_storeChanged);
    tabController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && timerRunning) {
      _updateCountdown();
    }
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _restoreTimer() async {
    final end = await ChronosStore.instance.loadTimerEnd();
    if (!mounted || end == null) return;
    final remaining = end.difference(DateTime.now()).inSeconds;
    setState(() {
      timerEndsAt = remaining > 0 ? end : null;
      remainingSeconds = remaining > 0 ? remaining : 0;
      timerRunning = remaining > 0;
    });
    if (remaining <= 0) await _finishTimer();
  }

  void _updateCountdown() {
    final end = timerEndsAt;
    if (end == null) return;
    final remaining = end.difference(DateTime.now()).inSeconds;
    setState(() {
      remainingSeconds = remaining > 0 ? remaining : 0;
      timerRunning = remaining > 0;
      if (remaining <= 0) timerEndsAt = null;
    });
    if (remaining <= 0) _finishTimer();
  }

  Future<void> _finishTimer() async {
    await ChronosStore.instance.saveTimerEnd(null);
    if (ChronosStore.instance.settings.notificationsEnabled) {
      await ChronosNotifications.instance.cancelTimer();
    }
    if (mounted) showTimerFinished();
  }

  // ---------------- HELPERS ----------------

  String formatTime(DateTime date) {
    int hour = date.hour % 12;
    if (hour == 0) hour = 12;

    String period = date.hour >= 12 ? 'PM' : 'AM';

    return '${hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')} $period';
  }

  String formatStopwatch(Duration duration) {
    String hours = duration.inHours.toString().padLeft(2, '0');
    String minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    String seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    String milliseconds =
        ((duration.inMilliseconds % 1000) ~/ 10).toString().padLeft(2, '0');

    return '$hours:$minutes:$seconds.$milliseconds';
  }

  String formatCountdown(int seconds) {
    int hours = seconds ~/ 3600;
    int minutes = (seconds % 3600) ~/ 60;
    int secs = seconds % 60;

    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}';
  }

  String getDate() {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];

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

    return '${days[currentTime.weekday - 1]}, '
        '${currentTime.day} ${months[currentTime.month - 1]} '
        '${currentTime.year}';
  }

  // ---------------- MAIN SCREEN ----------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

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
            onPressed: () {
              tabController.animateTo(4);
            },
            icon: const Icon(Icons.public_rounded),
            tooltip: 'World Clock',
          ),
        ],
        bottom: TabBar(
          controller: tabController,
          isScrollable: true,
          indicatorColor: primary,
          labelColor: primary,
          unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
          tabs: const [
            Tab(text: 'Clock'),
            Tab(text: 'Alarms'),
            Tab(text: 'Stopwatch'),
            Tab(text: 'Timer'),
            Tab(text: 'World'),
          ],
        ),
      ),
      body: TabBarView(
        controller: tabController,
        children: [
          buildDigitalClock(context),
          buildAlarms(context),
          buildStopwatch(context),
          buildTimer(context),
          buildWorldClock(context),
        ],
      ),
    );
  }

  // ---------------- DIGITAL CLOCK ----------------

  Widget buildDigitalClock(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          const SizedBox(height: 35),
          Icon(
            Icons.access_time_rounded,
            size: 35,
            color: primary,
          ),
          const SizedBox(height: 20),
          Text(
            'CURRENT TIME',
            style: TextStyle(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 3,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 18),
          FittedBox(
            child: Text(
              formatTime(currentTime),
              style: TextStyle(
                fontSize: 65,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            getDate(),
            style: TextStyle(
              fontSize: 15,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 40),
          buildInfoCard(
            context,
            Icons.calendar_today_rounded,
            'Today',
            getDate(),
          ),
          const SizedBox(height: 15),
          buildInfoCard(
            context,
            Icons.alarm_rounded,
            'Active Alarms',
            '${alarms.where((alarm) => alarm.enabled).length} alarms enabled',
          ),
          const SizedBox(height: 15),
          buildInfoCard(
            context,
            Icons.timer_outlined,
            'Timer',
            'Ready to start',
          ),
          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                tabController.animateTo(1);
              },
              icon: const Icon(Icons.alarm_add_rounded),
              label: const Text('Manage Alarms'),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- ALARMS ----------------

  Widget buildAlarms(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 25, 22, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Your Alarms',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: addAlarm,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: alarms.isEmpty
              ? Center(
                  child: Text(
                    'No alarms added yet.',
                    style: TextStyle(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: alarms.length,
                  itemBuilder: (context, index) {
                    final alarm = alarms[index];
                    final time = TimeOfDay(
                      hour: alarm.hour,
                      minute: alarm.minute,
                    );

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(18),
                      decoration: cardDecoration(context),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: primary.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.alarm_rounded,
                              color: primary,
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  time.format(context),
                                  style:
                                      theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '${alarm.label} · ${_weekdayLabel(alarm.weekdays)}',
                                  style: TextStyle(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: alarm.enabled,
                            activeThumbColor: primary,
                            onChanged: (value) => _saveAlarm(
                              alarm.copyWith(enabled: value),
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'edit') {
                                editAlarm(index);
                              } else if (value == 'delete') {
                                _deleteAlarm(alarm);
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> addAlarm() async {
    await showAlarmForm();
  }

  Future<void> editAlarm(int index) async {
    await showAlarmForm(alarm: alarms[index]);
  }

  Future<void> showAlarmForm({ChronosAlarm? alarm}) async {
    final controller = TextEditingController(text: alarm?.label ?? '');
    final formKey = GlobalKey<FormState>();
    var time = TimeOfDay(
      hour: alarm?.hour ?? 7,
      minute: alarm?.minute ?? 0,
    );
    var weekdays = <int>{...?alarm?.weekdays};

    final result = await showModalBottomSheet<ChronosAlarm>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, updateSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              8,
              22,
              MediaQuery.viewInsetsOf(context).bottom + 20,
            ),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    alarm == null ? 'Add Alarm' : 'Edit Alarm',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: controller,
                    maxLength: 50,
                    decoration: const InputDecoration(
                      labelText: 'Alarm label',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter an alarm label.'
                        : null,
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: time,
                      );
                      if (picked != null) updateSheet(() => time = picked);
                    },
                    icon: const Icon(Icons.access_time_rounded),
                    label: Text('Time: ${time.format(context)}'),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Repeat',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (var day = 1; day <= 7; day++)
                        ChoiceChip(
                          label: Text(
                            const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][day - 1],
                          ),
                          selected: weekdays.contains(day),
                          onSelected: (selected) => updateSheet(() {
                            if (selected) {
                              weekdays.add(day);
                            } else {
                              weekdays.remove(day);
                            }
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () {
                      if (!formKey.currentState!.validate()) return;
                      Navigator.pop(
                        sheetContext,
                        ChronosAlarm(
                          id: alarm?.id ??
                              DateTime.now().microsecondsSinceEpoch.toString(),
                          hour: time.hour,
                          minute: time.minute,
                          label: controller.text.trim(),
                          enabled: alarm?.enabled ?? true,
                          weekdays: weekdays.toList()..sort(),
                        ),
                      );
                    },
                    child: Text(alarm == null ? 'Save Alarm' : 'Save Changes'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    controller.dispose();
    if (result != null) await _saveAlarm(result);
  }

  Future<void> _saveAlarm(ChronosAlarm alarm) async {
    try {
      await ChronosStore.instance.saveAlarm(alarm);
      final settings = ChronosStore.instance.settings;
      if (settings.notificationsEnabled && settings.alarmNotifications) {
        await ChronosNotifications.instance.scheduleAlarm(alarm);
      } else {
        if (alarm.enabled && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Alarm saved. Enable notifications in Profile to receive it.',
              ),
            ),
          );
        }
      }
    } on Exception catch (error) {
      if (mounted) _showClockError('Could not save alarm: $error');
    }
  }

  Future<void> _deleteAlarm(ChronosAlarm alarm) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete alarm?'),
        content: Text('Delete "${alarm.label}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete != true) return;
    try {
      await ChronosStore.instance.deleteAlarm(alarm.id);
      final settings = ChronosStore.instance.settings;
      if (settings.notificationsEnabled && settings.alarmNotifications) {
        await ChronosNotifications.instance.cancelAlarm(alarm.id);
      }
    } on Exception catch (error) {
      if (mounted) _showClockError('Could not delete alarm: $error');
    }
  }

  String _weekdayLabel(List<int> weekdays) {
    if (weekdays.isEmpty || weekdays.length == 7) return 'Daily';
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return weekdays.map((day) => names[day - 1]).join(', ');
  }

  void _showClockError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _runFocusAction(
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (mounted) _showClockError('Could not update focus session: $error');
    }
  }

  // ---------------- STOPWATCH ----------------

  Widget buildStopwatch(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final focusSession = ChronosStore.instance.activeFocusSession;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: cardDecoration(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'FOCUS SESSION',
                  style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant,
                    letterSpacing: 2,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  formatStopwatch(
                    focusSession?.elapsedDuration() ?? Duration.zero,
                  ),
                  key: const ValueKey('focus-session-duration'),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [],
                  ),
                ),
                const SizedBox(height: 12),
                if (focusSession == null)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _runFocusAction(
                        () async {
                          await ChronosStore.instance.startFocusSession();
                        },
                      ),
                      icon: const Icon(Icons.center_focus_strong_rounded),
                      label: const Text('Start focus session'),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _runFocusAction(
                            focusSession.isRunning
                                ? ChronosStore.instance.pauseFocusSession
                                : ChronosStore.instance.resumeFocusSession,
                          ),
                          icon: Icon(
                            focusSession.isRunning
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                          label: Text(
                            focusSession.isRunning ? 'Pause' : 'Resume',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _runFocusAction(
                            ChronosStore.instance.finishFocusSession,
                          ),
                          icon: const Icon(Icons.stop_rounded),
                          label: const Text('Finish'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          const SizedBox(height: 55),
          Text(
            'STOPWATCH',
            style: TextStyle(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 3,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 30),
          FittedBox(
            child: Text(
              formatStopwatch(stopwatchDuration),
              style: TextStyle(
                fontSize: 47,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 45),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              actionButton(
                context,
                stopwatch.isRunning ? 'Pause' : 'Start',
                stopwatch.isRunning
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                primary,
                () {
                  setState(() {
                    if (stopwatch.isRunning) {
                      stopwatch.stop();
                    } else {
                      stopwatch.start();
                    }

                    stopwatchDuration = stopwatch.elapsed;
                  });
                },
              ),
              const SizedBox(width: 15),
              actionButton(
                context,
                'Reset',
                Icons.refresh_rounded,
                theme.colorScheme.onSurfaceVariant,
                () {
                  setState(() {
                    stopwatch.stop();
                    stopwatch.reset();
                    stopwatchDuration = Duration.zero;
                    laps.clear();
                  });
                },
              ),
              const SizedBox(width: 15),
              actionButton(
                context,
                'Lap',
                Icons.flag_rounded,
                primary,
                () {
                  if (!stopwatch.isRunning) return;

                  setState(() {
                    laps.insert(
                      0,
                      formatStopwatch(stopwatchDuration),
                    );
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 40),
          if (laps.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: cardDecoration(context),
              child: Column(
                children: [
                  Text(
                    'LAPS',
                    style: TextStyle(
                      color: theme.colorScheme.onSurfaceVariant,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 15),
                  ...List.generate(laps.length, (index) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          Text('Lap ${laps.length - index}'),
                          const Spacer(),
                          Text(
                            laps[index],
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ---------------- COUNTDOWN TIMER ----------------

  Widget buildTimer(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    double progress =
        selectedSeconds == 0 ? 0 : remainingSeconds / selectedSeconds;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          const SizedBox(height: 40),
          Text(
            'COUNTDOWN TIMER',
            style: TextStyle(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 2,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 35),
          SizedBox(
            height: 240,
            width: 240,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  height: 220,
                  width: 220,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 9,
                    backgroundColor: theme.dividerColor,
                    valueColor: AlwaysStoppedAnimation(primary),
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      formatCountdown(remainingSeconds),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      timerRunning ? 'Running' : 'Ready',
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              durationChip(context, '1 min', 60),
              durationChip(context, '5 min', 300),
              durationChip(context, '10 min', 600),
              durationChip(context, '15 min', 900),
            ],
          ),
          const SizedBox(height: 30),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              actionButton(
                context,
                timerRunning ? 'Pause' : 'Start',
                timerRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                primary,
                _toggleTimer,
              ),
              const SizedBox(width: 20),
              actionButton(
                context,
                'Reset',
                Icons.refresh_rounded,
                theme.colorScheme.onSurfaceVariant,
                _resetTimer,
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextButton.icon(
            onPressed: timerRunning ? null : customTimer,
            icon: const Icon(Icons.edit_rounded),
            label: const Text('Set Custom Timer'),
          ),
        ],
      ),
    );
  }

  Widget durationChip(
    BuildContext context,
    String label,
    int seconds,
  ) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    bool selected = selectedSeconds == seconds;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: primary.withValues(alpha: 0.15),
      onSelected: timerRunning
          ? null
          : (value) {
              setState(() {
                selectedSeconds = seconds;
                remainingSeconds = seconds;
              });
              ChronosStore.instance.saveTimerEnd(null);
              _clearTimerNotification();
            },
    );
  }

  Future<void> _toggleTimer() async {
    if (timerRunning) {
      final end = timerEndsAt;
      final remaining = end?.difference(DateTime.now()).inSeconds ?? 0;
      setState(() {
        remainingSeconds = remaining > 0 ? remaining : 0;
        timerRunning = false;
        timerEndsAt = null;
      });
      await ChronosStore.instance.saveTimerEnd(null);
      await _clearTimerNotification();
      return;
    }

    final seconds = remainingSeconds > 0 ? remainingSeconds : selectedSeconds;
    final end = DateTime.now().add(Duration(seconds: seconds));
    setState(() {
      remainingSeconds = seconds;
      timerEndsAt = end;
      timerRunning = true;
    });
    await ChronosStore.instance.saveTimerEnd(end);
    final settings = ChronosStore.instance.settings;
    if (settings.notificationsEnabled) {
      await ChronosNotifications.instance.scheduleTimer(end);
    }
  }

  Future<void> _resetTimer() async {
    setState(() {
      timerRunning = false;
      timerEndsAt = null;
      remainingSeconds = selectedSeconds;
    });
    await ChronosStore.instance.saveTimerEnd(null);
    await _clearTimerNotification();
  }

  Future<void> _clearTimerNotification() async {
    if (ChronosStore.instance.settings.notificationsEnabled) {
      await ChronosNotifications.instance.cancelTimer();
    }
  }

  Future<void> customTimer() async {
    final hoursController = TextEditingController();
    final minutesController = TextEditingController();
    final secondsController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Custom Timer'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final entry in [
                  (hoursController, 'Hours'),
                  (minutesController, 'Minutes'),
                  (secondsController, 'Seconds'),
                ])
                  TextFormField(
                    controller: entry.$1,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: entry.$2),
                    validator: (value) {
                      if (value == null || value.isEmpty) return null;
                      final parsed = int.tryParse(value);
                      if (parsed == null || parsed < 0) {
                        return 'Enter a whole number.';
                      }
                      return null;
                    },
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                final hours = int.tryParse(hoursController.text) ?? 0;
                final minutes = int.tryParse(minutesController.text) ?? 0;
                final seconds = int.tryParse(secondsController.text) ?? 0;
                final total = hours * 3600 + minutes * 60 + seconds;
                if (total <= 0 || total > 86400) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content:
                          Text('Set a timer between 1 second and 24 hours.'),
                    ),
                  );
                  return;
                }
                Navigator.pop(dialogContext, total);
              },
              child: const Text('Set Timer'),
            ),
          ],
        );
      },
    );

    hoursController.dispose();
    minutesController.dispose();
    secondsController.dispose();

    if (result == null || !mounted) return;

    setState(() {
      selectedSeconds = result;
      remainingSeconds = result;
      timerRunning = false;
      timerEndsAt = null;
    });
    await ChronosStore.instance.saveTimerEnd(null);
    await ChronosNotifications.instance.cancelTimer();
  }

  void showTimerFinished() {
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Timer Finished!'),
          content: const Text('Your countdown has completed.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  // ---------------- WORLD CLOCK ----------------

  Widget buildWorldClock(BuildContext context) {
    final theme = Theme.of(context);

    final cities = [
      {
        'city': 'New Delhi',
        'country': 'India',
        'zone': 'Asia/Kolkata',
      },
      {
        'city': 'London',
        'country': 'United Kingdom',
        'zone': 'Europe/London',
      },
      {
        'city': 'New York',
        'country': 'USA',
        'zone': 'America/New_York',
      },
      {
        'city': 'Tokyo',
        'country': 'Japan',
        'zone': 'Asia/Tokyo',
      },
      {
        'city': 'Dubai',
        'country': 'UAE',
        'zone': 'Asia/Dubai',
      },
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: cities.length,
      itemBuilder: (context, index) {
        final city = cities[index];

        final utcTime = DateTime.now().toUtc();
        final cityTime = tz.TZDateTime.from(
          utcTime,
          tz.getLocation(city['zone'] as String),
        );

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(20),
          decoration: cardDecoration(context),
          child: Row(
            children: [
              const Icon(
                Icons.public_rounded,
                size: 27,
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      city['city'] as String,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      city['country'] as String,
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                formatTime(cityTime),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------------- REUSABLE WIDGETS ----------------

  BoxDecoration cardDecoration(BuildContext context) {
    final theme = Theme.of(context);

    return BoxDecoration(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: theme.dividerColor,
      ),
    );
  }

  Widget buildInfoCard(
    BuildContext context,
    IconData icon,
    String title,
    String value,
  ) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: cardDecoration(context),
      child: Row(
        children: [
          Icon(icon, color: primary, size: 24),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget actionButton(
    BuildContext context,
    String label,
    IconData icon,
    Color color,
    VoidCallback onPressed,
  ) {
    return Column(
      children: [
        SizedBox(
          height: 58,
          width: 58,
          child: ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              padding: EdgeInsets.zero,
              backgroundColor: color.withValues(alpha: 0.12),
              foregroundColor: color,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: Icon(icon, size: 27),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }
}
