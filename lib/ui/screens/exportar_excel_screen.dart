import 'dart:io';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:open_filex/open_filex.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
FlutterLocalNotificationsPlugin();

class ExportarExcelScreen extends StatefulWidget {
  const ExportarExcelScreen({super.key});

  @override
  State<ExportarExcelScreen> createState() => _ExportarExcelScreenState();
}

class _ExportarExcelScreenState extends State<ExportarExcelScreen> {
  bool _exportando = false;
  String _mensaje = "";

  Future<void> _exportarDatos() async {
    setState(() {
      _exportando = true;
      _mensaje = "Exportando datos...";
    });

    try {
      if (!(await Permission.storage.request().isGranted)) {
        setState(() {
          _mensaje = "❌ Permiso de almacenamiento denegado.";
          _exportando = false;
        });
        return;
      }

      final snapshot =
      await FirebaseFirestore.instance.collection('prestamos').get();

      if (snapshot.docs.isEmpty) {
        setState(() {
          _mensaje = "No hay préstamos para exportar.";
          _exportando = false;
        });
        return;
      }

      var excel = Excel.createExcel();
      Sheet sheet = excel['Préstamos'];

      final encabezados = [
        'Nombre Cliente',
        'Prestamista',
        'Dirección',
        'Ruta',
        'Monto',
        'Interés (%)',
        'Cuotas',
        'Total a Pagar',
        'Valor Cuota',
        'Fecha Registro',
        'Latitud',
        'Longitud',
      ];
      sheet.appendRow(encabezados);

      for (var doc in snapshot.docs) {
        final data = doc.data();

        final row = [
          data['nombreCliente'] ?? '',
          data['nombrePrestamista'] ?? '',
          data['direccion'] ?? '',
          data['ruta'] ?? '',
          data['monto']?.toString() ?? '',
          data['porcentajeInteres']?.toString() ?? '',
          data['cuotas']?.toString() ?? '',
          data['totalAPagar']?.toString() ?? '',
          data['valorCuota']?.toString() ?? '',
          data['fechaRegistro'] != null
              ? DateFormat('yyyy-MM-dd – kk:mm').format(
            (data['fechaRegistro'] as Timestamp).toDate(),
          )
              : '',
          data['latitud']?.toString() ?? '',
          data['longitud']?.toString() ?? '',
        ];

        sheet.appendRow(row);
      }

      final List<int>? bytes = excel.encode();
      if (bytes == null) throw Exception("Error al generar Excel.");

      final directory = await getExternalStorageDirectory();
      final path = "${directory!.path}/prestamos_exportados.xlsx";
      final file = File(path);
      await file.writeAsBytes(bytes);

      // 🔔 Notificación que al tocar abre el archivo
      await flutterLocalNotificationsPlugin.show(
        0,
        'Excel generado correctamente',
        'Toca para abrir el archivo',
        NotificationDetails(
          android: AndroidNotificationDetails(
            'export_excel_channel',
            'Exportaciones Excel',
            channelDescription: 'Canal para exportación de archivos Excel',
            importance: Importance.max,
            priority: Priority.high,
          ),
        ),
        payload: path,
      );

      flutterLocalNotificationsPlugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (details) {
          final payload = details.payload;
          if (payload != null) {
            OpenFilex.open(payload);
          }
        },
      );

      setState(() {
        _mensaje = "✅ Archivo guardado en: $path";
        _exportando = false;
      });
    } catch (e) {
      setState(() {
        _mensaje = "❌ Error: $e";
        _exportando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("Exportar Préstamos a Excel"),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
              ),
              icon: const Icon(Icons.file_download),
              label: const Text("Exportar a Excel"),
              onPressed: _exportando ? null : _exportarDatos,
            ),
            const SizedBox(height: 20),
            if (_mensaje.isNotEmpty)
              Text(
                _mensaje,
                style: TextStyle(
                  color: _mensaje.startsWith("✅")
                      ? Colors.green
                      : Colors.redAccent,
                ),
              ),
            if (_exportando)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: CircularProgressIndicator(color: Colors.white),
              ),
          ],
        ),
      ),
    );
  }
}
