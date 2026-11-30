import 'package:flutter_local_notifications/flutter_local_notifications.dart';

final _plugin = FlutterLocalNotificationsPlugin();

Future<void> initNotifications() async {
  const settings = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
  );
  await _plugin.initialize(settings: settings);
  final android = _plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  await android?.requestNotificationsPermission();
}

Future<void> showVerificationNotification(String reportId) async {
  const details = NotificationDetails(
    android: AndroidNotificationDetails(
      'pulih_verification',
      'Verifikasi laporan',
      channelDescription: 'Pemberitahuan saat laporan terverifikasi.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );
  await _plugin.show(
    id: reportId.hashCode,
    title: 'Laporan terverifikasi',
    body: 'Salah satu laporan Anda telah diverifikasi admin.',
    notificationDetails: details,
  );
}
