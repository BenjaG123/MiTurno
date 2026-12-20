import 'package:flutter/material.dart';

import '../../../app/shift_theme.dart';
import '../../../core/platform/configurator_flag.dart';
import '../../calendar_view/presentation/calendar_formatters.dart';
import '../domain/calendar_date.dart';
import '../domain/scheduled_day.dart';
import '../domain/shift_calculator.dart';
import '../domain/shift_day_type.dart';
import '../domain/shift_pattern.dart';

/// Pantalla para configurar o editar el patrón de jornadas activo.
class PatternConfiguratorScreen extends StatefulWidget {
  /// Crea el configurador; [onSave] recibe el patrón construido.
  const PatternConfiguratorScreen({
    super.key,
    required this.onSave,
    this.initialPattern,
    this.onCancel,
    this.clock = DateTime.now,
  });

  /// Callback que persiste el patrón configurado.
  final Future<void> Function(ShiftPattern pattern) onSave;

  /// Patrón existente que se edita, o `null` si se crea uno nuevo.
  final ShiftPattern? initialPattern;

  /// Acción opcional para cancelar la edición.
  final VoidCallback? onCancel;

  /// Reloj inyectable para fijar la fecha de inicio en pruebas.
  final DateTime Function() clock;

  @override
  State<PatternConfiguratorScreen> createState() =>
      _PatternConfiguratorScreenState();
}

enum _CustomMode { workRest, sequence }

class _PatternConfiguratorScreenState
    extends State<PatternConfiguratorScreen> {
  static const String _preset7x7 = 'preset-7x7';
  static const String _preset5x2 = 'preset-5x2';
  static const String _preset3x4 = 'preset-3x4';
  static const String _presetCustom = 'preset-custom';
  static const String _preset10x10 = 'preset-10x10';
  static const String _preset14x14 = 'preset-14x14';
  static const String _preset8x6 = 'preset-8x6';
  static const String _preset4x4 = 'preset-4x4';
  static const String _preset4x3 = 'preset-4x3';

  /// Días de trabajo y descanso de cada preset, en orden de presentación.
  static const Map<String, (int work, int rest)> _presetDays =
      <String, (int work, int rest)>{
    _preset7x7: (7, 7),
    _preset5x2: (5, 2),
    _preset3x4: (3, 4),
    _preset10x10: (10, 10),
    _preset14x14: (14, 14),
    _preset8x6: (8, 6),
    _preset4x4: (4, 4),
    _preset4x3: (4, 3),
  };

  /// Etiqueta visible de cada preset.
  static const Map<String, String> _presetLabels = <String, String>{
    _preset7x7: '7x7',
    _preset5x2: '5x2',
    _preset3x4: '3x4',
    _preset10x10: '10x10',
    _preset14x14: '14x14',
    _preset8x6: '8x6',
    _preset4x4: '4x4',
    _preset4x3: '4x3 (administrativo)',
  };

  /// Devuelve la clave del preset que coincide con la duración indicada.
  static String? _presetKeyFor(int workDays, int restDays) {
    for (final entry in _presetDays.entries) {
      if (entry.value.$1 == workDays && entry.value.$2 == restDays) {
        return entry.key;
      }
    }
    return null;
  }

  late DateTime _anchorDate;
  late final TextEditingController _anchorDateController;
  String? _anchorDateError;

  String _presetKey = _preset7x7;
  _CustomMode _customMode = _CustomMode.workRest;
  int _workDays = 5;
  int _restDays = 2;
  List<ShiftDayType> _sequence = <ShiftDayType>[
    ShiftDayType.work,
    ShiftDayType.rest,
  ];

  bool _saving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // Mientras el configurador/editor esté montado, el botón flotante de
    // avisos del Web se oculta para no tapar «Guardar jornada».
    setConfiguratorOpenFlag(true);
    setNotificationsScreenOpenFlag(false);
    final initial = widget.initialPattern;
    _anchorDate = normalizeToUtcDate(
      initial?.anchorDate ?? widget.clock(),
    );
    _anchorDateController = TextEditingController(
      text: formatCalendarDate(_anchorDate),
    );

    if (initial == null) {
      _presetKey = _preset7x7;
    } else if (initial.sequence != null) {
      _presetKey = _presetCustom;
      _customMode = _CustomMode.sequence;
      _sequence = List<ShiftDayType>.of(initial.sequence!);
    } else {
      final detected = _presetKeyFor(initial.workDays, initial.restDays);
      if (detected != null) {
        _presetKey = detected;
      } else {
        _presetKey = _presetCustom;
        _customMode = _CustomMode.workRest;
        _workDays = initial.workDays;
        _restDays = initial.restDays;
      }
    }
  }

  @override
  void dispose() {
    setConfiguratorOpenFlag(false);
    _anchorDateController.dispose();
    super.dispose();
  }

  DateTime? _parseCalendarDate(String raw) {
    final trimmed = raw.trim();
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(trimmed);
    if (match == null) {
      return null;
    }
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    final candidate = DateTime.utc(year, month, day);
    if (candidate.year != year ||
        candidate.month != month ||
        candidate.day != day) {
      return null;
    }
    return candidate;
  }

  void _onAnchorDateChanged(String value) {
    final parsed = _parseCalendarDate(value);
    setState(() {
      if (parsed == null) {
        _anchorDateError =
            'Introduce una fecha válida con formato AAAA-MM-DD';
      } else {
        _anchorDateError = null;
        _anchorDate = normalizeToUtcDate(parsed);
      }
    });
  }

  Future<void> _pickAnchorDate() async {
    final firstDate = DateTime.utc(1900, 1, 1);
    final lastDate = DateTime.utc(2100, 12, 31);
    final initialDate = _anchorDate.isBefore(firstDate)
        ? firstDate
        : _anchorDate.isAfter(lastDate)
            ? lastDate
            : _anchorDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (!mounted || picked == null) {
      return;
    }
    final normalized = normalizeToUtcDate(picked);
    setState(() {
      _anchorDate = normalized;
      _anchorDateError = null;
      _anchorDateController.text = formatCalendarDate(normalized);
    });
  }

  ShiftPattern _buildPattern(DateTime anchorDate) {
    final id = widget.initialPattern?.id ??
        (_presetKey == _presetCustom ? 'custom' : _presetKey);
    final presetDays = _presetDays[_presetKey];
    if (presetDays != null) {
      return ShiftPattern(
        id: id,
        name: _presetLabels[_presetKey]!,
        workDays: presetDays.$1,
        restDays: presetDays.$2,
        anchorDate: anchorDate,
      );
    }

    if (_customMode == _CustomMode.sequence) {
      final sequence = List<ShiftDayType>.of(_sequence);
      final workCount =
          sequence.where((type) => type == ShiftDayType.work).length;
      final restCount =
          sequence.where((type) => type == ShiftDayType.rest).length;
      return ShiftPattern.custom(
        id: id,
        name: 'Personalizado',
        workDays: workCount > 0 ? workCount : 1,
        restDays: restCount > 0 ? restCount : 1,
        anchorDate: anchorDate,
        sequence: sequence,
      );
    }
    return ShiftPattern(
      id: id,
      name: 'Personalizado',
      workDays: _workDays,
      restDays: _restDays,
      anchorDate: anchorDate,
    );
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final parsed = _parseCalendarDate(_anchorDateController.text);
    if (parsed == null) {
      setState(() {
        _anchorDateError =
            'Introduce una fecha válida con formato AAAA-MM-DD';
        _errorMessage = null;
      });
      return;
    }
    final normalizedAnchor = normalizeToUtcDate(parsed);
    final pattern = _buildPattern(normalizedAnchor);
    setState(() {
      _saving = true;
      _errorMessage = null;
      _anchorDate = normalizedAnchor;
      _anchorDateError = null;
    });
    try {
      await widget.onSave(pattern);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'No se pudo guardar la jornada: $error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  void _cycleSequenceDay(int index) {
    final current = _sequence[index];
    final next = switch (current) {
      ShiftDayType.work => ShiftDayType.rest,
      ShiftDayType.rest => ShiftDayType.custom,
      ShiftDayType.custom => ShiftDayType.work,
    };
    setState(() {
      _sequence = List<ShiftDayType>.of(_sequence)..[index] = next;
    });
  }

  void _removeSequenceDay(int index) {
    if (_sequence.length <= 1) {
      return;
    }
    setState(() {
      _sequence = List<ShiftDayType>.of(_sequence)..removeAt(index);
    });
  }

  Widget _buildPresetChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in _presetDays.entries)
          ChoiceChip(
            key: Key(entry.key),
            label: Text(_presetLabels[entry.key]!),
            selected: _presetKey == entry.key,
            onSelected: (_) => setState(() => _presetKey = entry.key),
          ),
        ChoiceChip(
          key: const Key(_presetCustom),
          label: const Text('Personalizado'),
          selected: _presetKey == _presetCustom,
          onSelected: (_) => setState(() => _presetKey = _presetCustom),
        ),
      ],
    );
  }

  Widget _buildCustomSection() {
    if (_presetKey != _presetCustom) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const Key('custom-mode-work-rest'),
              label: const Text('Días de trabajo/descanso'),
              selected: _customMode == _CustomMode.workRest,
              onSelected: (_) =>
                  setState(() => _customMode = _CustomMode.workRest),
            ),
            ChoiceChip(
              key: const Key('custom-mode-sequence'),
              label: const Text('Secuencia personalizada'),
              selected: _customMode == _CustomMode.sequence,
              onSelected: (_) =>
                  setState(() => _customMode = _CustomMode.sequence),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_customMode == _CustomMode.workRest)
          _buildWorkRestEditor()
        else
          _buildSequenceEditor(),
      ],
    );
  }

  Widget _buildStepperRow({
    required String label,
    required String prefix,
    required int value,
    required VoidCallback onDecrement,
    required VoidCallback onIncrement,
  }) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          key: Key('$prefix-decrement'),
          tooltip: 'Reducir $label',
          onPressed: value > 1 ? onDecrement : null,
          icon: const Icon(Icons.remove),
        ),
        Text('$value', key: Key('$prefix-value')),
        IconButton(
          key: Key('$prefix-increment'),
          tooltip: 'Aumentar $label',
          onPressed: onIncrement,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }

  Widget _buildWorkRestEditor() {
    return Column(
      children: [
        _buildStepperRow(
          label: 'Días de trabajo',
          prefix: 'work-days',
          value: _workDays,
          onDecrement: () => setState(() => _workDays--),
          onIncrement: () => setState(() => _workDays++),
        ),
        _buildStepperRow(
          label: 'Días de descanso',
          prefix: 'rest-days',
          value: _restDays,
          onDecrement: () => setState(() => _restDays--),
          onIncrement: () => setState(() => _restDays++),
        ),
      ],
    );
  }

  Widget _buildSequenceEditor() {
    final canRemove = _sequence.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < _sequence.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(width: 56, child: Text('Día ${index + 1}')),
                Expanded(
                  child: InkWell(
                    key: Key('sequence-day-${index + 1}'),
                    onTap: () => _cycleSequenceDay(index),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(dayTypeLabel(_sequence[index])),
                    ),
                  ),
                ),
                IconButton(
                  key: Key('sequence-remove-${index + 1}'),
                  tooltip: 'Eliminar día',
                  onPressed: canRemove
                      ? () => _removeSequenceDay(index)
                      : null,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('sequence-add'),
            onPressed: () {
              setState(() {
                _sequence = <ShiftDayType>[
                  ..._sequence,
                  ShiftDayType.work,
                ];
              });
            },
            icon: const Icon(Icons.add),
            label: const Text('Añadir día'),
          ),
        ),
      ],
    );
  }

  Widget _buildAnchorDateSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('anchor-date-field'),
          controller: _anchorDateController,
          onChanged: _onAnchorDateChanged,
          decoration: InputDecoration(
            labelText: 'Fecha de inicio del ciclo',
            hintText: 'AAAA-MM-DD',
            helperText: 'Se guarda como fecha de calendario sin hora ni zona '
                'horaria (medianoche UTC).',
            errorText: _anchorDateError,
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              key: const Key('anchor-date-picker-button'),
              tooltip: 'Elegir fecha',
              onPressed: _pickAnchorDate,
              icon: const Icon(Icons.calendar_today),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Fecha normalizada: ${formatCalendarDate(_anchorDate)}',
          key: const Key('anchor-normalized-value'),
        ),
      ],
    );
  }

  /// Calcula 14 días del patrón candidato sin persistirlo.
  List<ScheduledDay> _previewDays() {
    final start = normalizeToUtcDate(_anchorDate);
    return const ShiftCalculator().generateRange(
      start,
      start.add(const Duration(days: 13)),
      _buildPattern(start),
    );
  }

  /// Muestra la vista previa de 14 días del patrón que se guardaría.
  Widget _buildPreviewSection() {
    final shiftTheme = shiftThemeOf(context);
    final preview = _previewDays();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          'Vista previa · 14 días',
          key: const Key('pattern-preview'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var index = 0; index < preview.length; index++)
              _PatternPreviewDay(
                day: preview[index],
                number: index + 1,
                tokens: shiftTheme.forType(preview[index].type),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initialPattern != null;
    return Scaffold(
      key: const Key('pattern-configurator'),
      appBar: AppBar(
        title: Text(isEditing ? 'Editar jornada' : 'Configura tu jornada'),
        actions: [
          if (widget.onCancel != null)
            IconButton(
              key: const Key('cancel-edit-button'),
              tooltip: 'Cancelar',
              onPressed: _saving ? null : widget.onCancel,
              icon: const Icon(Icons.close),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Elige un patrón de jornadas',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            _buildPresetChips(),
            if (_presetKey == _presetCustom) ...[
              const SizedBox(height: 12),
              _buildCustomSection(),
            ],
            const SizedBox(height: 16),
            _buildAnchorDateSection(),
            _buildPreviewSection(),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                key: const Key('pattern-error'),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('save-pattern-button'),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Guardando…' : 'Guardar jornada'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PatternPreviewDay extends StatelessWidget {
  const _PatternPreviewDay({
    required this.day,
    required this.number,
    required this.tokens,
  });

  final ScheduledDay day;
  final int number;
  final ShiftDayTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Chip(
      key: Key('pattern-preview-day-$number'),
      avatar: CircleAvatar(
        backgroundColor: tokens.background,
        foregroundColor: tokens.foreground,
        child: Icon(tokens.icon, size: 16),
      ),
      label: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            formatCalendarDate(day.date),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Text(tokens.label, key: Key('pattern-preview-type-$number')),
        ],
      ),
    );
  }
}
