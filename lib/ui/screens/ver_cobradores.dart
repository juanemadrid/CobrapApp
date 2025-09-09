import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'detalle_cobrador.dart';

class VerCobradores extends StatelessWidget {
  const VerCobradores({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Cobradores por Ruta'),
        backgroundColor: Colors.grey[900],
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('usuarios')
            .where('rol', isEqualTo: 'cobrador')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Error: ${snapshot.error}',
                style: const TextStyle(color: Colors.red),
              ),
            );
          }

          final docs = snapshot.data?.docs ?? [];

          // Agrupar cobradores por ruta
          final Map<String, List<Map<String, dynamic>>> agrupadoPorRuta = {};
          for (var doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            data['uid'] = doc.id; // ✅ Agrega UID al objeto cobrador
            final ruta = data['ruta'] ?? 'Sin ruta';
            agrupadoPorRuta[ruta] = [...(agrupadoPorRuta[ruta] ?? []), data];
          }

          return ListView(
            children: agrupadoPorRuta.entries.map((entry) {
              final ruta = entry.key;
              final cobradores = entry.value;

              return ExpansionTile(
                collapsedIconColor: Colors.white,
                iconColor: Colors.white,
                title: Text(
                  ruta,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                children: cobradores.map((cobrador) {
                  return ListTile(
                    tileColor: Colors.grey[850],
                    title: Text(
                      cobrador['nombre'] ?? '',
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      cobrador['correo'] ?? '',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DetalleCobrador(
                            cobrador: cobrador,
                            uid: cobrador['uid'], // ✅ Enviar UID necesario
                          ),
                        ),
                      );
                    },
                  );
                }).toList(),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
