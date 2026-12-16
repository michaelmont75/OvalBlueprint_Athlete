import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/push_inbox.dart';
import '../services/push_service.dart';
import '../widgets/push_inbox_button.dart';
import 'athlete_workout_screen.dart';

class AthleteDashboardScreen extends StatefulWidget {
  const AthleteDashboardScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<AthleteDashboardScreen> createState() => _AthleteDashboardScreenState();
}

class _AthleteDashboardScreenState extends State<AthleteDashboardScreen> {
  final _apiService = ApiService();
  final _pushService = PushService();

  Map<String, dynamic>? _data;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _pushService.initialize(onNotificationTap: (_) => _loadDashboard());
  }

  Future<void> _openPushEntry(PushWorkoutEntry entry) async {
    await _loadDashboard();
    if (!mounted) {
      return;
    }

    final plan = _findPlan(entry.planId);
    final workout = _findWorkout(plan, entry.workoutIds);

    if (plan == null || workout == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('That workout is not available yet. Pull to refresh.'),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AthleteWorkoutScreen(plan: plan, workout: workout),
      ),
    );
  }

  Map<String, dynamic>? _findPlan(int? planId) {
    if (planId == null) {
      return null;
    }

    for (final plan in _list(_data?['plans'])) {
      if (_number(plan['id'])?.toInt() == planId) {
        return plan;
      }
    }

    return null;
  }

  Map<String, dynamic>? _findWorkout(
    Map<String, dynamic>? plan,
    List<int> workoutIds,
  ) {
    if (plan == null) {
      return null;
    }

    final workouts = _list(plan['workouts']);
    if (workoutIds.isEmpty) {
      return workouts.isEmpty ? null : workouts.first;
    }

    for (final workout in workouts) {
      if (workoutIds.contains(_number(workout['id'])?.toInt())) {
        return workout;
      }
    }

    return workouts.isEmpty ? null : workouts.first;
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final result = await _apiService.getDashboard();
    if (!mounted) {
      return;
    }

    setState(() {
      _isLoading = false;
      if (result.isSuccess) {
        _data = result.data;
      } else {
        _error = result.error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('OB Athlete'),
        actions: [
          PushInboxButton(onOpen: _openPushEntry),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadDashboard,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Log out',
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _ErrorState(message: _error!, onRetry: _loadDashboard)
          : RefreshIndicator(
              onRefresh: _loadDashboard,
              child: _buildContent(context),
            ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final athlete = _map(_data?['athlete']);
    final events = _list(_data?['events']);
    final goals = _list(_data?['goals']);
    final pbs = _list(_data?['personalBests']);
    final results = _list(_data?['results']);
    final plans = _list(_data?['plans']);

    final first = _text(athlete['firstName']);
    final last = _text(athlete['lastName']);
    final name = [first, last].where((part) => part.isNotEmpty).join(' ');
    final eventNames = events
        .map((event) => _text(event['name']))
        .where((event) => event.isNotEmpty)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _heroCard(
          context,
          name.isEmpty ? 'Athlete' : name,
          [
            if (_text(athlete['classification']).isNotEmpty)
              _text(athlete['classification']),
            if (_text(athlete['gradYear']).isNotEmpty)
              'Class of ${_text(athlete['gradYear'])}',
            if (eventNames.isNotEmpty) eventNames.join(' · '),
          ].where((line) => line.isNotEmpty).join(' • '),
        ),
        const SizedBox(height: 16),
        _section(
          context,
          'Personal Bests',
          pbs.isEmpty
              ? [_emptyText('No personal bests recorded yet.')]
              : pbs
                    .map(
                      (pb) => _statRow(
                        _text(pb['eventName'], fallback: 'Event'),
                        _clock(_number(pb['value'])),
                      ),
                    )
                    .toList(),
        ),
        const SizedBox(height: 16),
        _section(
          context,
          'Season Goals',
          goals.isEmpty
              ? [_emptyText('No training goals assigned yet.')]
              : goals.map((goal) => _goalTile(context, goal)).toList(),
        ),
        const SizedBox(height: 16),
        _section(
          context,
          'Assigned Workouts',
          plans.isEmpty
              ? [_emptyText('No workouts assigned yet.')]
              : plans.map((plan) => _planCard(context, plan)).toList(),
        ),
        const SizedBox(height: 16),
        _section(
          context,
          'Recent Results',
          results.isEmpty
              ? [_emptyText('No competition results yet.')]
              : results.map((result) => _resultTile(context, result)).toList(),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _heroCard(BuildContext context, String name, String meta) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0B2B52), Color(0xFF0866E7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: Colors.white.withAlpha(30),
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : 'A',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome, $name',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (meta.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      meta,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title, List<Widget> children) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _goalTile(BuildContext context, Map<String, dynamic> goal) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.flag_outlined, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _text(goal['eventName'], fallback: 'Event'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  'Current ${_clock(_number(goal['currentTimeSeconds']))} → '
                  'Goal ${_clock(_number(goal['goalSeconds']))}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (_text(goal['seasonName']).isNotEmpty)
                  Text(
                    _text(goal['seasonName']),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _planCard(BuildContext context, Map<String, dynamic> plan) {
    final workouts = _list(plan['workouts']);
    final eventName = _text(plan['eventName'], fallback: 'Training');
    final week = _text(plan['seasonWeek']);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(eventName, style: const TextStyle(fontWeight: FontWeight.bold)),
          if (week.isNotEmpty)
            Text('Week $week', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          ...workouts.map(
            (workout) => Material(
              type: MaterialType.transparency,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.fitness_center),
                title: Text(_text(workout['name'], fallback: 'Workout')),
                subtitle: Text(_workoutSummary(workout)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        AthleteWorkoutScreen(plan: plan, workout: workout),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultTile(BuildContext context, Map<String, dynamic> result) {
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.emoji_events_outlined),
        title: Text(_text(result['eventName'], fallback: 'Event')),
        subtitle: Text(
          [
            _text(result['meetName']),
            _text(result['meetDate']),
          ].where((part) => part.isNotEmpty).join(' • '),
        ),
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _resultValue(result),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            if (_number(result['placing']) != null)
              Text(
                'Placed ${_text(result['placing'])}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }

  String _workoutSummary(Map<String, dynamic> workout) {
    final exercises = _list(workout['exercises']);
    if (exercises.isEmpty) {
      return _text(workout['scheduledDate']);
    }
    final first = exercises.first;
    final target = _clock(_number(first['targetTime']));
    final rest = _number(first['restMinutes']);
    final parts = [
      if (_text(workout['scheduledDate']).isNotEmpty)
        _text(workout['scheduledDate']),
      if (target.isNotEmpty) 'Target $target',
      if (rest != null)
        'Rest ${rest.toStringAsFixed(rest == rest.round() ? 0 : 1)} min',
    ];
    return parts.join(' • ');
  }

  String _resultValue(Map<String, dynamic> result) {
    final value = _text(result['value']);
    final units = _text(result['units']);
    return units.isEmpty ? value : '$value $units';
  }

  Widget _emptyText(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(text, style: const TextStyle(color: Colors.grey)),
    );
  }

  static Map<String, dynamic> _map(Object? value) {
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  static List<Map<String, dynamic>> _list(Object? value) {
    if (value is List) {
      return value
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    return [];
  }

  static String _text(Object? value, {String fallback = ''}) {
    final text = value?.toString() ?? '';
    return text.isEmpty ? fallback : text;
  }

  static double? _number(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '');
  }

  static String _clock(double? seconds) {
    if (seconds == null || seconds <= 0) {
      return '';
    }
    final whole = seconds.floor();
    final minutes = whole ~/ 60;
    final remaining = whole % 60;
    final hundredths = ((seconds - whole) * 100).round();
    return '$minutes:${remaining.toString().padLeft(2, '0')}'
        '${hundredths > 0 ? '.${hundredths.toString().padLeft(2, '0')}' : ''}';
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 40),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
