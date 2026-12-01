import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_store.dart';
import 'theme_controller.dart';

abstract interface class ChronosCloudSync {
  ValueListenable<String?> get status;

  Future<void> startForUser(ChronosUser user);

  Future<void> stop();
}

class FirebaseCloudSync implements ChronosCloudSync {
  FirebaseCloudSync({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  static final FirebaseCloudSync instance = FirebaseCloudSync();

  final FirebaseFirestore _firestore;
  final ChronosStore _store = ChronosStore.instance;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  Timer? _uploadTimer;
  Timer? _downloadTimer;
  String? _userId;
  String? _lastFingerprint;
  bool _uploading = false;
  bool _downloading = false;
  int _generation = 0;
  int _startRequest = 0;
  final ValueNotifier<String?> syncError = ValueNotifier(null);

  @override
  ValueListenable<String?> get status => syncError;

  CollectionReference<Map<String, dynamic>> _collection(
    String userId,
    String name,
  ) =>
      _firestore.collection('users').doc(userId).collection(name);

  @override
  Future<void> startForUser(ChronosUser user) async {
    if (_userId == user.id && _lastFingerprint != null) {
      if (syncError.value != null) await retry();
      return;
    }
    final request = ++_startRequest;
    await _stop(invalidatePendingStarts: false);
    if (_startRequest != request) return;
    await _store.load();
    if (_startRequest != request) return;
    _userId = user.id;
    final generation = _generation;
    syncError.value = null;
    try {
      final remote = await _readCloudData(user.id);
      if (_generation != generation || _userId != user.id) return;
      if (_isEmpty(remote)) {
        await _uploadLocalData(user.id);
      } else {
        await _applyCloudData(remote);
      }
      if (_generation != generation || _userId != user.id) return;
      _lastFingerprint = _fingerprint(await _localPayload());
      if (_generation != generation || _userId != user.id) return;
      _store.addListener(_storeChanged);
      _listenForRemoteChanges(user.id, generation);
    } on Exception catch (error) {
      if (_generation != generation || _userId != user.id) return;
      syncError.value = error.toString();
      await stop();
      rethrow;
    }
  }

  Future<void> retry() async {
    final userId = _userId;
    if (userId == null || _lastFingerprint == null) return;
    final generation = _generation;
    try {
      final local = await _localPayload();
      if (_generation != generation || _userId != userId) return;
      final localFingerprint = _fingerprint(local);
      if (localFingerprint != _lastFingerprint) {
        await _uploadPayload(userId, local);
        if (_generation != generation || _userId != userId) return;
        _lastFingerprint = localFingerprint;
      } else {
        final remote = await _readCloudData(userId);
        if (_generation != generation || _userId != userId) return;
        final remoteFingerprint = _fingerprint(remote);
        if (remoteFingerprint != _lastFingerprint) {
          await _applyCloudData(remote);
          if (_generation != generation || _userId != userId) return;
          _lastFingerprint = remoteFingerprint;
        }
      }
      syncError.value = null;
    } on Exception catch (error) {
      if (_generation == generation) syncError.value = error.toString();
      rethrow;
    }
  }

  @override
  Future<void> stop() => _stop(invalidatePendingStarts: true);

  Future<void> _stop({required bool invalidatePendingStarts}) async {
    if (invalidatePendingStarts) _startRequest++;
    _generation++;
    _uploadTimer?.cancel();
    _downloadTimer?.cancel();
    _uploadTimer = null;
    _downloadTimer = null;
    _store.removeListener(_storeChanged);
    final subscriptions = List<StreamSubscription<Object?>>.from(
      _subscriptions,
    );
    _subscriptions.clear();
    _userId = null;
    _lastFingerprint = null;
    _uploading = false;
    _downloading = false;
    syncError.value = null;
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  }

  bool _isEmpty(Map<String, Map<String, Map<String, dynamic>>> data) =>
      data.values.every((documents) => documents.isEmpty);

  Future<Map<String, Map<String, Map<String, dynamic>>>> _readCloudData(
    String userId,
  ) async {
    final names = [
      'tasks',
      'events',
      'alarms',
      'chat_messages',
      'focus_sessions',
      'settings',
      'profile',
      'timer',
    ];
    final snapshots = await Future.wait(
      names.map((name) => _collection(userId, name).get()),
    );
    return {
      for (var index = 0; index < names.length; index++)
        names[index]: {
          for (final document in snapshots[index].docs)
            document.id: document.data(),
        },
    };
  }

  Future<Map<String, Map<String, Map<String, dynamic>>>> _localPayload() async {
    final timerEnd = await _store.loadTimerEnd();
    return {
      'tasks': {
        for (final item in _store.tasks) item.id: item.toJson(),
      },
      'events': {
        for (final item in _store.events) item.id: item.toJson(),
      },
      'alarms': {
        for (final item in _store.alarms) item.id: item.toJson(),
      },
      'chat_messages': {
        for (var index = 0; index < _store.chatMessages.length; index++)
          _chatDocumentId(_store.chatMessages[index], index):
              _store.chatMessages[index].toJson(),
      },
      'focus_sessions': {
        for (final item in _store.focusSessions) item.id: item.toJson(),
      },
      'settings': {
        'main': {
          ..._store.settings.toJson(),
          'themeMode': _store.themeMode.name,
        },
      },
      'profile': {
        'main': _store.user.toJson(),
      },
      'timer': {
        'main': {
          'endsAt': timerEnd?.toIso8601String(),
        },
      },
    };
  }

  String _chatDocumentId(ChronosChatMessage message, int index) =>
      '${message.time.microsecondsSinceEpoch.toString().padLeft(20, '0')}'
      '_${index.toString().padLeft(8, '0')}';

  String _fingerprint(Object? value) => jsonEncode(_canonicalize(value));

  Object? _canonicalize(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((key) => key.toString()).toList()..sort();
      return {
        for (final key in keys) key: _canonicalize(value[key]),
      };
    }
    if (value is Iterable) return value.map(_canonicalize).toList();
    return value;
  }

  Future<void> _applyCloudData(
    Map<String, Map<String, Map<String, dynamic>>> data,
  ) async {
    final tasks = data['tasks']!
        .values
        .map((value) => ChronosTask.fromJson(value))
        .toList();
    final events = data['events']!
        .values
        .map((value) => ChronosEvent.fromJson(value))
        .toList();
    final alarms = data['alarms']!
        .values
        .map((value) => ChronosAlarm.fromJson(value))
        .toList();
    final chats = data['chat_messages']!.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final chatMessages =
        chats.map((entry) => ChronosChatMessage.fromJson(entry.value)).toList();
    final focusSessions = data['focus_sessions']!
        .values
        .map((value) => ChronosFocusSession.fromJson(value))
        .toList();
    final settingsData = data['settings']!['main'];
    final settings = settingsData == null
        ? const ChronosSettings()
        : ChronosSettings.fromJson(settingsData);
    final profileData = data['profile']!['main'];
    final profile =
        profileData == null ? _store.user : ChronosUser.fromJson(profileData);
    final themeMode = ThemeMode.values.firstWhere(
      (mode) => mode.name == settingsData?['themeMode'],
      orElse: () => ThemeMode.system,
    );
    final timerData = data['timer']!['main'];
    final timerEnd = timerData?['endsAt'] is String
        ? DateTime.tryParse(timerData!['endsAt'] as String)
        : null;

    await _store.replaceCloudData(
      cloudTasks: tasks,
      cloudEvents: events,
      cloudAlarms: alarms,
      cloudChatMessages: chatMessages,
      cloudFocusSessions: focusSessions,
      cloudSettings: settings,
      cloudUser: profile,
      cloudThemeMode: themeMode,
      cloudTimerEnd: timerEnd,
    );
    chronosThemeMode.value = themeMode;
  }

  Future<void> _uploadLocalData(String userId) async {
    await _uploadPayload(userId, await _localPayload());
  }

  Future<void> _uploadPayload(
    String userId,
    Map<String, Map<String, Map<String, dynamic>>> payload,
  ) async {
    final names = payload.keys.toList();
    for (final name in names) {
      final collection = _collection(userId, name);
      final remote = await collection.get();
      final documents = payload[name]!;
      final operations = <({String id, Map<String, dynamic>? data})>[
        for (final document in remote.docs)
          if (!documents.containsKey(document.id))
            (id: document.id, data: null),
        for (final entry in documents.entries)
          (id: entry.key, data: entry.value),
      ];
      for (var offset = 0; offset < operations.length; offset += 400) {
        final batch = _firestore.batch();
        final end = (offset + 400).clamp(0, operations.length);
        for (final operation in operations.sublist(offset, end)) {
          final reference = collection.doc(operation.id);
          if (operation.data == null) {
            batch.delete(reference);
          } else {
            batch.set(reference, operation.data!);
          }
        }
        await batch.commit();
      }
    }
  }

  void _storeChanged() {
    if (_userId == null || _downloading) return;
    _uploadTimer?.cancel();
    _uploadTimer = Timer(const Duration(milliseconds: 350), _uploadIfChanged);
  }

  Future<void> _uploadIfChanged() async {
    final userId = _userId;
    if (userId == null || _uploading || _downloading) return;
    final generation = _generation;
    final payload = await _localPayload();
    if (_generation != generation || _userId != userId) return;
    final fingerprint = _fingerprint(payload);
    if (fingerprint == _lastFingerprint) return;
    _uploading = true;
    try {
      await _uploadPayload(userId, payload);
      if (_generation != generation || _userId != userId) return;
      _lastFingerprint = fingerprint;
      syncError.value = null;
    } on Exception catch (error) {
      if (_generation == generation) syncError.value = error.toString();
    } finally {
      if (_generation == generation) _uploading = false;
    }
  }

  void _listenForRemoteChanges(String userId, int generation) {
    for (final name in [
      'tasks',
      'events',
      'alarms',
      'chat_messages',
      'focus_sessions',
      'settings',
      'profile',
      'timer',
    ]) {
      final subscription = _collection(userId, name).snapshots().listen(
        (_) => _scheduleDownload(userId, generation),
        onError: (Object error, StackTrace stackTrace) {
          if (_generation == generation) syncError.value = error.toString();
        },
      );
      _subscriptions.add(subscription);
    }
  }

  void _scheduleDownload(String userId, int generation) {
    if (_generation != generation || _userId != userId || _uploading) return;
    _downloadTimer?.cancel();
    _downloadTimer = Timer(
      const Duration(milliseconds: 250),
      () => _downloadChanges(userId, generation),
    );
  }

  Future<void> _downloadChanges(String userId, int generation) async {
    if (_generation != generation ||
        _userId != userId ||
        _uploading ||
        _downloading) {
      return;
    }
    _downloading = true;
    try {
      final remote = await _readCloudData(userId);
      if (_generation != generation || _userId != userId) return;
      final fingerprint = _fingerprint(remote);
      if (fingerprint == _lastFingerprint) return;
      await _applyCloudData(remote);
      _lastFingerprint = fingerprint;
      syncError.value = null;
    } on Exception catch (error) {
      if (_generation == generation) syncError.value = error.toString();
    } finally {
      if (_generation == generation) _downloading = false;
    }
  }
}
