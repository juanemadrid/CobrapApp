import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class HistorialMensualWidget extends StatelessWidget {
  const HistorialMensualWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('historial_mensual')
          .orderBy(FieldPath.documentId, descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data!.docs;

        if (docs.isEmpty) {
          return const Text(
            "No hay historial mensual disponible.",
            style: TextStyle(color: Colors.white),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Historial Mensual",
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final data = docs[index].data() as Map<String, dynamic>;
                final mes = docs[index].id; // formato YYYY-MM
                final ganancia = data['ganancia'] ?? 0;
                final recaudo = data['recaudo'] ?? 0;

                // Formato del mes bonito
                final fechaMes = DateFormat('MMMM yyyy', 'es')
                    .format(DateTime.parse('$mes-01'));

                return ListTile(
                  title: Text(
                    fechaMes,
                    style: const TextStyle(color: Colors.white),
                  ),
                  subtitle: Text(
                    "Ganancia: \$${ganancia.toStringAsFixed(2)}\n"
                        "Recaudo: \$${recaudo.toStringAsFixed(2)}",
                    style: const TextStyle(color: Colors.white70),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
