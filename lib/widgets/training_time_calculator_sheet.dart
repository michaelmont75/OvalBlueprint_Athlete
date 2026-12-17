import 'package:flutter/material.dart';

import '../services/api_service.dart';

class TrainingTimeCalculatorSheet extends StatefulWidget {
  const TrainingTimeCalculatorSheet({super.key});

  @override
  State<TrainingTimeCalculatorSheet> createState() =>
      _TrainingTimeCalculatorSheetState();
}

class _TrainingTimeCalculatorSheetState
    extends State<TrainingTimeCalculatorSheet> {
  final _distanceController = TextEditingController();
  final _apiService = ApiService();

  List<Map<String, dynamic>> _energySystems = const [];
  int? _selectedEnergySystemId;
  bool _loadingSystems = true;
  bool _calculating = false;
  String? _error;
  Map<String, dynamic>? _result;

  @override
  void initState() {
    super.initState();
    _loadEnergySystems();
  }

  @override
  void dispose() {
    _distanceController.dispose();
    super.dispose();
  }

  Future<void> _loadEnergySystems() async {
    final result = await _apiService.getEnergySystems();
    if (!mounted) {
      return;
    }

    setState(() {
      _loadingSystems = false;
      if (result.isSuccess) {
        final raw = result.data?['energySystems'];
        _energySystems = raw is List
            ? raw
                  .whereType<Map>()
                  .map((item) => Map<String, dynamic>.from(item))
                  .toList()
            : [];
        if (_energySystems.isNotEmpty) {
          _selectedEnergySystemId = _int(_energySystems.first['id']);
        }
      } else {
        _error = result.error ?? 'Unable to load energy systems.';
      }
    });
  }

  Future<void> _calculate() async {
    final distance = double.tryParse(_distanceController.text.trim());
    if (distance == null || distance <= 0) {
      setState(() => _error = 'Enter a distance in meters greater than 0.');
      return;
    }
    final systemId = _selectedEnergySystemId;
    if (systemId == null) {
      setState(() => _error = 'Select an energy system.');
      return;
    }

    setState(() {
      _calculating = true;
      _error = null;
    });

    final result = await _apiService.calculateTrainingTime(
      distance: distance,
      energySystemId: systemId,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _calculating = false;
      if (result.isSuccess) {
        _result = result.data;
      } else {
        _error = result.error ?? 'Unable to calculate a time.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final energySystems = _energySystems;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.dividerColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Training Time Calculator',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Uses your earliest incomplete weekly goal as the reference and scales it to the distance and energy system you choose.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _distanceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Distance (meters)',
                  hintText: 'e.g. 1200',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              if (_loadingSystems)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                DropdownButtonFormField<int>(
                  initialValue: _selectedEnergySystemId,
                  decoration: const InputDecoration(
                    labelText: 'Energy system',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final system in energySystems)
                      DropdownMenuItem<int>(
                        value: _int(system['id']),
                        child: Text(_systemLabel(system)),
                      ),
                  ],
                  onChanged: _calculating
                      ? null
                      : (value) => setState(() {
                          _selectedEnergySystemId = value;
                          _result = null;
                        }),
                ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _calculating ? null : _calculate,
                icon: const Icon(Icons.speed),
                label: Text(_calculating ? 'Calculating…' : 'Generate time'),
              ),
              const SizedBox(height: 16),
              if (_result != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _text(_result!['timeDisplay'], fallback: '—'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Target pace for ${_text(_result!['distance'])} m at '
                        '${_formatPercent(_result!['energySystem'])} effort '
                        '(${_text(_map(_result!['energySystem'])['title'])}).',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Based on Week ${_map(_result!['source'])['weekNumber']} '
                        'of your ${_text(_map(_result!['source'])['eventName'])} goal '
                        '(target ${_text(_map(_result!['source'])['targetDisplay'])}).',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _systemLabel(Map<String, dynamic> system) {
    final title = _text(system['title'], fallback: 'Energy system');
    final percent = _number(system['percent'] ?? system['minPercent']);
    if (percent == null) {
      return title;
    }
    return '$title (${percent == percent.roundToDouble() ? percent.toInt() : percent.toStringAsFixed(1)}%)';
  }

  String _formatPercent(Object? energySystem) {
    final map = _map(energySystem);
    final percent = _number(map['intensityPercent']);
    if (percent == null) {
      return '—';
    }
    return percent == percent.roundToDouble()
        ? '${percent.toInt()}%'
        : '${percent.toStringAsFixed(1)}%';
  }

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};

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

  static int? _int(Object? value) {
    if (value is int) {
      return value;
    }
    return int.tryParse(value?.toString() ?? '');
  }
}
