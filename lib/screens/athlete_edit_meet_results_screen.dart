import 'package:flutter/material.dart';

import '../services/api_service.dart';

class AthleteEditMeetResultsScreen extends StatefulWidget {
  const AthleteEditMeetResultsScreen({
    super.key,
    required this.meet,
    required this.teamEvents,
  });

  final Map<String, dynamic> meet;
  final List<Map<String, dynamic>> teamEvents;

  @override
  State<AthleteEditMeetResultsScreen> createState() =>
      _AthleteEditMeetResultsScreenState();
}

class _AthleteEditMeetResultsScreenState
    extends State<AthleteEditMeetResultsScreen> {
  final _apiService = ApiService();

  final Map<int, bool> _selected = {};
  final Map<int, TextEditingController> _times = {};

  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    final results = _list(widget.meet['results']);
    for (final result in results) {
      final eventId = _int(result['eventId']);
      if (eventId == null) {
        continue;
      }
      _selected[eventId] = true;
      _times[eventId] = TextEditingController(text: _text(result['value']));
    }
  }

  @override
  void dispose() {
    for (final controller in _times.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _timeController(int eventId) {
    return _times.putIfAbsent(eventId, TextEditingController.new);
  }

  Future<void> _save() async {
    final entries = <Map<String, dynamic>>[];
    for (final event in _rows) {
      final eventId = _int(event['id']);
      if (eventId == null || _selected[eventId] != true) {
        continue;
      }
      final text = _timeController(eventId).text.trim();
      if (text.isEmpty) {
        continue;
      }
      final time = double.tryParse(text);
      if (time == null || time < 0) {
        setState(() => _error = 'Enter a valid time for each selected event.');
        return;
      }
      entries.add({'event_id': eventId, 'time': time});
    }

    if (entries.isEmpty) {
      setState(() => _error = 'Enter a time for at least one event.');
      return;
    }

    final meetId = _int(widget.meet['id']);
    if (meetId == null) {
      setState(() => _error = 'That meet could not be found.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final result = await _apiService.updateMeetResults(
      meetId: meetId,
      events: entries,
    );

    if (!mounted) {
      return;
    }

    if (result.isSuccess) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _isSaving = false;
      _error = result.error ?? 'Unable to update results.';
    });
  }

  List<Map<String, dynamic>> get _rows {
    final meetEvents = _list(widget.meet['events']);
    final meetEventIds = <int>{};

    for (final event in meetEvents) {
      final eventId = _int(event['id']);
      if (eventId != null) {
        meetEventIds.add(eventId);
      }
    }

    final rows = <Map<String, dynamic>>[...meetEvents];

    for (final event in widget.teamEvents) {
      final eventId = _int(event['id']);
      if (eventId == null || meetEventIds.contains(eventId)) {
        continue;
      }
      rows.add(event);
    }

    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = _text(widget.meet['title'], fallback: 'Meet');

    return Scaffold(
      appBar: AppBar(title: const Text('Update Results')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Enter the times you recorded for this meet.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          if (_rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No events are available for this meet yet.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          else
            ..._rows.map(_eventRow),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _isSaving ? null : _save,
            child: _isSaving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save Results'),
          ),
        ],
      ),
    );
  }

  Widget _eventRow(Map<String, dynamic> event) {
    final eventId = _int(event['id']);
    if (eventId == null) {
      return const SizedBox.shrink();
    }
    final selected = _selected[eventId] == true;
    final name = _text(event['name'], fallback: 'Event');
    final distance = _text(event['distance']);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Checkbox(
            value: selected,
            onChanged: (value) {
              setState(() => _selected[eventId] = value ?? false);
            },
          ),
          Expanded(child: Text(distance.isEmpty ? name : '$name · $distance')),
          SizedBox(
            width: 108,
            child: TextField(
              controller: _timeController(eventId),
              enabled: selected,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Time (s)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static int? _int(Object? value) {
    if (value is int) {
      return value;
    }
    return int.tryParse(value?.toString() ?? '');
  }

  static String _text(Object? value, {String fallback = ''}) {
    final text = value?.toString() ?? '';
    return text.isEmpty ? fallback : text;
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
}
