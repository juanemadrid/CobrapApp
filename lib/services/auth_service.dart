import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Login personalizado usando email y contraseña + validación en Firestore
  Future<Map<String, dynamic>> loginConEmail({
    required String email,
    required String password,
  }) async {
    try {
      // Login con Firebase Auth
      UserCredential cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Obtener datos desde Firestore
      DocumentSnapshot usuarioDoc = await _db
          .collection('usuarios')
          .doc(cred.user!.uid)
          .get();

      if (!usuarioDoc.exists) {
        throw Exception("Usuario no registrado en Firestore");
      }

      final datos = usuarioDoc.data() as Map<String, dynamic>;

      // Validar estado activo
      if (datos['estado'] != 'activo') {
        throw Exception("Cuenta inactiva");
      }

      return {
        'uid': cred.user!.uid,
        'email': cred.user!.email,
        'rol': datos['rol'],
        'nombre': datos['nombre'],
        'estado': datos['estado'],
      };
    } on FirebaseAuthException catch (e) {
      throw Exception(e.message ?? 'Error de autenticación');
    }
  }
}
