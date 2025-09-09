import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class RegistrarCobradorPage extends StatefulWidget {
  const RegistrarCobradorPage({super.key});

  @override
  State<RegistrarCobradorPage> createState() => _RegistrarCobradorPageState();
}

class _RegistrarCobradorPageState extends State<RegistrarCobradorPage> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _correoController = TextEditingController();
  final _passwordController = TextEditingController();
  final _cedulaController = TextEditingController();
  final List<String> rutas = ['Norte', 'Sur', 'Centro', 'Oriente', 'Occidente'];

  String? _rutaSeleccionada;
  File? _foto;
  File? _cedulaDocumento;

  Future<void> _seleccionarImagen({required bool esFoto}) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() {
        if (esFoto) {
          _foto = File(pickedFile.path);
        } else {
          _cedulaDocumento = File(pickedFile.path);
        }
      });
    }
  }

  Future<String> _subirArchivo(File archivo, String path) async {
    final ref = FirebaseStorage.instance.ref().child(path);
    await ref.putFile(archivo);
    return await ref.getDownloadURL();
  }

  Future<void> _registrarCobrador() async {
    if (!_formKey.currentState!.validate()) return;
    if (_rutaSeleccionada == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona una ruta')),
      );
      return;
    }

    try {
      final credenciales = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _correoController.text.trim(),
        password: _passwordController.text.trim(),
      );

      final uid = credenciales.user!.uid;

      String? urlFoto;
      String? urlCedula;

      if (_foto != null) {
        urlFoto = await _subirArchivo(_foto!, 'cobradores/$uid/foto.jpg');
      }

      if (_cedulaDocumento != null) {
        urlCedula = await _subirArchivo(_cedulaDocumento!, 'cobradores/$uid/cedula.jpg');
      }

      await FirebaseFirestore.instance.collection('usuarios').doc(uid).set({
        'nombre': _nombreController.text.trim(),
        'correo': _correoController.text.trim(),
        'cedula': _cedulaController.text.trim(),
        'ruta': _rutaSeleccionada,
        'rol': 'cobrador',
        'fotoUrl': urlFoto,
        'cedulaUrl': urlCedula,
        'fechaIngreso': DateTime.now().toIso8601String(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cobrador registrado exitosamente')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al registrar: $e')),
      );
    }
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _correoController.dispose();
    _passwordController.dispose();
    _cedulaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Registrar Cobrador'),
        backgroundColor: Colors.grey[900],
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _nombreController,
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  labelStyle: TextStyle(color: Colors.white),
                ),
                style: const TextStyle(color: Colors.white),
                validator: (value) => value == null || value.isEmpty ? 'Campo obligatorio' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _correoController,
                decoration: const InputDecoration(
                  labelText: 'Correo',
                  labelStyle: TextStyle(color: Colors.white),
                ),
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(color: Colors.white),
                validator: (value) => value == null || value.isEmpty ? 'Campo obligatorio' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _passwordController,
                decoration: const InputDecoration(
                  labelText: 'Contraseña',
                  labelStyle: TextStyle(color: Colors.white),
                ),
                obscureText: true,
                style: const TextStyle(color: Colors.white),
                validator: (value) => value == null || value.length < 6 ? 'Mínimo 6 caracteres' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _cedulaController,
                decoration: const InputDecoration(
                  labelText: 'Cédula',
                  labelStyle: TextStyle(color: Colors.white),
                ),
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                validator: (value) => value == null || value.isEmpty ? 'Campo obligatorio' : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                dropdownColor: Colors.grey[850],
                decoration: const InputDecoration(
                  labelText: 'Ruta',
                  labelStyle: TextStyle(color: Colors.white),
                ),
                value: _rutaSeleccionada,
                items: rutas.map((ruta) {
                  return DropdownMenuItem(
                    value: ruta,
                    child: Text(ruta, style: const TextStyle(color: Colors.white)),
                  );
                }).toList(),
                onChanged: (valor) {
                  setState(() {
                    _rutaSeleccionada = valor;
                  });
                },
                validator: (value) => value == null ? 'Selecciona una ruta' : null,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => _seleccionarImagen(esFoto: true),
                child: Text(_foto == null ? 'Subir Foto' : 'Foto seleccionada'),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: () => _seleccionarImagen(esFoto: false),
                child: Text(_cedulaDocumento == null ? 'Subir Cédula' : 'Cédula seleccionada'),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _registrarCobrador,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                child: const Text('Registrar Cobrador'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
