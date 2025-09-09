import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'detalle_cliente_screen.dart';

class ListadoClientesScreen extends StatelessWidget {
  const ListadoClientesScreen({super.key});

  final List<String> rutas = const [
    'Norte',
    'Sur',
    'Centro',
    'Oriente',
    'Occidente',
  ];

  Future<bool> _verificarMora(String clienteId) async {
    final pagosRef = FirebaseFirestore.instance
        .collection('prestamos')
        .doc(clienteId)
        .collection('pagos');

    final pagosSnapshot = await pagosRef.get();
    final now = DateTime.now();

    for (var pago in pagosSnapshot.docs) {
      final pagoData = pago.data();
      final estado = pagoData['estado'] ?? 'pendiente';
      final fechaVencimiento =
      (pagoData['fechaVencimiento'] as Timestamp?)?.toDate();

      if (estado == "pendiente" &&
          fechaVencimiento != null &&
          fechaVencimiento.isBefore(now.subtract(const Duration(days: 1)))) {
        return true; // 🔴 Tiene mora
      }
    }

    return false; // ✅ Está al día
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Clientes por Ruta'),
        backgroundColor: Colors.grey[900],
        foregroundColor: Colors.white,
        elevation: 4,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('prestamos').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text(
                'No hay clientes registrados.',
                style: TextStyle(color: Colors.white70),
              ),
            );
          }

          final prestamos = snapshot.data!.docs;

          // 🔹 Agrupar clientes por ruta
          final Map<String, List<Map<String, dynamic>>> clientesPorRuta = {
            for (var ruta in rutas) ruta: [],
          };

          for (var doc in prestamos) {
            final data = doc.data() as Map<String, dynamic>;
            final ruta = data['ruta'] ?? 'Sin Ruta';
            final telefono = data['telefonoCliente'] ?? 'SinTelefono';
            final nombre = data['nombreCliente'] ?? 'Sin nombre';

            final fechaVencimiento = data['fechaVencimiento'] != null
                ? (data['fechaVencimiento'] as Timestamp).toDate()
                : null;

            if (!clientesPorRuta.containsKey(ruta)) {
              clientesPorRuta[ruta] = [];
            }

            clientesPorRuta[ruta]!.add({
              'nombre': nombre,
              'telefono': telefono,
              'docId': doc.id,
              'data': data,
              'fechaVencimiento': fechaVencimiento,
            });
          }

          return ListView(
            padding: const EdgeInsets.all(12),
            children: rutas.map((ruta) {
              final clientesRuta = clientesPorRuta[ruta];

              if (clientesRuta == null || clientesRuta.isEmpty) {
                return const SizedBox();
              }

              // ✅ Ordenamos por fecha de vencimiento
              clientesRuta.sort((a, b) {
                final fechaA = a['fechaVencimiento'] ?? DateTime(2100);
                final fechaB = b['fechaVencimiento'] ?? DateTime(2100);
                return fechaA.compareTo(fechaB);
              });

              return Theme(
                data:
                Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  title: Text(
                    '📍 Ruta: $ruta',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  backgroundColor: Colors.grey[850],
                  collapsedBackgroundColor: Colors.grey[900],
                  iconColor: Colors.white,
                  collapsedIconColor: Colors.white,
                  children: clientesRuta.map((cliente) {
                    final nombre = cliente['nombre'];
                    final telefono = cliente['telefono'];
                    final fechaVencimiento = cliente['fechaVencimiento'];

                    return FutureBuilder<bool>(
                      future: _verificarMora(cliente['docId']),
                      builder: (context, snapshotMora) {
                        final enMora = snapshotMora.data ?? false;

                        return Card(
                          color: Colors.grey[850],
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                              color: enMora
                                  ? Colors.red
                                  : Colors.green, // 🔴 mora, ✅ al día
                              width: 2,
                            ),
                          ),
                          margin: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          child: ListTile(
                            leading: Icon(
                              Icons.person,
                              color: enMora
                                  ? Colors.redAccent
                                  : Colors.greenAccent,
                            ),
                            title: Text(
                              nombre,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  telefono,
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 12),
                                ),
                                if (fechaVencimiento != null)
                                  Text(
                                    'Vence: ${fechaVencimiento.day}/${fechaVencimiento.month}/${fechaVencimiento.year}',
                                    style: TextStyle(
                                      color: enMora
                                          ? Colors.redAccent
                                          : Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios,
                              color: Colors.white,
                              size: 16,
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => DetalleClienteScreen(
                                    prestamo: cliente['data'],
                                    prestamoId: cliente['docId'],
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    );
                  }).toList(),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
