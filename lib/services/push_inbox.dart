import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PushWorkoutEntry {
  const PushWorkoutEntry({
    required this.id,
    required this.title,
    required this.body,
    required this.receivedAt,
    this.planId,
    this.workoutIds = const [],
    this.seen = false,
  });

  final String id;
  final String title;
  final String body;
  final DateTime receivedAt;
  final int? planId;
  final List<int> workoutIds;
  final bool seen;

  PushWorkoutEntry copyWith({bool? seen}) {
    return PushWorkoutEntry(
      id: id,
      title: title,
      body: body,
      receivedAt: receivedAt,
      planId: planId,
      workoutIds: workoutIds,
      seen: seen ?? this.seen,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'receivedAt': receivedAt.toIso8601String(),
      'planId': planId,
      'workoutIds': workoutIds,
      'seen': seen,
    };
  }

  factory PushWorkoutEntry.fromJson(Map<String, dynamic> json) {
    final rawIds = json['workoutIds'];
    return PushWorkoutEntry(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      receivedAt:
          DateTime.tryParse(json['receivedAt']?.toString() ?? '') ??
          DateTime.now(),
      planId: int.tryParse(json['planId']?.toString() ?? ''),
      workoutIds: rawIds is List
          ? rawIds
                .map((id) => int.tryParse(id.toString()))
                .whereType<int>()
                .toList()
          : const [],
      seen: json['seen'] == true,
    );
  }
}

class PushInbox extends ChangeNotifier {
  PushInbox._();

  static final PushInbox instance = PushInbox._();

  static const String _storageKey = 'push_workout_inbox';
  static const int _maxEntries = 50;

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  final List<PushWorkoutEntry> _entries = [];
  bool _loaded = false;

  List<PushWorkoutEntry> get entries =>
      List<PushWorkoutEntry>.unmodifiable(_entries);

  int get unreadCount => _entries.where((entry) => !entry.seen).length;

  Future<void> load() async {
    if (_loaded) {
      return;
    }

    try {
      final raw = await _preferences.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _entries
            ..clear()
            ..addAll(
              decoded.whereType<Map>().map(
                (item) =>
                    PushWorkoutEntry.fromJson(Map<String, dynamic>.from(item)),
              ),
            );
        }
      }
    } catch (error) {
      debugPrint('Unable to read the push inbox. $error');
    }

    _loaded = true;
    notifyListeners();
  }

  Future<void> add(PushWorkoutEntry entry) async {
    if (entry.id.isEmpty) {
      return;
    }

    _entries.removeWhere((existing) => existing.id == entry.id);
    _entries.insert(0, entry);

    if (_entries.length > _maxEntries) {
      _entries.removeRange(_maxEntries, _entries.length);
    }

    await _persist();
  }

  Future<void> markSeen(String id) async {
    final index = _entries.indexWhere((entry) => entry.id == id);
    if (index == -1 || _entries[index].seen) {
      return;
    }

    _entries[index] = _entries[index].copyWith(seen: true);
    await _persist();
  }

  Future<void> markAllSeen() async {
    var changed = false;
    for (var index = 0; index < _entries.length; index++) {
      if (!_entries[index].seen) {
        _entries[index] = _entries[index].copyWith(seen: true);
        changed = true;
      }
    }

    if (changed) {
      await _persist();
    }
  }

  Future<void> clear() async {
    _entries.clear();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      await _preferences.setString(
        _storageKey,
        jsonEncode(_entries.map((entry) => entry.toJson()).toList()),
      );
    } catch (error) {
      debugPrint('Unable to save the push inbox. $error');
    }

    notifyListeners();
  }
}
