import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

// Pantallas
import 'ui/screens/login_screen.dart';
import 'ui/screens/admin_dashboard_screen.dart';
import 'ui/screens/registrar_cobrador.dart';
import 'ui/screens/ver_cobradores.dart';
import 'ui/screens/nuevo_prestamo.dart';
import 'ui/screens/listado_clientes.dart';
import 'ui/screens/exportar_excel_screen.dart';
import 'ui/screens/alertas_mora_screen.dart';

// Notificaciones locales
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
FlutterLocalNotificationsPlugin();

const AndroidNotificationChannel _canalGeneral = AndroidNotificationChannel(
  'canal_general',
  'Notificaciones Generales',
  description: 'Canal para notificaciones de alerta de mora',
  importance: Importance.high,
);

// Manejo de notificaciones en background / app cerrada
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  if (message.notification != null) {
    await _mostrarNotificacion(
      message.notification!.title ?? "Nueva notificación",
      message.notification!.body ?? "",
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await initializeDateFormatting('es_ES', null);
  tz.initializeTimeZones();

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // Crear canal Android
  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(_canalGeneral);

  // Inicializar notificaciones locales
  const initializationSettingsAndroid =
  AndroidInitializationSettings('@mipmap/ic_launcher');
  const initializationSettings =
  InitializationSettings(android: initializationSettingsAndroid);

  await flutterLocalNotificationsPlugin.initialize(initializationSettings);

  // Configuración de permisos y listeners
  await _setupPushNotifications();

  runApp(const MyApp());
}

// Configuración de permisos y listeners
Future<void> _setupPushNotifications() async {
  FirebaseMessaging messaging = FirebaseMessaging.instance;

  NotificationSettings settings = await messaging.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );

  print("Permisos de notificación: ${settings.authorizationStatus}");

  // Obtener token y registrar en Firestore
  String? token = await messaging.getToken();
  if (token != null) await _registrarTokenFCM(token);

  messaging.onTokenRefresh.listen((newToken) async {
    if (newToken != null) await _registrarTokenFCM(newToken);
  });

  // Notificaciones en foreground
  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    if (message.notification != null) {
      _mostrarNotificacion(
        message.notification!.title ?? "Nueva notificación",
        message.notification!.body ?? "",
      );
    }
  });

  // App abierta desde notificación
  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {});

  // App abierta desde notificación cerrada
  RemoteMessage? initialMessage = await messaging.getInitialMessage();
  if (initialMessage != null) {}
}

// Mostrar notificación local
Future<void> _mostrarNotificacion(String titulo, String cuerpo) async {
  const androidDetails = AndroidNotificationDetails(
    'canal_general',
    'Notificaciones Generales',
    importance: Importance.max,
    priority: Priority.high,
    showWhen: true,
  );

  const platformDetails = NotificationDetails(android: androidDetails);

  await flutterLocalNotificationsPlugin.show(
    DateTime.now().millisecondsSinceEpoch ~/ 1000,
    titulo,
    cuerpo,
    platformDetails,
  );
}

// Guardar token FCM en Firestore
Future<void> _registrarTokenFCM(String token) async {
  try {
    await FirebaseFirestore.instance
        .collection('destinatarios_notif')
        .doc(token)
        .set({
      'token': token,
      'plataforma': Platform.isAndroid ? 'android' : 'ios',
      'creadoEn': FieldValue.serverTimestamp(),
      'activo': true,
    }, SetOptions(merge: true));
    print("Token FCM registrado en Firestore.");
  } catch (e) {
    print("Error registrando token FCM en Firestore: $e");
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CobraPro',
      locale: const Locale('es', 'ES'),
      supportedLocales: const [Locale('es', 'ES')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.black,
        primarySwatch: Colors.red,
        fontFamily: 'Roboto',
      ),
      routes: {
        '/': (context) => const LoginScreen(),
        '/admin-dashboard': (context) => const AdminDashboardScreen(),
        '/registrar-cobrador': (context) => const RegistrarCobradorPage(),
        '/ver-cobradores': (context) => const VerCobradores(),
        '/nuevo-prestamo': (context) => const NuevoPrestamoScreen(),
        '/listado-clientes': (context) => const ListadoClientesScreen(),
        '/exportar-excel': (context) => const ExportarExcelScreen(),
        '/alertas-mora': (context) => const AlertasMoraScreen(),
      },
      initialRoute: '/',
    );
  }
}
