import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int morningId = 1001;
  static const int checkInId = 1002;
  static const int nightId = 1003;

  Future<void> initialize() async {
    tz.initializeTimeZones();

    final localTimezone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(localTimezone.identifier));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    await _plugin.initialize(settings: settings);
  }

  Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    if (android != null) {
      final notificationPermission =
          await android.requestNotificationsPermission();

      var exactPermission = await android.canScheduleExactNotifications();

      if (exactPermission != true) {
        await android.requestExactAlarmsPermission();
        exactPermission = await android.canScheduleExactNotifications();
      }

      return (notificationPermission ?? true) && (exactPermission ?? true);
    }

    final ios = await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );

    return ios ?? false;
  }

  Future<void> scheduleMorning({
    int hour = 5,
    int minute = 0,
  }) {
    return _schedule(
      id: morningId,
      title: 'Good Morning with Kalma',
      body: 'A new day, a fresh start. Take a moment for yourself.',
      hour: hour,
      minute: minute,
    );
  }

  Future<void> scheduleCheckIn({
    int hour = 14,
    int minute = 0,
  }) {
    return _schedule(
      id: checkInId,
      title: 'A Gentle Mood Check-in',
      body: 'Pause for a moment. How are you feeling right now?',
      hour: hour,
      minute: minute,
    );
  }

  Future<void> scheduleNight({
    int hour = 18,
    int minute = 0,
  }) {
    return _schedule(
      id: nightId,
      title: 'Good Night with Kalma',
      body: 'Whatever today held, you deserve a little rest.',
      hour: hour,
      minute: minute,
    );
  }

  Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    final now = tz.TZDateTime.now(tz.local);

    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (!scheduledDate.isAfter(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'kalma_daily_reminders',
          'Kalma Daily Reminders',
          channelDescription: 'Gentle daily reminders from Kalma',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelMorning() => _plugin.cancel(id: morningId);

  Future<void> cancelCheckIn() => _plugin.cancel(id: checkInId);

  Future<void> cancelNight() => _plugin.cancel(id: nightId);

  Future<void> cancelAll() => _plugin.cancelAll();
}
