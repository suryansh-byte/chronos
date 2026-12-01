import 'package:flutter/material.dart';

import 'app_store.dart';
import 'copilot_service.dart';

typedef ChatMessage = ChronosChatMessage;

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key});

  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final TextEditingController messageController = TextEditingController();

  final ScrollController scrollController = ScrollController();
  final CopilotService copilotService = CopilotService();

  final List<ChatMessage> messages = [];

  bool showSuggestions = true;
  bool isSending = false;
  bool isServiceAvailable = false;

  final List<String> suggestions = [
    'Plan my day',
    'What should I focus on?',
    'Help me organize my tasks',
    'Find time for studying',
  ];

  @override
  void dispose() {
    messageController.dispose();
    scrollController.dispose();
    copilotService.close();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadChatHistory();
    refreshServiceStatus();
  }

  Future<void> _loadChatHistory() async {
    try {
      await ChronosStore.instance.load();
      if (!mounted) return;
      setState(() {
        messages.addAll(ChronosStore.instance.chatMessages);
        showSuggestions = messages.isEmpty;
      });
      scrollToBottom();
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load chat history: $error')),
      );
    }
  }

  Future<void> _saveChatMessage(ChatMessage message) async {
    try {
      await ChronosStore.instance.saveChatMessage(message);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save chat history: $error')),
      );
    }
  }

  Future<void> refreshServiceStatus() async {
    final isAvailable = await copilotService.checkAvailability();
    if (!mounted) return;
    setState(() {
      isServiceAvailable = isAvailable;
    });
  }

  // ---------------- SEND MESSAGE ----------------

  Future<void> sendMessage([String? suggestedMessage]) async {
    final text = (suggestedMessage ?? messageController.text).trim();

    if (text.isEmpty || isSending) return;

    final userMessage = ChatMessage(
      text: text,
      isUser: true,
      time: DateTime.now(),
    );
    setState(() {
      messages.add(userMessage);

      showSuggestions = false;
      isSending = true;
      messageController.clear();
    });

    await _saveChatMessage(userMessage);
    scrollToBottom();

    try {
      final response = await copilotService.sendMessage(
        text,
        appContext: _buildAppContext(),
      );
      if (!mounted) return;
      final assistantMessage = ChatMessage(
        text: response,
        isUser: false,
        time: DateTime.now(),
      );
      setState(() => messages.add(assistantMessage));
      await _saveChatMessage(assistantMessage);
      scrollToBottom();
    } on CopilotServiceException catch (error) {
      if (!mounted) return;
      final errorMessage = ChatMessage(
        text: error.message,
        isUser: false,
        time: DateTime.now(),
        isError: true,
      );
      setState(() {
        messages.add(errorMessage);
      });
      await _saveChatMessage(errorMessage);
      scrollToBottom();
    } finally {
      if (mounted) {
        setState(() {
          isSending = false;
        });
      }
    }
  }

  String? _buildAppContext() {
    final store = ChronosStore.instance;
    if (!store.settings.aiSuggestions) return null;
    final now = DateTime.now();
    final through = now.add(const Duration(days: 7));
    final tasks = store.tasks
        .where(
          (task) =>
              !task.isCompleted &&
              !task.dueDate.isBefore(DateUtils.dateOnly(now)) &&
              task.dueDate.isBefore(through),
        )
        .map(
          (task) =>
              '- ${task.title} (due ${task.dueDate.toLocal().toString().split(' ').first})',
        )
        .join('\n');
    final events = store.events
        .where(
          (event) =>
              !event.startsAt.isBefore(now) && event.startsAt.isBefore(through),
        )
        .map(
          (event) =>
              '- ${event.title} at ${event.startsAt.toLocal().toString()}',
        )
        .join('\n');
    return 'Upcoming tasks:\n${tasks.isEmpty ? '(none)' : tasks}\n'
        'Upcoming schedule events:\n${events.isEmpty ? '(none)' : events}';
  }

  // ---------------- SCROLL CHAT ----------------

  void scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scrollController.hasClients) return;

      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  // ---------------- CLEAR CHAT ----------------

  Future<void> clearChat() async {
    setState(() {
      messages.clear();
      showSuggestions = true;
    });
    try {
      await ChronosStore.instance.clearChatMessages();
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not clear chat history: $error')),
      );
    }
  }

  // ---------------- MAIN SCREEN ----------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: buildAppBar(context),
      body: SafeArea(
        child: Column(
          children: [
            buildConnectionNotice(context),
            if (messages.isEmpty) ...[
              Expanded(
                child: buildWelcomeScreen(context),
              ),
            ] else ...[
              Expanded(
                child: buildChatMessages(context),
              ),
            ],
            if (showSuggestions) buildSuggestions(context),
            buildMessageInput(context),
          ],
        ),
      ),
    );
  }

  // ---------------- APP BAR ----------------

  PreferredSizeWidget buildAppBar(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return AppBar(
      elevation: 0,
      backgroundColor: theme.scaffoldBackgroundColor,
      titleSpacing: 20,
      title: Row(
        children: [
          Container(
            height: 40,
            width: 40,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primary,
                  primary.withOpacity(0.65),
                ],
              ),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 11),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'COPILOT',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Container(
                    height: 7,
                    width: 7,
                    decoration: BoxDecoration(
                      color: isServiceAvailable ? Colors.green : Colors.orange,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    isServiceAvailable ? 'Service online' : 'Service offline',
                    style: TextStyle(
                      fontSize: 10,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'New conversation',
          onPressed: isSending ? null : clearChat,
          icon: const Icon(Icons.add_comment_outlined),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  // ---------------- CONNECTION NOTICE ----------------

  Widget buildConnectionNotice(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 5, 20, 10),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withOpacity(0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.primary.withOpacity(0.18),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 17,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              isServiceAvailable
                  ? ChronosStore.instance.settings.aiSuggestions
                      ? 'Copilot can use your task and event summaries.'
                      : 'Only your message is sent. Enable AI Suggestions in Profile to share summaries.'
                  : 'Copilot is offline. Start the local service to chat.',
              style: TextStyle(
                fontSize: 10,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- WELCOME SCREEN ----------------

  Widget buildWelcomeScreen(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 35, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              height: 85,
              width: 85,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    primary,
                    primary.withOpacity(0.55),
                  ],
                ),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: primary.withOpacity(0.20),
                    blurRadius: 25,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 42,
              ),
            ),
          ),
          const SizedBox(height: 25),
          Center(
            child: Text(
              'Your time. Your goals.\nOne intelligent assistant.',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.3,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              'Hello! I am Copilot. Ask me anything to help organize your day.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.6,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 32),
          Text(
            'WHAT CAN I HELP YOU WITH?',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.3,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          buildSuggestionGrid(context),
        ],
      ),
    );
  }

  // ---------------- SUGGESTION GRID ----------------

  Widget buildSuggestionGrid(BuildContext context) {
    final theme = Theme.of(context);

    final icons = [
      Icons.calendar_month_rounded,
      Icons.flag_rounded,
      Icons.checklist_rounded,
      Icons.school_rounded,
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: suggestions.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 11,
        crossAxisSpacing: 11,
        childAspectRatio: MediaQuery.sizeOf(context).width < 400 ? 1.4 : 1.65,
      ),
      itemBuilder: (context, index) {
        return InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => sendMessage(suggestions[index]),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.dividerColor,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icons[index],
                  color: theme.colorScheme.primary,
                  size: 21,
                ),
                const SizedBox(height: 9),
                Text(
                  suggestions[index],
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------------- CHAT MESSAGES ----------------

  Widget buildChatMessages(BuildContext context) {
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 20),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        return buildMessageBubble(
          context,
          messages[index],
        );
      },
    );
  }

  // ---------------- MESSAGE BUBBLE ----------------

  Widget buildMessageBubble(
    BuildContext context,
    ChatMessage message,
  ) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        mainAxisAlignment:
            message.isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!message.isUser) ...[
            Container(
              height: 32,
              width: 32,
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 9),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: message.isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: message.isUser ? primary : theme.cardColor,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(17),
                      topRight: const Radius.circular(17),
                      bottomLeft: Radius.circular(
                        message.isUser ? 17 : 4,
                      ),
                      bottomRight: Radius.circular(
                        message.isUser ? 4 : 17,
                      ),
                    ),
                    border: message.isUser
                        ? null
                        : Border.all(
                            color: theme.dividerColor,
                          ),
                  ),
                  child: Text(
                    message.text,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.55,
                      color: message.isUser
                          ? Colors.white
                          : message.isError
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  TimeOfDay.fromDateTime(message.time).format(context),
                  style: TextStyle(
                    fontSize: 9,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (message.isUser) ...[
            const SizedBox(width: 9),
            CircleAvatar(
              radius: 16,
              backgroundColor: theme.dividerColor,
              child: Icon(
                Icons.person_rounded,
                size: 19,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------- QUICK SUGGESTIONS ----------------

  Widget buildSuggestions(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      height: 43,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        children: suggestions.map((suggestion) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ActionChip(
              label: Text(
                suggestion,
                style: const TextStyle(fontSize: 10),
              ),
              backgroundColor: theme.cardColor,
              side: BorderSide(
                color: theme.dividerColor,
              ),
              onPressed: () => sendMessage(suggestion),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ---------------- MESSAGE INPUT ----------------

  Widget buildMessageInput(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(
            color: theme.dividerColor,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(
                  color: theme.dividerColor,
                ),
              ),
              child: TextField(
                controller: messageController,
                enabled: !isSending,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => sendMessage(),
                decoration: InputDecoration(
                  hintText: 'Ask Copilot anything...',
                  hintStyle: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 9),
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: primary,
              borderRadius: BorderRadius.circular(15),
            ),
            child: IconButton(
              onPressed: isSending ? null : () => sendMessage(),
              icon: isSending
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.arrow_upward_rounded,
                      color: Colors.white,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
