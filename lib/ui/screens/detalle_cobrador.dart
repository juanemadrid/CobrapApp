import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class DetalleCobrador extends StatelessWidget {
  final Map<String, dynamic> cobrador;
  final String uid;

  const DetalleCobrador({
    super.key,
    required this.cobrador,
    required this.uid,
  });

  Future<String?> obtenerUrlDocumento() async {
    try {
      final ref = FirebaseStorage.instance.ref().child('documentos_cobradores/$uid/documento.pdf');
      return await ref.getDownloadURL();
    } catch (e) {
      return null;
    }
  }

  Future<String?> obtenerUrlSticker() async {
    try {
      final ref = FirebaseStorage.instance.ref().child('stickers_cobradores/$uid/sticker.jpg');
      return await ref.getDownloadURL();
    } catch (e) {
      return null;
    }
  }

  void abrirUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nombre = cobrador['nombre'] ?? 'Sin nombre';
    final correo = cobrador['correo'] ?? 'Sin correo';
    final ruta = cobrador['ruta'] ?? 'Sin ruta';
    final ciudad = cobrador['ciudad'] ?? 'No registrada';
    final cedula = cobrador['cedula'] ?? 'No registrada';
    final fechaIngreso = cobrador['fechaIngreso'] ?? 'No disponible';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Detalles del Cobrador'),
        backgroundColor: Colors.grey[900],
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Text('Nombre: $nombre', style: const TextStyle(color: Colors.white, fontSize: 18)),
            const SizedBox(height: 10),
            Text('Correo: $correo', style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 10),
            Text('Ruta: $ruta', style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 10),
            Text('Ciudad: $ciudad', style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 10),
            Text('Cédula: $cedula', style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 10),
            Text('Fecha de ingreso: $fechaIngreso', style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 20),

            // Imagen del sticker
            FutureBuilder<String?>(
              future: obtenerUrlSticker(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: Colors.white));
                }

                if (snapshot.hasData) {
                  return Image.network(snapshot.data!, height: 200);
                } else {
                  return const Text('Sticker no disponible', style: TextStyle(color: Colors.white70));
                }
              },
            ),
            const SizedBox(height: 20),

            // Botón para descargar documento
            FutureBuilder<String?>(
              future: obtenerUrlDocumento(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: Colors.white));
                }

                if (snapshot.hasData) {
                  return ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                    ),
                    icon: const Icon(Icons.picture_as_pdf),
                    label: const Text('Ver documento de identidad'),
                    onPressed: () => abrirUrl(snapshot.data!),
                  );
                } else {
                  return const Text('Documento de identidad no cargado', style: TextStyle(color: Colors.white70));
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
