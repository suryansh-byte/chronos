import 'package:flutter/material.dart';

import 'app_store.dart';
import 'notification_service.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key, this.openAddTask = false});

  final bool openAddTask;

  @override
  State<TasksPage> createState() => TasksPageState();
}

class TasksPageState extends State<TasksPage> {
  List<ChronosTask> get tasks => ChronosStore.instance.tasks;

  String selectedFilter = 'All';
  String selectedCategory = 'All';

  final List<String> categories = [
    'Study',
    'Work',
    'Personal',
    'Health',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    ChronosStore.instance.addListener(_storeChanged);
    ChronosStore.instance.load();
    if (widget.openAddTask) {
      WidgetsBinding.instance.addPostFrameCallback((_) => showTaskForm());
    }
  }

  @override
  void dispose() {
    ChronosStore.instance.removeListener(_storeChanged);
    super.dispose();
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  Future<bool> _saveTask(ChronosTask task) async {
    try {
      final savedTask = task.isCompleted && task.completedAt == null
          ? task.copyWith(completedAt: DateTime.now())
          : task;
      await ChronosStore.instance.saveTask(savedTask);
      final settings = ChronosStore.instance.settings;
      if (settings.notificationsEnabled && settings.taskReminders) {
        await ChronosNotifications.instance.scheduleTask(savedTask);
      }
      return true;
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save task: $error')),
        );
      }
      return false;
    }
  }

  // ---------------- TASK COUNTS ----------------

  int get completedCount {
    return tasks.where((task) => task.isCompleted).length;
  }

  int get pendingCount {
    return tasks.where((task) => !task.isCompleted).length;
  }

  double get progress {
    if (tasks.isEmpty) return 0;
    return completedCount / tasks.length;
  }

  // ---------------- DATE HELPERS ----------------

  String formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  bool isToday(DateTime date) {
    final now = DateTime.now();

    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  bool isOverdue(ChronosTask task) {
    if (task.isCompleted) return false;

    final today = DateUtils.dateOnly(DateTime.now());
    final due = DateUtils.dateOnly(task.dueDate);

    return due.isBefore(today);
  }

  // ---------------- FILTERED TASKS ----------------

  List<ChronosTask> get filteredTasks {
    List<ChronosTask> result = tasks.where((task) {
      if (selectedFilter == 'Pending' && task.isCompleted) {
        return false;
      }

      if (selectedFilter == 'Completed' && !task.isCompleted) {
        return false;
      }

      if (selectedCategory != 'All' && task.category != selectedCategory) {
        return false;
      }

      return true;
    }).toList();

    // Incomplete tasks appear before completed tasks.
    result.sort((a, b) {
      if (a.isCompleted != b.isCompleted) {
        return a.isCompleted ? 1 : -1;
      }

      // Earlier deadlines appear first.
      return a.dueDate.compareTo(b.dueDate);
    });

    return result;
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
            tooltip: 'Add task',
            onPressed: () => showTaskForm(),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => showTaskForm(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Task'),
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: buildProgressCard(context),
            ),
            SliverToBoxAdapter(
              child: buildFilterSection(context),
            ),
            SliverToBoxAdapter(
              child: buildTaskList(context),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- PROGRESS CARD ----------------

  Widget buildProgressCard(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 18),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your Productivity',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      isToday(DateTime.now())
                          ? "Let's make today count."
                          : 'Stay focused on your goals.',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.trending_up_rounded,
                  color: primary,
                  size: 25,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Completion',
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              Text(
                '${(progress * 100).round()}%',
                style: TextStyle(
                  color: primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: theme.dividerColor,
              valueColor: AlwaysStoppedAnimation<Color>(primary),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: buildProgressStat(
                  context,
                  '$completedCount',
                  'Completed',
                  Icons.check_circle_outline_rounded,
                  Colors.green,
                ),
              ),
              Container(
                width: 1,
                height: 35,
                color: theme.dividerColor,
              ),
              Expanded(
                child: buildProgressStat(
                  context,
                  '$pendingCount',
                  'Remaining',
                  Icons.pending_actions_rounded,
                  Colors.orange,
                ),
              ),
              Container(
                width: 1,
                height: 35,
                color: theme.dividerColor,
              ),
              Expanded(
                child: buildProgressStat(
                  context,
                  '${tasks.length}',
                  'Total',
                  Icons.task_alt_rounded,
                  primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildProgressStat(
    BuildContext context,
    String value,
    String label,
    IconData icon,
    Color color,
  ) {
    final theme = Theme.of(context);

    return Column(
      children: [
        Icon(icon, color: color, size: 19),
        const SizedBox(height: 6),
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  // ---------------- FILTER SECTION ----------------

  Widget buildFilterSection(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'My Tasks',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${filteredTasks.length} tasks',
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: ['All', 'Pending', 'Completed'].map((filter) {
              final selected = selectedFilter == filter;

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      selectedFilter = filter;
                    });
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 7),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: selected
                          ? theme.colorScheme.primary
                          : theme.cardColor,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: selected
                            ? theme.colorScheme.primary
                            : theme.dividerColor,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      filter,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? Colors.white
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 37,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                'All',
                ...categories,
              ].map((category) {
                final selected = selectedCategory == category;

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      selectedCategory = category;
                    });
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? theme.colorScheme.primary.withOpacity(0.12)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected
                            ? theme.colorScheme.primary
                            : theme.dividerColor,
                      ),
                    ),
                    child: Text(
                      category,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- TASK LIST ----------------

  Widget buildTaskList(BuildContext context) {
    final theme = Theme.of(context);
    final visibleTasks = filteredTasks;

    if (visibleTasks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selectedFilter == 'Completed'
                    ? Icons.emoji_events_outlined
                    : Icons.checklist_rounded,
                size: 48,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 15),
              Text(
                tasks.isEmpty ? 'No tasks yet' : 'No tasks found',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                tasks.isEmpty
                    ? 'Create your first task and start planning.'
                    : 'Try changing your filters.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              if (tasks.isEmpty) ...[
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () => showTaskForm(),
                  icon: const Icon(Icons.add),
                  label: const Text('Create Task'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
      itemCount: visibleTasks.length,
      itemBuilder: (context, index) {
        final task = visibleTasks[index];

        return buildTaskCard(
          context,
          task,
        );
      },
    );
  }

  // ---------------- TASK CARD ----------------

  Widget buildTaskCard(
    BuildContext context,
    ChronosTask task,
  ) {
    final theme = Theme.of(context);

    Color priorityColor;

    switch (task.priority) {
      case TaskPriority.low:
        priorityColor = Colors.green;
        break;
      case TaskPriority.medium:
        priorityColor = Colors.orange;
        break;
      case TaskPriority.high:
        priorityColor = Colors.red;
        break;
    }

    final overdue = isOverdue(task);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: task.isCompleted,
            activeColor: theme.colorScheme.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(5),
            ),
            onChanged: (value) => _saveTask(
              task.copyWith(isCompleted: value ?? false),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 7),
                Text(
                  task.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    decoration: task.isCompleted
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                    color: task.isCompleted
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.onSurface,
                  ),
                ),
                if (task.description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    task.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 7,
                  children: [
                    buildTaskTag(
                      context,
                      task.category,
                      theme.colorScheme.primary,
                    ),
                    buildTaskTag(
                      context,
                      task.priority.name.toUpperCase(),
                      priorityColor,
                    ),
                    buildTaskTag(
                      context,
                      overdue
                          ? 'OVERDUE'
                          : isToday(task.dueDate)
                              ? 'TODAY'
                              : formatDate(task.dueDate),
                      overdue ? Colors.red : theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') {
                showTaskForm(task: task);
              } else if (value == 'delete') {
                deleteTask(task);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'edit',
                child: Text('Edit Task'),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text('Delete Task'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildTaskTag(
    BuildContext context,
    String label,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  // ---------------- DELETE TASK ----------------

  Future<void> deleteTask(ChronosTask task) async {
    try {
      await ChronosStore.instance.deleteTask(task.id);
      final settings = ChronosStore.instance.settings;
      if (settings.notificationsEnabled && settings.taskReminders) {
        await ChronosNotifications.instance.cancelTask(task.id);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Task deleted.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete task: $error')),
        );
      }
    }
  }

  // ---------------- ADD / EDIT TASK ----------------

  Future<void> showTaskForm({
    ChronosTask? task,
  }) async {
    final isEditing = task != null;

    final titleController = TextEditingController(
      text: task?.title ?? '',
    );

    final descriptionController = TextEditingController(
      text: task?.description ?? '',
    );

    DateTime dueDate = task?.dueDate ?? DateTime.now();

    String category = task?.category ?? 'Study';

    TaskPriority priority = task?.priority ?? TaskPriority.medium;
    int estimatedMinutes = task?.estimatedMinutes ?? 60;

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, updateSheet) {
            final theme = Theme.of(context);
            final primary = theme.colorScheme.primary;

            Future<void> chooseDueDate() async {
              final picked = await showDatePicker(
                context: context,
                initialDate: dueDate,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );

              if (picked != null) {
                updateSheet(() {
                  dueDate = DateUtils.dateOnly(picked);
                });
              }
            }

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  22,
                  22,
                  22,
                  MediaQuery.of(context).viewInsets.bottom + 22,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(
                            color: theme.dividerColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        isEditing ? 'Edit Task' : 'Create Task',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 22),
                      TextField(
                        controller: titleController,
                        decoration: const InputDecoration(
                          labelText: 'Task Title',
                          hintText: 'What do you need to do?',
                          prefixIcon: Icon(Icons.task_alt_rounded),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 15),
                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          hintText: 'Add task details',
                          prefixIcon: Icon(Icons.notes_rounded),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Estimated Time',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        initialValue: estimatedMinutes,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.schedule_rounded),
                        ),
                        items: const [15, 30, 45, 60, 90, 120, 180, 240]
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(
                                  value < 60
                                      ? '$value minutes'
                                      : value == 60
                                          ? '1 hour'
                                          : '${value ~/ 60} hour'
                                              '${value ~/ 60 == 1 ? '' : 's'}'
                                              '${value % 60 == 0 ? '' : ' ${value % 60} minutes'}',
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            updateSheet(() {
                              estimatedMinutes = value;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Category',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        items: categories.map((value) {
                          return DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            updateSheet(() {
                              category = value;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Priority',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<TaskPriority>(
                        initialValue: priority,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        items: TaskPriority.values.map((value) {
                          return DropdownMenuItem(
                            value: value,
                            child: Text(
                              value.name.toUpperCase(),
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            updateSheet(() {
                              priority = value;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Due Date',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: chooseDueDate,
                          icon: const Icon(Icons.calendar_month_rounded),
                          label: Text(formatDate(dueDate)),
                        ),
                      ),
                      const SizedBox(height: 25),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            final title = titleController.text.trim();

                            if (title.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Please enter a task title.'),
                                ),
                              );
                              return;
                            }

                            Navigator.pop(context, true);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
                          child: Text(
                            isEditing ? 'Save Changes' : 'Create Task',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    titleController.dispose();
    descriptionController.dispose();

    if (result == true && mounted) {
      final updatedTask = ChronosTask(
        id: task?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        title: titleController.text.trim(),
        description: descriptionController.text.trim(),
        category: category,
        dueDate: dueDate,
        priority: priority,
        estimatedMinutes: estimatedMinutes,
        isCompleted: task?.isCompleted ?? false,
      );
      if (!await _saveTask(updatedTask) || !mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditing ? 'Task updated.' : 'Task created.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
