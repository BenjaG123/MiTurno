import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miturno/core/notifications/local_notification_scheduler.dart';
import 'package:miturno/core/notifications/notification_scheduler.dart';
import 'package:timezone/timezone.dart';

/// Captura las fechas entregadas al plugin sin invocar canales nativos.
class CapturingAndroidNotificationPlugin
    extends AndroidFlutterLocalNotificationsPlugin {
  /// Instante programado recibido en cada llamada a `zonedSchedule`.
  final List<TZDateTime> scheduledDates = <TZDateTime>[];

  @override
  Future<void> zonedSchedule({
    required int id,
    String? title,
    String? body,
    required TZDateTime scheduledDate,
    AndroidNotificationDetails? notificationDetails,
    required AndroidScheduleMode scheduleMode,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    scheduledDates.add(scheduledDate);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CapturingAndroidNotificationPlugin plugin;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    plugin = CapturingAndroidNotificationPlugin();
    FlutterLocalNotificationsPlatform.instance = plugin;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  Future<TZDateTime> scheduleAt(String localIso) async {
    final scheduler = LocalNotificationScheduler();
    await scheduler.scheduleAll(<PlannedNotification>[
      PlannedNotification(
        id: 203006191,
        title: 'Turno mañana',
        body: 'Aviso de prueba',
        scheduledAt: DateTime.parse(localIso),
      ),
    ]);
    expect(plugin.scheduledDates, hasLength(1));
    return plugin.scheduledDates.single;
  }

  test('convierte las 20:00 de Chile en verano (UTC-3) a las 23:00Z', () async {
    final scheduled = await scheduleAt('2030-01-19T20:00:00-03:00');

    expect(scheduled.location.name, 'UTC');
    expect(
      scheduled.millisecondsSinceEpoch,
      DateTime.utc(2030, 1, 19, 23, 0).millisecondsSinceEpoch,
    );
  });

  test('convierte las 20:00 de Chile en invierno (UTC-4) a las 00:00Z del día '
      'siguiente', () async {
    final scheduled = await scheduleAt('2030-06-19T20:00:00-04:00');

    expect(scheduled.location.name, 'UTC');
    expect(
      scheduled.millisecondsSinceEpoch,
      DateTime.utc(2030, 6, 20, 0, 0).millisecondsSinceEpoch,
    );
  });
}
