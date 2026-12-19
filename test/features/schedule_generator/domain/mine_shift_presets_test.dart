import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/features/schedule_generator/domain/calendar_date.dart';
import 'package:miturno/features/schedule_generator/domain/shift_calculator.dart';
import 'package:miturno/features/schedule_generator/domain/shift_day_type.dart';
import 'package:miturno/features/schedule_generator/domain/shift_pattern.dart';

const ShiftCalculator _calculator = ShiftCalculator();

const Map<String, (int work, int rest)> _presets =
    <String, (int work, int rest)>{
  '10x10': (10, 10),
  '14x14': (14, 14),
  '8x6': (8, 6),
  '4x4': (4, 4),
  '4x3': (4, 3),
};

ShiftPattern _pattern(String label) {
  final days = _presets[label]!;
  return ShiftPattern(
    id: 'preset-$label',
    name: label,
    workDays: days.$1,
    restDays: days.$2,
    anchorDate: DateTime.utc(2026, 12, 1),
  );
}

void main() {
  for (final entry in _presets.entries) {
    test('${entry.key} genera work/rest y reinicia el ciclo', () {
      final pattern = _pattern(entry.key);
      final work = entry.value.$1;
      final rest = entry.value.$2;

      expect(pattern.workDays, work);
      expect(pattern.restDays, rest);
      expect(pattern.cycleLength, work + rest);
      expect(pattern.dayTypeAt(0), ShiftDayType.work);
      expect(pattern.dayTypeAt(work - 1), ShiftDayType.work);
      expect(pattern.dayTypeAt(work), ShiftDayType.rest);
      expect(pattern.dayTypeAt(work + rest - 1), ShiftDayType.rest);

      final cycle = _calculator.generateRange(
        DateTime.utc(2026, 12, 1),
        DateTime.utc(2026, 12, work + rest),
        pattern,
      );

      expect(
        cycle.map((day) => day.type).toList(),
        <ShiftDayType>[
          ...List<ShiftDayType>.filled(work, ShiftDayType.work),
          ...List<ShiftDayType>.filled(rest, ShiftDayType.rest),
        ],
      );
      expect(
        _calculator.dayStatusFor(
          DateTime.utc(2026, 12, work + rest + 1),
          pattern,
        ),
        ShiftDayType.work,
      );
      expect(
        formatCalendarDate(cycle.last.date),
        '2026-12-${(work + rest).toString().padLeft(2, '0')}',
      );
    });
  }
}
