import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/push_inbox.dart';
import '../services/push_service.dart';
import '../widgets/push_inbox_button.dart';
import '../widgets/training_time_calculator_sheet.dart';
import 'athlete_create_meet_screen.dart';
import 'athlete_edit_meet_results_screen.dart';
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
  final Map<String, bool> _expandedSections = {};
  final Set<String> _expandedWorkouts = {};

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

  Future<void> _openCreateMeet() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            AthleteCreateMeetScreen(events: _list(_data?['events'])),
      ),
    );

    if (created == true && mounted) {
      await _loadDashboard();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Custom meet created and sent to your coach.'),
          ),
        );
      }
    }
  }

  Future<void> _openEditMeetResults(Map<String, dynamic> meet) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AthleteEditMeetResultsScreen(
          meet: meet,
          teamEvents: _list(_data?['events']),
        ),
      ),
    );

    if (updated == true && mounted) {
      await _loadDashboard();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Meet results updated.')));
      }
    }
  }

  Future<void> _openTrainingTimeCalculator() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const TrainingTimeCalculatorSheet(),
    );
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
          IconButton(
            tooltip: 'Training time calculator',
            icon: const Icon(Icons.calculate_outlined),
            onPressed: _openTrainingTimeCalculator,
          ),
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
    final meets = _list(_data?['meets']);
    final unmetGoals = _list(_data?['unmetWeeklyGoals']);
    final assignedWorkouts = _assignedWorkouts(plans);

    final first = _text(athlete['firstName']);
    final last = _text(athlete['lastName']);
    final name = [first, last].where((part) => part.isNotEmpty).join(' ');
    final eventNames = events
        .map((event) => _text(event['name']))
        .where((event) => event.isNotEmpty)
        .toList();
    final scholarshipBenchmark = _text(_data?['scholarshipBenchmark']);

    final headerLine = [
      _text(athlete['classification']),
      if (_text(athlete['gradYear']).isNotEmpty)
        'Class of ${_text(athlete['gradYear'])}',
      scholarshipBenchmark,
    ].where((part) => part.isNotEmpty).join(' • ');

    final eventLine = eventNames.join(' · ');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _heroCard(context, name.isEmpty ? 'Athlete' : name, [
          headerLine,
          eventLine,
        ]),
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
          'Unmet Weekly Goals',
          unmetGoals.isEmpty
              ? [_emptyText('All weekly goals satisfied so far.')]
              : unmetGoals
                    .map((goal) => _unmetGoalTile(context, goal))
                    .toList(),
          collapseKey: 'section:unmet',
        ),
        const SizedBox(height: 16),
        _section(
          context,
          'Assigned Workouts',
          assignedWorkouts.isEmpty
              ? [_emptyText('No workouts assigned yet.')]
              : [
                  ...assignedWorkouts
                      .take(5)
                      .map((entry) => _assignedWorkoutCard(context, entry)),
                  if (assignedWorkouts.length > 5)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Showing 5 most recently pushed workouts',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
          collapseKey: 'section:assigned',
        ),
        const SizedBox(height: 16),
        _section(
          context,
          'Track Meets',
          meets.isEmpty
              ? [_emptyText('No track meets yet. Create one to get started.')]
              : meets.map((meet) => _meetCard(context, meet)).toList(),
          action: TextButton.icon(
            onPressed: _openCreateMeet,
            icon: const Icon(Icons.add),
            label: const Text('Create Meet'),
          ),
          collapseKey: 'section:meets',
        ),
        const SizedBox(height: 16),
        _section(
          context,
          'Recent Results',
          results.isEmpty
              ? [_emptyText('No competition results yet.')]
              : results.map((result) => _resultTile(context, result)).toList(),
          collapseKey: 'section:results',
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _heroCard(BuildContext context, String name, List<String> lines) {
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
                ...lines
                    .where((line) => line.isNotEmpty)
                    .map(
                      (line) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          line,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white70,
                          ),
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

  Widget _section(
    BuildContext context,
    String title,
    List<Widget> children, {
    Widget? action,
    String? collapseKey,
    bool startsExpanded = true,
  }) {
    final theme = Theme.of(context);
    final expanded = collapseKey == null
        ? true
        : (_expandedSections[collapseKey] ?? startsExpanded);

    final titleRow = Row(
      children: [
        if (collapseKey != null) ...[
          Icon(expanded ? Icons.expand_less : Icons.expand_more, size: 20),
          const SizedBox(width: 4),
        ],
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: collapseKey == null
                    ? titleRow
                    : InkWell(
                        onTap: () => setState(
                          () => _expandedSections[collapseKey] = !expanded,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        child: titleRow,
                      ),
              ),
              ?action,
            ],
          ),
          if (expanded) ...[const SizedBox(height: 12), ...children],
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

  Widget _unmetGoalTile(BuildContext context, Map<String, dynamic> goal) {
    final theme = Theme.of(context);
    final week = _text(goal['weekNumber']);
    final target = _text(goal['targetDisplay']);
    final season = _text(goal['seasonName']);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.flag_outlined, size: 20, color: Colors.orange),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _text(goal['eventName'], fallback: 'Event'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (season.isNotEmpty)
                  Text(season, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Text(
            'W$week - $target',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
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

  List<Map<String, dynamic>> _assignedWorkouts(
    List<Map<String, dynamic>> plans,
  ) {
    final pushed = List<Map<String, dynamic>>.from(plans)
      ..sort(
        (a, b) =>
            _parseDate(_text(b['pushedAt']))
                .compareTo(_parseDate(_text(a['pushedAt']))),
      );

    final entries = <Map<String, dynamic>>[];
    for (final plan in pushed) {
      for (final workout in _list(plan['workouts'])) {
        entries.add({'plan': plan, 'workout': workout});
      }
    }
    return entries;
  }

  DateTime _parseDate(String value) {
    return DateTime.tryParse(value) ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  Widget _assignedWorkoutCard(
    BuildContext context,
    Map<String, dynamic> entry,
  ) {
    final plan = _map(entry['plan']);
    final workout = _map(entry['workout']);
    final theme = Theme.of(context);
    final key = '${plan['id']}:${workout['id']}';
    final expanded = _expandedWorkouts.contains(key);
    final exercises = _list(workout['exercises']);
    final eventName = _text(plan['eventName'], fallback: 'Training');
    final week = _text(plan['seasonWeek']);
    final pushed = _parseDate(_text(plan['pushedAt']));
    final pushedLabel = _text(plan['pushedAt']).isNotEmpty
        ? 'Pushed ${pushed.year.toString().padLeft(4, '0')}-${pushed.month.toString().padLeft(2, '0')}-${pushed.day.toString().padLeft(2, '0')}'
        : '';
    final subtitle = [
      eventName,
      if (week.isNotEmpty) 'Week $week',
      if (pushedLabel.isNotEmpty) pushedLabel,
    ].where((part) => part.isNotEmpty).join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor.withAlpha(80)),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() {
              if (!_expandedWorkouts.remove(key)) {
                _expandedWorkouts.add(key);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.fitness_center),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _text(workout['name'], fallback: 'Workout'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(subtitle, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  if (exercises.isEmpty)
                    Text(
                      'No exercises listed.',
                      style: theme.textTheme.bodySmall,
                    )
                  else
                    ...exercises.map(
                      (exercise) => _workoutExerciseRow(context, exercise),
                    ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Open Workout'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AthleteWorkoutScreen(
                            plan: plan,
                            workout: workout,
                          ),
                        ),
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

  Widget _workoutExerciseRow(
    BuildContext context,
    Map<String, dynamic> exercise,
  ) {
    final theme = Theme.of(context);
    final name = _text(exercise['name'], fallback: 'Exercise');
    final sets = _text(exercise['sets']);
    final reps = _text(exercise['reps']);
    final target = _clock(_number(exercise['targetTime']));
    final rest = _number(exercise['restMinutes']);
    final details = [
      if (sets.isNotEmpty && reps.isNotEmpty) '$sets × $reps',
      if (target.isNotEmpty) 'target $target',
      if (rest != null) 'rest ${_formatRest(rest)}',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          const Icon(Icons.circle, size: 6, color: Colors.grey),
          const SizedBox(width: 8),
          Expanded(child: Text(name)),
          if (details.isNotEmpty)
            Text(details, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  String _formatRest(double minutes) {
    return minutes == minutes.round()
        ? '${minutes.round()} min'
        : '${minutes.toStringAsFixed(1)} min';
  }

  Widget _meetCard(BuildContext context, Map<String, dynamic> meet) {
    final theme = Theme.of(context);
    final events = _list(meet['events']);
    final results = _list(meet['results']);
    final resultByEvent = <String, Map<String, dynamic>>{};
    for (final result in results) {
      final eventId = _text(result['eventId']);
      if (eventId.isNotEmpty) {
        resultByEvent[eventId] = result;
      }
    }
    final title = _text(meet['title'], fallback: 'Meet');
    final date = _text(meet['date']);
    final venue = _text(meet['venue']);
    final pending = meet['isPending'] == true;

    final lines = <Widget>[];
    for (final event in events) {
      final eventId = _text(event['id']);
      final result = resultByEvent[eventId];
      lines.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _text(event['name'], fallback: 'Event'),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              if (_text(result?['status']) == 'pending')
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Pending',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber.shade900,
                    ),
                  ),
                ),
              Text(
                result == null ? '—' : _resultValue(result),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    }
    if (lines.isEmpty) {
      lines.add(_emptyText('No events listed for this meet.'));
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: theme.dividerColor.withAlpha(80)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: 'Update results',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _openEditMeetResults(meet),
                  icon: const Icon(Icons.edit_outlined, size: 20),
                ),
                if (pending)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Pending coach',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
              ],
            ),
            if ([date, venue].where((part) => part.isNotEmpty).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  [date, venue].where((part) => part.isNotEmpty).join(' • '),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 6),
            ...lines,
          ],
        ),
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
