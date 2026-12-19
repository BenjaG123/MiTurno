import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'notification_scheduler.dart';

/// Planificador real de notificaciones locales basado en
/// `flutter_local_notifications`.
///
/// ## Zona horaria y cambio de hora (DST)
///
/// Los avisos de [PlannedNotification.scheduledAt] representan una hora local
/// de pared (por ejemplo, las 20:00 del día de víspera). Para programarlos de
/// forma segura se convierte esa hora local a su instante UTC con
/// `scheduledAt.toUtc()` y se construye un `TZDateTime` anclado explícitamente
/// a `tz.UTC`; nunca se usa `tz.local`. Así el instante programado no depende
/// de la base de zonas horarias del dispositivo ni de que `tz.local` esté
/// configurado, y un cambio de hora (DST) no desplaza el aviso una hora.
///
/// La base de datos de zonas horarias se inicializa una sola vez mediante
/// `tz_data.initializeTimeZones()`.
///
/// ## Plataformas
///
/// La aplicación soporta Android e iOS. En Android se crea el canal
/// `shift_reminders` al inicializar; en iOS se registra el delegado en
/// `AppDelegate.swift`. En web u otras plataformas el planificador no toca el
/// plugin nativo y los permisos se informan como denegados.
class LocalNotificationScheduler implements NotificationScheduler {
  /// Crea el planificador con el plugin indicado o uno nuevo por defecto.
  LocalNotificationScheduler({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// Identificador del canal de notificaciones de Android.
  static const String channelId = 'shift_reminders';

  /// Nombre visible del canal de notificaciones de Android.
  static const String channelName = 'Recordatorios de turno';

  /// Descripción visible del canal de notificaciones de Android.
  static const String channelDescription =
      'Avisos de víspera de trabajo e inicio de descanso';

  static const AndroidNotificationDetails _androidNotificationDetails =
      AndroidNotificationDetails(
    channelId,
    channelName,
    channelDescription: channelDescription,
    importance: Importance.high,
    priority: Priority.high,
  );

  static const DarwinNotificationDetails _darwinNotificationDetails =
      DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );

  static const NotificationDetails _notificationDetails = NotificationDetails(
    android: _androidNotificationDetails,
    iOS: _darwinNotificationDetails,
  );

  final FlutterLocalNotificationsPlugin _plugin;

  bool _initialized = false;
  Future<void>? _initializing;
  bool _timeZonesInitialized = false;
  int? _scheduledCount;
  String? _lastError;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  String get _platformName => kIsWeb ? 'web' : defaultTargetPlatform.name;

  @override
  Future<void> initialize() {
    if (_initialized) {
      return Future<void>.value();
    }
    final inFlight = _initializing;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _initializeInternal();
    _initializing = future;
    return future.whenComplete(() {
      if (identical(_initializing, future)) {
        _initializing = null;
      }
    });
  }

  Future<void> _initializeInternal() async {
    try {
      if (!_timeZonesInitialized) {
        tz_data.initializeTimeZones();
        _timeZonesInitialized = true;
      }
      if (_isAndroid || _isIOS) {
        const settings = InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        );
        await _plugin.initialize(settings: settings);
        if (_isAndroid) {
          final android = _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
          await android?.createNotificationChannel(
            const AndroidNotificationChannel(
              channelId,
              channelName,
              description: channelDescription,
              importance: Importance.high,
            ),
          );
        }
      }
      _initialized = true;
      _lastError = null;
    } catch (error) {
      _lastError = error.toString();
      rethrow;
    }
  }

  @override
  Future<NotificationPermissionStatus> checkPermission() async {
    try {
      final NotificationPermissionStatus status;
      if (_isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        if (android == null) {
          status = NotificationPermissionStatus.denied;
        } else {
          final bool? enabled = await android.areNotificationsEnabled();
          status = enabled == true
              ? NotificationPermissionStatus.granted
              : NotificationPermissionStatus.denied;
        }
      } else if (_isIOS) {
        final ios = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        if (ios == null) {
          status = NotificationPermissionStatus.denied;
        } else {
          final options = await ios.checkPermissions();
          status = options?.isEnabled == true
              ? NotificationPermissionStatus.granted
              : NotificationPermissionStatus.denied;
        }
      } else {
        status = NotificationPermissionStatus.denied;
      }
      return status;
    } catch (error) {
      _lastError = error.toString();
      rethrow;
    }
  }

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    try {
      final NotificationPermissionStatus status;
      if (_isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        if (android == null) {
          status = NotificationPermissionStatus.denied;
        } else {
          final bool? result = await android.requestNotificationsPermission();
          status = result == true
              ? NotificationPermissionStatus.granted
              : NotificationPermissionStatus.denied;
        }
      } else if (_isIOS) {
        final ios = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        if (ios == null) {
          status = NotificationPermissionStatus.denied;
        } else {
          final bool? result = await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
          status = result == true
              ? NotificationPermissionStatus.granted
              : NotificationPermissionStatus.denied;
        }
      } else {
        status = NotificationPermissionStatus.denied;
      }
      return status;
    } catch (error) {
      _lastError = error.toString();
      rethrow;
    }
  }

  @override
  Future<void> cancelAll() async {
    try {
      await _plugin.cancelAll();
      _scheduledCount = 0;
      _lastError = null;
    } catch (error) {
      _lastError = error.toString();
      rethrow;
    }
  }

  @override
  Future<void> scheduleAll(List<PlannedNotification> notifications) async {
    final now = DateTime.now();
    final pending = notifications
        .where((notification) => notification.scheduledAt.isAfter(now))
        .toList()
      ..sort((a, b) {
        final byDate = a.scheduledAt.compareTo(b.scheduledAt);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });

    var scheduled = 0;
    try {
      for (final notification in pending) {
        final scheduledDate = tz.TZDateTime.from(
          notification.scheduledAt.toUtc(),
          tz.UTC,
        );
        await _plugin.zonedSchedule(
          id: notification.id,
          title: notification.title,
          body: notification.body,
          scheduledDate: scheduledDate,
          notificationDetails: _notificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: notification.payload,
        );
        scheduled++;
      }
      _scheduledCount = scheduled;
      _lastError = null;
    } catch (error) {
      _scheduledCount = scheduled;
      _lastError = error.toString();
      rethrow;
    }
  }

  @override
  Future<NotificationSchedulerDiagnostics> diagnostics() async {
    NotificationPermissionStatus permission;
    try {
      permission = await checkPermission();
    } catch (_) {
      permission = NotificationPermissionStatus.denied;
    }
    return NotificationSchedulerDiagnostics(
      initialized: _initialized,
      permission: permission,
      scheduledCount: _scheduledCount,
      platform: _platformName,
      lastError: _lastError,
    );
  }
}
