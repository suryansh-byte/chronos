import 'package:flutter/material.dart';

import 'app_store.dart';
import 'notification_service.dart';
import 'route_names.dart';
import 'theme_controller.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.onLogout});

  final Future<void> Function()? onLogout;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  ChronosStore get _store => ChronosStore.instance;
  ChronosSettings get _settings => _store.settings;

  String get selectedTheme => switch (chronosThemeMode.value) {
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
        ThemeMode.system => 'System Default',
      };

  bool get notificationsEnabled => _settings.notificationsEnabled;
  bool get alarmNotifications => _settings.alarmNotifications;
  bool get scheduleReminders => _settings.scheduleReminders;
  bool get taskReminders => _settings.taskReminders;
  bool get aiSuggestions => _settings.aiSuggestions;
  bool get smartRescheduling => _settings.smartRescheduling;

  Color get primaryColor => Theme.of(context).colorScheme.primary;

  Color get secondaryColor =>
      Theme.of(context).colorScheme.onSurface.withOpacity(0.6);

  @override
  void initState() {
    super.initState();
    _store.addListener(_storeChanged);
  }

  @override
  void dispose() {
    _store.removeListener(_storeChanged);
    super.dispose();
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  Future<bool> _saveSettings(ChronosSettings settings) async {
    try {
      final shouldSyncNotifications =
          settings.notificationsEnabled != _settings.notificationsEnabled ||
              settings.alarmNotifications != _settings.alarmNotifications ||
              settings.scheduleReminders != _settings.scheduleReminders ||
              settings.taskReminders != _settings.taskReminders;
      await _store.updateSettings(settings);
      if (shouldSyncNotifications) {
        await ChronosNotifications.instance.syncManagedNotifications();
      }
      return true;
    } on Exception catch (error) {
      if (mounted) _showMessage('Could not save settings: $error');
      return false;
    }
  }

  Future<void> _setNotificationsEnabled(bool enabled) async {
    try {
      if (enabled) {
        final granted =
            await ChronosNotifications.instance.requestPermissions();
        if (!granted) {
          _showMessage(
            'Allow notifications in system settings to enable them.',
          );
          return;
        }
      }
      await _saveSettings(_settings.copyWith(notificationsEnabled: enabled));
    } on Exception catch (error) {
      if (mounted) _showMessage('Could not update notifications: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Profile',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // PROFILE HEADER

          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 48,
                  backgroundColor: primaryColor.withOpacity(0.15),
                  child: Icon(
                    Icons.person_rounded,
                    size: 48,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _store.user.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _store.user.email.isEmpty
                      ? 'No email set'
                      : _store.user.email,
                  style: TextStyle(
                    color: secondaryColor,
                    fontSize: 14,
                  ),
                ),
                if (_store.user.id != 'local-user') ...[
                  const SizedBox(height: 5),
                  SelectableText(
                    'Account ID: ${_store.user.id}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: secondaryColor,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _editProfile,
                  icon: const Icon(Icons.edit_rounded, size: 17),
                  label: const Text('Edit Profile'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),

          // PERSONAL INFORMATION

          _sectionTitle('PERSONAL INFORMATION'),

          _settingsCard(
            children: [
              _settingsTile(
                icon: Icons.person_outline_rounded,
                title: 'Personal Details',
                subtitle: 'Manage your name and email',
                onTap: _editProfile,
              ),
              _divider(),
              _settingsTile(
                icon: Icons.phone_outlined,
                title: 'Phone Number',
                subtitle: 'Add or update your phone number',
                onTap: () {
                  _showMessage('Phone number settings');
                },
              ),
            ],
          ),

          const SizedBox(height: 25),

          // APPEARANCE

          _sectionTitle('APPEARANCE'),

          _settingsCard(
            children: [
              _settingsTile(
                icon: Icons.palette_outlined,
                title: 'Theme',
                subtitle: selectedTheme,
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _showThemeOptions,
              ),
            ],
          ),

          const SizedBox(height: 25),

          // NOTIFICATIONS

          _sectionTitle('NOTIFICATIONS'),

          _settingsCard(
            children: [
              _switchTile(
                icon: Icons.notifications_outlined,
                title: 'Enable Notifications',
                subtitle: 'Receive CHRONOS notifications',
                value: notificationsEnabled,
                onChanged: _setNotificationsEnabled,
              ),
              _divider(),
              _switchTile(
                icon: Icons.alarm_rounded,
                title: 'Alarm Notifications',
                subtitle: 'Get notified when alarms are due',
                value: alarmNotifications,
                onChanged: notificationsEnabled
                    ? (value) => _saveSettings(
                          _settings.copyWith(alarmNotifications: value),
                        )
                    : null,
              ),
              _divider(),
              _switchTile(
                icon: Icons.calendar_today_outlined,
                title: 'Schedule Reminders',
                subtitle: 'Reminders for upcoming events',
                value: scheduleReminders,
                onChanged: notificationsEnabled
                    ? (value) => _saveSettings(
                          _settings.copyWith(scheduleReminders: value),
                        )
                    : null,
              ),
              _divider(),
              _switchTile(
                icon: Icons.task_alt_rounded,
                title: 'Task Reminders',
                subtitle: 'Notifications for pending tasks',
                value: taskReminders,
                onChanged: notificationsEnabled
                    ? (value) => _saveSettings(
                          _settings.copyWith(taskReminders: value),
                        )
                    : null,
              ),
            ],
          ),

          const SizedBox(height: 25),

          // SMART SCHEDULING

          _sectionTitle('SMART SCHEDULING'),

          _settingsCard(
            children: [
              _switchTile(
                icon: Icons.auto_awesome_rounded,
                title: 'Personalized AI planning',
                subtitle: 'Use saved tasks and events on this device only',
                value: aiSuggestions,
                onChanged: (value) => _saveSettings(
                  _settings.copyWith(aiSuggestions: value),
                ),
              ),
              _divider(),
              _switchTile(
                icon: Icons.sync_rounded,
                title: 'Smart Rescheduling',
                subtitle:
                    'Get suggestions; CHRONOS will not change items for you',
                value: smartRescheduling,
                onChanged: (value) => _saveSettings(
                  _settings.copyWith(smartRescheduling: value),
                ),
              ),
            ],
          ),

          const SizedBox(height: 25),

          // PRIVACY AND SECURITY

          _sectionTitle('PRIVACY & SECURITY'),

          _settingsCard(
            children: [
              _settingsTile(
                icon: Icons.lock_outline_rounded,
                title: 'Change Password',
                subtitle: 'Update your account password',
                onTap: () {
                  _showMessage('Change password');
                },
              ),
              _divider(),
              _settingsTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy',
                subtitle: 'Manage your privacy preferences',
                onTap: () {
                  _showMessage('Privacy settings');
                },
              ),
              _divider(),
              _settingsTile(
                icon: Icons.security_rounded,
                title: 'Security',
                subtitle: 'Account security settings',
                onTap: () {
                  _showMessage('Security settings');
                },
              ),
            ],
          ),

          const SizedBox(height: 25),

          // ABOUT

          _sectionTitle('ABOUT'),

          _settingsCard(
            children: [
              _settingsTile(
                icon: Icons.info_outline_rounded,
                title: 'About CHRONOS',
                subtitle: 'Learn more about the application',
                onTap: _showAbout,
              ),
              _divider(),
              _settingsTile(
                icon: Icons.help_outline_rounded,
                title: 'Help & Support',
                subtitle: 'Get assistance with CHRONOS',
                onTap: () {
                  _showMessage('Help & Support');
                },
              ),
              _divider(),
              _settingsTile(
                icon: Icons.description_outlined,
                title: 'Terms & Conditions',
                subtitle: 'Read our terms and policies',
                onTap: () {
                  _showMessage('Terms & Conditions');
                },
              ),
            ],
          ),

          const SizedBox(height: 30),

          // LOGOUT

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Log Out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.redAccent,
                side: const BorderSide(color: Colors.redAccent),
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ),

          const SizedBox(height: 20),

          Center(
            child: Column(
              children: [
                Text(
                  'CHRONOS',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                    color: secondaryColor,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Version 1.0.0',
                  style: TextStyle(
                    fontSize: 12,
                    color: secondaryColor,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),
        ],
      ),
    );
  }

  // SECTION TITLE

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
          color: secondaryColor,
        ),
      ),
    );
  }

  // SETTINGS CARD

  Widget _settingsCard({required List<Widget> children}) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: Theme.of(context).dividerColor,
        ),
      ),
      child: Column(
        children: children,
      ),
    );
  }

  // SETTINGS TILE

  Widget _settingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 5,
      ),
      leading: Icon(
        icon,
        color: primaryColor,
        size: 23,
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: secondaryColor,
        ),
      ),
      trailing: trailing ??
          Icon(
            Icons.chevron_right_rounded,
            color: secondaryColor,
          ),
      onTap: onTap,
    );
  }

  // SWITCH TILE

  Widget _switchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 3,
      ),
      leading: Icon(
        icon,
        color: primaryColor,
        size: 23,
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: secondaryColor,
        ),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
      ),
    );
  }

  // DIVIDER

  Widget _divider() {
    return Divider(
      height: 1,
      indent: 55,
      endIndent: 16,
      color: Theme.of(context).dividerColor,
    );
  }

  // THEME OPTIONS

  void _showThemeOptions() {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose Theme',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 15),
                _themeOption(
                  sheetContext,
                  'Light',
                  Icons.light_mode_outlined,
                ),
                _themeOption(
                  sheetContext,
                  'Dark',
                  Icons.dark_mode_outlined,
                ),
                _themeOption(
                  sheetContext,
                  'System Default',
                  Icons.settings_suggest_outlined,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _themeOption(
    BuildContext sheetContext,
    String themeName,
    IconData icon,
  ) {
    return ListTile(
      leading: Icon(icon, color: primaryColor),
      title: Text(themeName),
      trailing: selectedTheme == themeName
          ? Icon(Icons.check_circle, color: primaryColor)
          : null,
      onTap: () {
        final mode = switch (themeName) {
          'Light' => ThemeMode.light,
          'Dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        };
        chronosThemeMode.value = mode;
        _store.saveThemeMode(mode).catchError((Object error) {
          if (mounted) _showMessage('Could not save theme: $error');
        });
        setState(() {});
        Navigator.pop(sheetContext);
      },
    );
  }

  // EDIT PROFILE

  Future<void> _editProfile() async {
    final nameController = TextEditingController(
      text: _settings.name,
    );

    final emailController = TextEditingController(
      text: _settings.email,
    );
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Edit Profile'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your name.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email Address'),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    if (email.isNotEmpty &&
                        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(email)) {
                      return 'Enter a valid email address.';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final saved = await _saveSettings(
                  _settings.copyWith(
                    name: nameController.text.trim(),
                    email: emailController.text.trim(),
                  ),
                );
                if (saved && dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    nameController.dispose();
    emailController.dispose();
  }

  // ABOUT

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'CHRONOS',
      applicationVersion: '1.0.0',
      applicationIcon: Icon(
        Icons.access_time_rounded,
        color: primaryColor,
        size: 35,
      ),
      children: const [
        Text(
          'CHRONOS is an intelligent clock and scheduling '
          'assistant designed to help you manage your time, '
          'tasks and daily activities.',
        ),
      ],
    );
  }

  // LOGOUT

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Log Out'),
          content: const Text(
            'Are you sure you want to log out?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text(
                'Log Out',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        );
      },
    );
    if (shouldLogout != true || !mounted) return;
    if (widget.onLogout != null) {
      try {
        await widget.onLogout!();
      } on Exception catch (error) {
        if (mounted) _showMessage('Could not sign out: $error');
      }
    } else {
      Navigator.of(context).pushNamedAndRemoveUntil(
        ChronosRoutes.auth,
        (_) => false,
      );
    }
  }

  // MESSAGE

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
