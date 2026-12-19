import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class NotificacionService {
  static Future<void> iniciar() async {
    final messaging = FirebaseMessaging.instance;

    final permisos = await messaging.requestPermission();

    debugPrint('Permiso FCM: ${permisos.authorizationStatus}');

    if (kDebugMode) {
      final token = await messaging.getToken();
      debugPrint('Token FCM: $token');
    }

    FirebaseMessaging.onMessage.listen((RemoteMessage mensaje) {
      debugPrint('Notificación recibida');
      debugPrint('Título: ${mensaje.notification?.title}');
      debugPrint('Texto: ${mensaje.notification?.body}');
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage mensaje) {
      debugPrint('Aplicación abierta desde una notificación');
    });
  }
}