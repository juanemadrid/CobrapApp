import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class HistorialMensualScreen extends StatelessWidget {
  const HistorialMensualScreen({super.key});

  String _formatCurrency(num value) {
    final f = NumberFormat.currency(locale: 'es_CO', symbol: '\$');
    return f.format(value);
  }

  String _formatMes(String mesClave) {
    // mesClave esperado: "yyyy-MM"
    try {
      final dt = DateTime.parse('$mesClave-01');
      return DateFormat.yMMMM('es').format(dt); // e.g. "agosto de 2025"
    } catch (_) {
      return mesClave;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Historial Mensual'),
        backgroundColor: Colors.black,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('historial_mensual')
            .orderBy('fecha', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return const Center(
              child: Text('No hay historial disponible.', style: TextStyle(color: Colors.white70)),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final mes = (data['mes'] ?? '').toString();
              final recaudado = (data['totalRecaudado'] ?? 0).toDouble();
              final ganancia = (data['ganancia'] ?? 0).toDouble();
              final fechaTs = data['fecha'] as Timestamp?;
              final fechaStr = fechaTs != null ? DateFormat('dd/MM/yyyy – HH:mm').format(fechaTs.toDate()) : '';

              return Card(
                color: Colors.grey[900],
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                margin: const EdgeInsets.symmetric(vertical: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_formatMes(mes), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text('Recaudado: ${_formatCurrency(recaudado)}', style: const TextStyle(color: Colors.greenAccent)),
                      Text('Ganancia: ${_formatCurrency(ganancia)}', style: const TextStyle(color: Colors.lightBlueAccent)),
                      if (fechaStr.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('Guardado: $fechaStr', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
