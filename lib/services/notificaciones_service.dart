import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';

class NotificacionesService {
  // Singleton
  static final NotificacionesService _instance = NotificacionesService._internal();
  factory NotificacionesService() => _instance;
  NotificacionesService._internal();

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
  FlutterLocalNotificationsPlugin();

  // Canal por defecto
  static const String canalIdDefault = 'canal_general';
  static const String canalNombreDefault = 'Notificaciones Generales';
  static const String canalDescripcionDefault = 'Canal para notificaciones de alerta de mora';

  // Inicialización principal
  Future<void> initNotifications() async {
    // Solicitar permisos (iOS / Android 13+)
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    print("🔔 Permisos de notificación: ${settings.authorizationStatus}");

    // Inicializar plugin local
    const AndroidInitializationSettings androidInitSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initSettings =
    InitializationSettings(android: androidInitSettings);
    await _flutterLocalNotificationsPlugin.initialize(initSettings);

    // Crear canal Android (solo Android)
    if (Platform.isAndroid) {
      final AndroidNotificationChannel channel = AndroidNotificationChannel(
        canalIdDefault,
        canalNombreDefault,
        description: canalDescripcionDefault,
        importance: Importance.high,
      );
      await _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
    }

    // Registrar handler en background
    FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

    // Notificaciones en primer plano
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (message.notification != null) {
        _mostrarNotificacionLocal(
          titulo: message.notification!.title ?? "Alerta",
          cuerpo: message.notification!.body ?? "Tienes una notificación",
        );
      }
    });

    // Cuando la app se abre desde una notificación
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print("🚀 App abierta desde notificación: ${message.notification?.title}");
    });

    // Si la app estaba cerrada y se abrió desde notificación
    RemoteMessage? initialMessage = await _firebaseMessaging.getInitialMessage();
    if (initialMessage != null) {
      print("📲 App abierta desde notificación en app cerrada");
    }

    // Guardar token FCM en Firestore
    String? token = await _firebaseMessaging.getToken();
    if (token != null) await _registrarTokenFCM(token);

    // Escuchar cambios de token
    _firebaseMessaging.onTokenRefresh.listen((newToken) async {
      print("🔁 Token FCM actualizado: $newToken");
      if (newToken != null) await _registrarTokenFCM(newToken);
    });

    // Escuchar clientes en mora (solo en primer plano)
    _escucharClientesEnMora();
  }

  // Mostrar notificación local
  Future<void> _mostrarNotificacionLocal({
    required String titulo,
    required String cuerpo,
    String canalId = canalIdDefault,
    String nombreCanal = canalNombreDefault,
    String descripcion = canalDescripcionDefault,
  }) async {
    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      canalId,
      nombreCanal,
      channelDescription: descripcion,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
    );

    final NotificationDetails notiDetails = NotificationDetails(android: androidDetails);

    await _flutterLocalNotificationsPlugin.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      titulo,
      cuerpo,
      notiDetails,
    );
  }

  // Guardar token FCM en Firestore
  Future<void> _registrarTokenFCM(String token) async {
    final db = FirebaseFirestore.instance;
    try {
      await db.collection('destinatarios_notif').doc(token).set({
        'token': token,
        'plataforma': Platform.isAndroid ? 'android' : 'ios',
        'creadoEn': FieldValue.serverTimestamp(),
        'activo': true,
      }, SetOptions(merge: true));
      print("✅ Token FCM registrado en Firestore.");
    } catch (e) {
      print("❌ Error registrando token FCM en Firestore: $e");
    }
  }

  // Escuchar clientes en mora (foreground)
  void _escucharClientesEnMora() {
    FirebaseFirestore.instance
        .collection('clientes')
        .where('enMora', isEqualTo: true)
        .snapshots()
        .listen((snapshot) {
      for (var doc in snapshot.docs) {
        final cliente = doc.data();
        final nombre = cliente['nombre'] ?? 'Cliente';
        final diasMora = cliente['diasMora'] ?? 0;

        _mostrarNotificacionLocal(
          titulo: "Cliente en Mora",
          cuerpo: "$nombre tiene $diasMora días en mora",
        );
      }
    });
  }
}

// Handler top-level para background/cerrada
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(); // Asegurar inicialización de Firebase

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
  FlutterLocalNotificationsPlugin();

  // Inicialización mínima
  const AndroidInitializationSettings androidInitSettings =
  AndroidInitializationSettings('@mipmap/ic_launcher');
  const InitializationSettings initSettings =
  InitializationSettings(android: androidInitSettings);
  await flutterLocalNotificationsPlugin.initialize(initSettings);

  if (message.notification != null) {
    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      NotificacionesService.canalIdDefault,
      NotificacionesService.canalNombreDefault,
      channelDescription: NotificacionesService.canalDescripcionDefault,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
    );

    final NotificationDetails notiDetails = NotificationDetails(android: androidDetails);

    await flutterLocalNotificationsPlugin.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      message.notification!.title ?? "Alerta",
      message.notification!.body ?? "Tienes una notificación",
      notiDetails,
    );
  }
}
