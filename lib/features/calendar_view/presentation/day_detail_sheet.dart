import 'package:flutter/material.dart';

import '../../schedule_generator/domain/shift_day_type.dart';
import '../../schedule_generator/domain/shift_override.dart';
import '../../schedule_generator/presentation/schedule_controller.dart';
import 'calendar_formatters.dart';

/// Muestra el detalle de [date] en una hoja inferior modal.
Future<void> showDayDetailSheet(
  BuildContext context, {
  required ScheduleController controller,
  required DateTime date,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _DayDetailSheet(
      controller: controller,
      date: date,
    ),
  );
}

class _DayDetailSheet extends StatefulWidget {
  const _DayDetailSheet({
    required this.controller,
    required this.date,
  });

  final ScheduleController controller;
  final DateTime date;

  @override
  State<_DayDetailSheet> createState() => _DayDetailSheetState();
}

class _DayDetailSheetState extends State<_DayDetailSheet> {
  static const Map<String, String> _quickNotes = <String, String>{
    'quick-note-cambio-turno': 'Cambio de turno',
    'quick-note-permiso': 'Permiso',
    'quick-note-vacaciones': 'Vacaciones',
    'quick-note-enfermedad': 'Enfermedad',
  };

  final TextEditingController _noteController = TextEditingController();

  bool _editing = false;
  bool _saving = false;
  ShiftDayType _selectedType = ShiftDayType.work;
  String? _errorMessage;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _startEdit() {
    final override = widget.controller.overrideFor(widget.date);
    final day = widget.controller.dayFor(widget.date);
    setState(() {
      _editing = true;
      _errorMessage = null;
      _selectedType = override?.type ?? day.type;
      _noteController.text = override?.note ?? '';
    });
  }

  void _cancelEdit() {
    setState(() {
      _editing = false;
      _errorMessage = null;
    });
  }

  Future<void> _saveOverride() async {
    if (_saving) {
      return;
    }
    final note = _noteController.text.trim();
    final override = ShiftOverride(
      date: widget.date,
      type: _selectedType,
      note: note.isEmpty ? null : note,
    );
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      await widget.controller.upsertOverride(override);
      if (mounted) {
        setState(() {
          _editing = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = 'No se pudo guardar la excepción: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _deleteOverride() async {
    if (_saving) {
      return;
    }
    final note = widget.controller.overrideFor(widget.date)?.note;
    if (note != null && note.trim().isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          key: const Key('confirm-delete-override-dialog'),
          title: const Text('Eliminar excepción'),
          content: const Text(
            'Esta excepción tiene una nota. ¿Quieres eliminarla de todos modos?',
          ),
          actions: [
            TextButton(
              key: const Key('cancel-delete-override-button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const Key('confirm-delete-override-button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Eliminar'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) {
        return;
      }
    }
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      await widget.controller.deleteOverride(widget.date);
      if (mounted) {
        setState(() {
          _editing = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = 'No se pudo eliminar la excepción: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Widget _buildTypeSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final type in ShiftDayType.values)
          ChoiceChip(
            key: Key('override-type-${type.name}'),
            label: Text(dayTypeLabel(type)),
            selected: _selectedType == type,
            onSelected: (_) => setState(() => _selectedType = type),
          ),
      ],
    );
  }

  /// Chips que rellenan la nota con motivos frecuentes.
  Widget _buildQuickNotes() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Notas rápidas'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in _quickNotes.entries)
              ActionChip(
                key: Key(entry.key),
                label: Text(entry.value),
                onPressed: () => setState(
                  () => _noteController.text = entry.value,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildEditing() {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Tipo de jornada'),
        const SizedBox(height: 8),
        _buildTypeSelector(),
        const SizedBox(height: 12),
        TextField(
          key: const Key('override-note-field'),
          controller: _noteController,
          decoration: const InputDecoration(
            labelText: 'Nota (opcional)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        _buildQuickNotes(),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('cancel-override-button'),
                onPressed: _saving ? null : _cancelEdit,
                child: const Text('Cancelar'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                key: const Key('save-override-button'),
                onPressed: _saving ? null : _saveOverride,
                child: Text(_saving ? 'Guardando…' : 'Guardar excepción'),
              ),
            ),
          ],
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 8),
          Text(
            _errorMessage!,
            key: const Key('override-error'),
            style: TextStyle(color: colorScheme.error),
          ),
        ],
      ],
    );
  }

  Widget _buildDetailActions(ShiftOverride? override) {
    if (override == null) {
      return FilledButton(
        key: const Key('create-override-button'),
        onPressed: _saving ? null : _startEdit,
        child: const Text('Crear excepción'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          key: const Key('edit-override-button'),
          onPressed: _saving ? null : _startEdit,
          child: const Text('Editar excepción'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('delete-override-button'),
          onPressed: _saving ? null : _deleteOverride,
          child: const Text('Eliminar excepción'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final day = widget.controller.dayFor(widget.date);
        final override = widget.controller.overrideFor(widget.date);
        final note = day.note;
        final colorScheme = Theme.of(context).colorScheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            16 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  formatLongDate(widget.date),
                  key: const Key('day-detail-title'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Estado: ${dayTypeLabel(day.type)}',
                  key: const Key('day-detail-type'),
                ),
                const SizedBox(height: 4),
                Text(
                  day.isOverride
                      ? 'Origen: Excepción manual'
                      : 'Origen: Patrón activo',
                  key: const Key('day-detail-origin'),
                ),
                if (note != null && note.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Nota: $note',
                    key: const Key('day-detail-note'),
                  ),
                ],
                if (!_editing && _errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _errorMessage!,
                    key: const Key('override-error'),
                    style: TextStyle(color: colorScheme.error),
                  ),
                ],
                const SizedBox(height: 12),
                if (_editing)
                  _buildEditing()
                else
                  _buildDetailActions(override),
              ],
            ),
          ),
        );
      },
    );
  }
}
