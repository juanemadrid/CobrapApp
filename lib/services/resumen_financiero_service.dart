import 'package:cloud_firestore/cloud_firestore.dart';

class ResumenFinancieroService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Guarda el histórico mensual y reinicia los valores
  Future<void> reiniciarMes() async {
    try {
      // Referencia al documento global
      DocumentReference globalRef = _firestore.collection('resumen_financiero').doc('global');

      // Leer datos actuales
      DocumentSnapshot snapshot = await globalRef.get();
      if (!snapshot.exists) {
        throw Exception("Documento global no encontrado");
      }

      final data = snapshot.data() as Map<String, dynamic>;

      double totalRecaudado = (data['dinero_recaudado'] ?? 0).toDouble();
      double gananciaTotal = (data['ganancia'] ?? 0).toDouble();

      // Guardar en histórico (colección historial_mensual para mantener consistencia)
      await _firestore.collection('historial_mensual').doc(
          "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}"
      ).set({
        'mes': "${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}",
        'totalRecaudado': totalRecaudado,
        'ganancia': gananciaTotal,
        'fecha': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // Reiniciar valores en resumen financiero
      await globalRef.update({
        'dinero_recaudado': 0,
        'ganancia': 0,
      });

      print("✅ Resumen reiniciado y guardado en histórico");
    } catch (e) {
      print("❌ Error al reiniciar mes: $e");
    }
  }
}
