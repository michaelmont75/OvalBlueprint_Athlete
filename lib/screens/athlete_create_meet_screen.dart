import 'package:flutter/material.dart';

import '../services/api_service.dart';

class AthleteCreateMeetScreen extends StatefulWidget {
  const AthleteCreateMeetScreen({super.key, required this.events});

  final List<Map<String, dynamic>> events;

  @override
  State<AthleteCreateMeetScreen> createState() =>
      _AthleteCreateMeetScreenState();
}

class _AthleteCreateMeetScreenState extends State<AthleteCreateMeetScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _venueController = TextEditingController();
  final _apiService = ApiService();

  final Map<int, bool> _selected = {};
  final Map<int, TextEditingController> _times = {};

  DateTime _date = DateTime.now();
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _titleController.dispose();
    _venueController.dispose();
    for (final controller in _times.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _timeController(int eventId) {
    return _times.putIfAbsent(eventId, TextEditingController.new);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final entries = <Map<String, dynamic>>[];
    for (final event in widget.events) {
      final eventId = _int(event['id']);
      if (eventId == null || _selected[eventId] != true) {
        continue;
      }
      final time = double.tryParse(_timeController(eventId).text.trim());
      if (time == null || time < 0) {
        setState(() => _error = 'Enter a valid time for each selected event.');
        return;
      }
      entries.add({'event_id': eventId, 'time': time});
    }

    if (entries.isEmpty) {
      setState(() => _error = 'Select at least one event and enter a time.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });

    final result = await _apiService.createMeet(
      title: _titleController.text.trim(),
      date: _formatDate(_date),
      venue: _venueController.text.trim(),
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
      _error = result.error ?? 'Unable to create meet.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Create Meet')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Custom meets are sent to your coach to add to the team schedule.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Meet title',
                hintText: 'Saturday Time Trial',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a meet title';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today),
              label: Text(_formatDate(_date)),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _venueController,
              decoration: const InputDecoration(
                labelText: 'Venue (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Events & Times',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            if (widget.events.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No events are listed for your team yet.',
                  style: TextStyle(color: Colors.grey),
                ),
              )
            else
              ...widget.events.map(_eventRow),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _isSaving ? null : _submit,
              child: _isSaving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Create Meet'),
            ),
          ],
        ),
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

  static String _formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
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
}
