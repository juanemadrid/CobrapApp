// lib/services/auditoria_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class AuditoriaService {
  AuditoriaService._();
  static final _db = FirebaseFirestore.instance;

  static Future<void> log({
    required String tipo,
    Map<String, dynamic> detalle = const {},
    String? uid, // pásalo si tienes auth en el contexto
  }) async {
    await _db.collection('auditoria').add({
      'tipo': tipo,
      'detalle': detalle,
      'uid': uid,
      'ts': FieldValue.serverTimestamp(),
    });
  }
}
