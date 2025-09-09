import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class AlertasMoraScreen extends StatefulWidget {
  const AlertasMoraScreen({super.key});

  @override
  State<AlertasMoraScreen> createState() => _AlertasMoraScreenState();
}

class _AlertasMoraScreenState extends State<AlertasMoraScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212), // Fondo oscuro elegante
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F1F1F),
        title: const Text(
          '🚨 Alertas de Mora',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        centerTitle: true,
        elevation: 2,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(14)),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('prestamos').snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.redAccent),
            );
          }

          final prestamos = snapshot.data!.docs;
          List<Map<String, dynamic>> clientesEnMora = [];

          for (var prestamo in prestamos) {
            final data = prestamo.data() as Map<String, dynamic>;
            final clienteId = prestamo.id;
            final nombre = data['nombreCliente'] ?? 'Sin nombre';
            final direccion = data['direccion'] ?? 'No disponible';
            final telefono = data['telefono']?.toString() ?? '';
            final pagosRef = FirebaseFirestore.instance
                .collection('prestamos')
                .doc(clienteId)
                .collection('pagos');

            clientesEnMora.add({
              'id': clienteId,
              'nombre': nombre,
              'direccion': direccion,
              'telefono': telefono,
              'pagosRef': pagosRef,
            });
          }

          if (clientesEnMora.isEmpty) {
            return const Center(
              child: Text(
                '✅ No hay clientes en mora.',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
            );
          }

          return FutureBuilder<List<Map<String, dynamic>>>(
            future: Future.wait(clientesEnMora.map((p) async {
              final pagosSnapshot =
              await (p['pagosRef'] as CollectionReference).get();
              final now = DateTime.now();
              int diasMora = 0;
              DateTime? fechaMasAntigua;

              for (var pago in pagosSnapshot.docs) {
                final pagoData = pago.data() as Map<String, dynamic>;
                final estado = pagoData['estado'] ?? 'pendiente';
                final fechaVencimiento =
                (pagoData['fechaVencimiento'] as Timestamp?)?.toDate();

                // Solo marcar mora si tiene 1 día o más de atraso
                if (estado == "pendiente" &&
                    fechaVencimiento != null &&
                    fechaVencimiento.isBefore(now.subtract(const Duration(days: 1)))) {
                  if (fechaMasAntigua == null ||
                      fechaVencimiento.isBefore(fechaMasAntigua)) {
                    fechaMasAntigua = fechaVencimiento;
                  }
                }
              }

              if (fechaMasAntigua != null) {
                diasMora = now.difference(fechaMasAntigua).inDays;
              }

              return {
                ...p,
                'diasMora': diasMora,
                'mesesMora': (diasMora / 30).floor(),
              };
            }).toList()),
            builder: (context, snapshotMora) {
              if (!snapshotMora.hasData) return const SizedBox.shrink();

              final clientesFiltrados = snapshotMora.data!
                  .where((c) => c['diasMora'] >= 1)
                  .toList();

              clientesFiltrados.sort(
                      (a, b) => (b['diasMora'] as int).compareTo(a['diasMora'] as int));

              if (clientesFiltrados.isEmpty) {
                return const Center(
                  child: Text(
                    '✅ No hay clientes en mora.',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 2),
                itemCount: clientesFiltrados.length,
                itemBuilder: (context, index) {
                  final cliente = clientesFiltrados[index];
                  final dias = cliente['diasMora'];
                  final meses = cliente['mesesMora'];

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF1E1E1E), Color(0xFF262626)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.4),
                            offset: const Offset(0, 1.5),
                            blurRadius: 3,
                          )
                        ],
                      ),
                      child: ListTile(
                        contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        leading: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.red[700],
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.warning_amber_rounded,
                              color: Colors.white, size: 16),
                        ),
                        title: Text(
                          cliente['nombre'],
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 1),
                            Text(
                              cliente['direccion'],
                              style: TextStyle(
                                  color: Colors.white70.withOpacity(0.9),
                                  fontSize: 9),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              "⏳ Mora: $dias días (${meses} meses aprox.)",
                              style: const TextStyle(
                                  color: Colors.yellowAccent,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 10),
                            ),
                          ],
                        ),
                        trailing: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red[700],
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                          ),
                          child: const Icon(Icons.send, color: Colors.white, size: 16),
                          onPressed: () async {
                            final telefono = cliente['telefono'];
                            if (telefono.isNotEmpty) {
                              final mensaje =
                                  "¡Hola ${cliente['nombre']}! 😊 Tienes $dias días de atraso ⏳ (${meses} meses aprox.). Por favor ponte al día 🙏";
                              final url = Uri.parse(
                                  "https://wa.me/$telefono?text=${Uri.encodeComponent(mensaje)}");
                              if (await canLaunchUrl(url)) {
                                await launchUrl(url,
                                    mode: LaunchMode.externalApplication);
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        "⚠️ No se pudo abrir WhatsApp"),
                                  ),
                                );
                              }
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                      "⚠️ Este cliente no tiene teléfono registrado"),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
