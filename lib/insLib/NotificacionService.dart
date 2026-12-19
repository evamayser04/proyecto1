import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:proyecto1/Views/PagoConfirmadoView.dart';

class NotificacionService {
  static bool _iniciado = false;
  static final navegador = GlobalKey<NavigatorState>();
  static final avisosEnApp = GlobalKey<ScaffoldMessengerState>();
  static bool _appLista = false;
  static RemoteMessage? _pendiente;

  static void marcarAppLista() {
    _appLista = true;
    _abrirPendiente();
  }

  static void marcarAppNoLista() {
    _appLista = false;
  }

  static void _recibirPulsacion(RemoteMessage mensaje) {
    if (mensaje.data['tipo'] != 'pago_confirmado' ||
        mensaje.data['pagoId'] is! String ||
        (mensaje.data['pagoId'] as String).isEmpty) {
      return;
    }
    _pendiente = mensaje;
    _abrirPendiente();
  }

  static void _abrirPendiente() {
    final estado = navegador.currentState;
    final mensaje = _pendiente;
    if (!_appLista ||
        estado == null ||
        mensaje == null ||
        FirebaseAuth.instance.currentUser == null) {
      return;
    }
    _pendiente = null;
    estado.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PagoConfirmadoView(pagoId: mensaje.data['pagoId'] as String),
      ),
    );
  }

  static Future<void> iniciar() async {
    if (_iniciado) return;
    _iniciado = true;

    final messaging = FirebaseMessaging.instance;

    if (kIsWeb) {
      final id = Uri.base.queryParameters['pagoId'];
      if (id != null && id.isNotEmpty) {
        _pendiente = RemoteMessage(data: {'tipo': 'pago_confirmado', 'pagoId': id});
      }
    }

    FirebaseAuth.instance.authStateChanges().listen((usuario) {
      if (usuario != null) {
        if (kIsWeb) {
          unawaited(_actualizarWebAutorizada());
        } else {
          unawaited(_registrarDispositivo(usuario.uid));
        }
      }
    });

    messaging.onTokenRefresh.listen((token) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        unawaited(_guardarToken(uid, token));
      }
    });

    FirebaseMessaging.onMessage.listen((mensaje) {
      debugPrint('Notificación recibida');
      debugPrint('Título: ${mensaje.notification?.title}');
      if (mensaje.data['tipo'] == 'pago_confirmado' &&
          mensaje.data['pagoId'] is String) {
        avisosEnApp.currentState?.showSnackBar(
          SnackBar(
            content: Text(mensaje.notification?.title ?? 'Pago confirmado'),
            action: SnackBarAction(
              label: 'Ver pago',
              onPressed: () => _recibirPulsacion(mensaje),
            ),
          ),
        );
      } else if (kIsWeb && mensaje.notification != null) {
        final notificacion = mensaje.notification!;
        final contenido = [
          if (notificacion.title?.isNotEmpty ?? false) notificacion.title!,
          if (notificacion.body?.isNotEmpty ?? false) notificacion.body!,
        ].join(' · ');
        if (contenido.isNotEmpty) {
          avisosEnApp.currentState?.showSnackBar(
            SnackBar(content: Text(contenido)),
          );
        }
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen(_recibirPulsacion);
    try {
      final inicial = await messaging.getInitialMessage();
      if (inicial != null) _recibirPulsacion(inicial);
    } catch (error) {
      debugPrint('No se pudo leer la notificación inicial: $error');
    }
  }

  static Future<void> _actualizarWebAutorizada() async {
    try {
      final permisos = await FirebaseMessaging.instance.getNotificationSettings();
      if (permisos.authorizationStatus == AuthorizationStatus.authorized) {
        await activarWeb();
      }
    } catch (error) {
      debugPrint('No se pudo actualizar FCM web: $error');
    }
  }

  static Future<bool> activarWeb() async {
    const vapid = String.fromEnvironment('FCM_VAPID_KEY');
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (!kIsWeb || vapid.isEmpty || uid == null) return false;
    try {
      final permisos = await FirebaseMessaging.instance.requestPermission();
      if (permisos.authorizationStatus != AuthorizationStatus.authorized) return false;
      final opciones = Firebase.app().options;
      final config = {
        'apiKey': opciones.apiKey,
        'appId': opciones.appId,
        'projectId': opciones.projectId,
        'messagingSenderId': opciones.messagingSenderId,
      };
      final worker = Uri(
        path: 'fcm/firebase-messaging-sw.js',
        queryParameters: {'config': jsonEncode(config)},
      ).toString();
      final token = await FirebaseMessaging.instance.getToken(
        vapidKey: vapid,
        serviceWorkerScriptPath: worker,
      );
      if (token == null) return false;
      await _guardarToken(uid, token);
      return true;
    } catch (error) {
      debugPrint('No se pudo registrar FCM web: $error');
      return false;
    }
  }

  static Future<void> _registrarDispositivo(String uid) async {
    try {
      final messaging = FirebaseMessaging.instance;
      final permisos = await messaging.requestPermission();

      if (permisos.authorizationStatus != AuthorizationStatus.authorized) {
        return;
      }

      final token = await messaging.getToken();
      if (token != null) {
        await _guardarToken(uid, token);
      }
    } catch (error) {
      debugPrint('No se pudo registrar FCM: $error');
    }
  }

  static Future<void> _guardarToken(String uid, String token) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) return;

    try {
      await FirebaseFirestore.instance.collection('Perfiles').doc(uid).set({
        'fcmToken': token,
      }, SetOptions(merge: true));

      debugPrint('Token FCM guardado en el perfil');
    } catch (error) {
      debugPrint('No se pudo guardar el token FCM: $error');
    }
  }
}
