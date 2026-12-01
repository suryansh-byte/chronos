import 'package:flutter/material.dart';

import 'app_store.dart';
import 'notification_service.dart';

class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key, this.openAddEvent = false});

  final bool openAddEvent;

  @override
  State<SchedulePage> createState() => SchedulePageState();
}

class SchedulePageState extends State<SchedulePage> {
  ChronosStore get _store => ChronosStore.instance;
  List<ChronosEvent> get _events =>
      [..._store.events]..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  @override
  void initState() {
    super.initState();
    _store.addListener(_storeChanged);
    _store.load();
    if (widget.openAddEvent) {
      WidgetsBinding.instance.addPostFrameCallback((_) => showEventForm());
    }
  }

  @override
  void dispose() {
    _store.removeListener(_storeChanged);
    super.dispose();
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final events = _events;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Schedule'),
        actions: [
          IconButton(
            tooltip: 'Add event',
            onPressed: showEventForm,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: showEventForm,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Event'),
      ),
      body: events.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 52,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Your schedule is clear',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    const Text('Add an event to plan your time.'),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
              itemCount: events.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final event = events[index];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          theme.colorScheme.primary.withValues(alpha: 0.12),
                      child: Icon(
                        Icons.event_available_rounded,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    title: Text(event.title),
                    subtitle: Text(
                      '${_formatDate(event.startsAt)} · '
                      '${TimeOfDay.fromDateTime(event.startsAt).format(context)}'
                      ' – ${TimeOfDay.fromDateTime(event.endsAt).format(context)}'
                      '${event.reminderMinutes > 0 ? '\nReminder ${event.reminderMinutes} min before' : ''}',
                    ),
                    isThreeLine: event.reminderMinutes > 0,
                    onTap: () => showEventForm(event: event),
                    trailing: PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') {
                          showEventForm(event: event);
                        } else if (value == 'delete') {
                          _deleteEvent(event);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> showEventForm({ChronosEvent? event}) async {
    final titleController = TextEditingController(text: event?.title ?? '');
    final descriptionController =
        TextEditingController(text: event?.description ?? '');
    final formKey = GlobalKey<FormState>();
    var startsAt = event?.startsAt ?? _nextWholeHour();
    var endsAt = event?.endsAt ?? startsAt.add(const Duration(hours: 1));
    var reminderMinutes = event?.reminderMinutes ?? 10;

    final result = await showModalBottomSheet<ChronosEvent>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, updateSheet) {
          Future<void> chooseStart() async {
            final pickedDate = await showDatePicker(
              context: context,
              initialDate: startsAt,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (pickedDate == null || !context.mounted) return;
            final pickedTime = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.fromDateTime(startsAt),
            );
            if (pickedTime == null) return;
            updateSheet(() {
              startsAt = DateTime(
                pickedDate.year,
                pickedDate.month,
                pickedDate.day,
                pickedTime.hour,
                pickedTime.minute,
              );
              if (!endsAt.isAfter(startsAt)) {
                endsAt = startsAt.add(const Duration(hours: 1));
              }
            });
          }

          Future<void> chooseEnd() async {
            final pickedTime = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.fromDateTime(endsAt),
            );
            if (pickedTime == null) return;
            updateSheet(() {
              endsAt = DateTime(
                startsAt.year,
                startsAt.month,
                startsAt.day,
                pickedTime.hour,
                pickedTime.minute,
              );
              if (!endsAt.isAfter(startsAt)) {
                endsAt = endsAt.add(const Duration(days: 1));
              }
            });
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                MediaQuery.viewInsetsOf(context).bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        event == null ? 'Add Event' : 'Edit Event',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: titleController,
                        autofocus: true,
                        maxLength: 80,
                        decoration: const InputDecoration(
                          labelText: 'Event title',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Enter an event title.'
                                : null,
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: descriptionController,
                        maxLines: 2,
                        maxLength: 300,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: chooseStart,
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(
                          'Starts: ${_formatDate(startsAt)} · '
                          '${TimeOfDay.fromDateTime(startsAt).format(context)}',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: chooseEnd,
                        icon: const Icon(Icons.schedule_rounded),
                        label: Text(
                          'Ends: ${TimeOfDay.fromDateTime(endsAt).format(context)}',
                        ),
                      ),
                      DropdownButtonFormField<int>(
                        initialValue: reminderMinutes,
                        decoration: const InputDecoration(
                          labelText: 'Reminder',
                        ),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('None')),
                          DropdownMenuItem(
                            value: 10,
                            child: Text('10 minutes before'),
                          ),
                          DropdownMenuItem(
                            value: 30,
                            child: Text('30 minutes before'),
                          ),
                          DropdownMenuItem(
                            value: 60,
                            child: Text('1 hour before'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            updateSheet(() => reminderMinutes = value);
                          }
                        },
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () {
                          if (!formKey.currentState!.validate()) return;
                          Navigator.pop(
                            sheetContext,
                            ChronosEvent(
                              id: event?.id ??
                                  DateTime.now()
                                      .microsecondsSinceEpoch
                                      .toString(),
                              title: titleController.text.trim(),
                              description: descriptionController.text.trim(),
                              startsAt: startsAt,
                              endsAt: endsAt,
                              reminderMinutes: reminderMinutes,
                            ),
                          );
                        },
                        child: Text(event == null ? 'Create Event' : 'Save'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    titleController.dispose();
    descriptionController.dispose();

    if (result == null || !mounted) return;
    try {
      await _store.saveEvent(result);
      if (_store.settings.notificationsEnabled &&
          _store.settings.scheduleReminders) {
        await ChronosNotifications.instance.scheduleEvent(result);
      }
    } on Exception catch (error) {
      if (mounted) _showError('Could not save event: $error');
    }
  }

  Future<void> _deleteEvent(ChronosEvent event) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete event?'),
        content: Text('Delete "${event.title}" from your schedule?'),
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
      await _store.deleteEvent(event.id);
      final settings = _store.settings;
      if (settings.notificationsEnabled && settings.scheduleReminders) {
        await ChronosNotifications.instance.cancelEvent(event.id);
      }
    } on Exception catch (error) {
      if (mounted) _showError('Could not delete event: $error');
    }
  }

  DateTime _nextWholeHour() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, now.hour + 1);
  }

  String _formatDate(DateTime date) => '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
