import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../widgets/resumen_financiero_widget.dart';
import 'historial_mensual_screen.dart';
import 'gastos_screen.dart'; // 🔹 Importar la pantalla de gastos
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';


class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late Stream<Map<String, dynamic>> _resumenFinancieroStream;
  final List<String> _rutasDisponibles = ['Sur', 'Norte', 'Centro', 'Occidente'];

  @override
  void initState() {
    super.initState();
    _resumenFinancieroStream = _obtenerResumenFinancieroStream();
  }

  Stream<Map<String, dynamic>> _obtenerResumenFinancieroStream() async* {
    final prestamosRef = FirebaseFirestore.instance.collection('prestamos');
    final resumenRef = FirebaseFirestore.instance.collection('resumen_financiero').doc('global');

    yield* resumenRef.snapshots().asyncMap((doc) async {
      final data = doc.data() ?? {};
      double totalPrestado = 0.0;

      try {
        final prestamosSnapshot = await prestamosRef.get();
        for (var prestamo in prestamosSnapshot.docs) {
          totalPrestado += (prestamo.data()['monto'] ?? 0).toDouble();
        }
      } catch (_) {
        totalPrestado = 0.0;
      }

      return {
        'capitalInicial': (data['capital_inicial'] ?? 0).toDouble(),
        'otrosIngresos': (data['otros_ingresos'] ?? 0).toDouble(),
        'capitalDisponible': (data['capital_disponible'] ?? 0).toDouble(),
        'totalPrestado': totalPrestado,
        'enCalle': (data['dinero_en_calle'] ?? 0).toDouble(),
        'totalRecaudado': (data['total_recaudado'] ?? 0).toDouble(),
        'ganancia': (data['ganancia'] ?? 0).toDouble(),
        'interesesGanados': (data['intereses_ganados'] ?? 0).toDouble(),
        'morosos': (data['clientes_morosos'] ?? 0).toInt(),
      };
    });
  }

  /// ---------------- EDITAR CAPITAL ----------------
  void _editarCapitalInicial() async {
    final controlador = TextEditingController();
    final docRef = FirebaseFirestore.instance.collection('resumen_financiero').doc('global');
    final snap = await docRef.get();
    final actual = snap.data()?['capital_inicial']?.toString() ?? '';

    // Aplicar formato con separadores
    final format = NumberFormat("#,###", "es_CO");
    controlador.text = actual.isNotEmpty
        ? format.format(double.tryParse(actual) ?? 0)
        : '';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text('Editar Capital Inicial', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controlador,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Ingrese el capital',
            hintStyle: TextStyle(color: Colors.white54),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white)),
          ),
          ElevatedButton(
            onPressed: () async {
              // Eliminar separadores para convertir a número
              final textoLimpio = controlador.text.replaceAll('.', '').replaceAll(',', '');
              final nuevoCapital = double.tryParse(textoLimpio);

              if (nuevoCapital != null) {
                await docRef.set({'capital_inicial': nuevoCapital}, SetOptions(merge: true));
                setState(() => _resumenFinancieroStream = _obtenerResumenFinancieroStream());
              }
              Navigator.pop(context);
            },
            child: const Text('Guardar'),
          )
        ],
      ),
    );
  }


  /// ---------------- EDITAR OTROS INGRESOS ----------------
  void _editarOtrosIngresos() async {
    final docRef = FirebaseFirestore.instance.collection('resumen_financiero').doc('global');
    final snap = await docRef.get();
    final actualRaw = snap.data()?['otros_ingresos'];

    // Convertir a número de forma segura
    num actualNum = 0;
    if (actualRaw is num) {
      actualNum = actualRaw;
    } else if (actualRaw is String) {
      // Quitar caracteres no numéricos y parsear
      final clean = actualRaw.replaceAll(RegExp(r'[^0-9\-]'), '');
      actualNum = double.tryParse(clean) ?? 0;
    }

    final formatter = NumberFormat('#,##0', 'es_CO');
    final controlador = TextEditingController(
      text: (actualNum != 0) ? formatter.format(actualNum) : '',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text('Editar Otros Ingresos', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controlador,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Ingrese monto de otros ingresos (mes)',
            hintStyle: TextStyle(color: Colors.white54),
          ),
          onChanged: (value) {
            // Mantenemos sólo dígitos para parsear
            final digitsOnly = value.replaceAll(RegExp(r'[^0-9]'), '');
            if (digitsOnly.isEmpty) {
              controlador.value = const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
              return;
            }

            // Formateamos con separador de miles acorde a locale (1.000, 10.000, etc.)
            final formatted = formatter.format(int.parse(digitsOnly));

            // Actualizamos el text controller (cursor al final)
            controlador.value = TextEditingValue(
              text: formatted,
              selection: TextSelection.collapsed(offset: formatted.length),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white)),
          ),
          ElevatedButton(
            onPressed: () async {
              // Limpiamos puntos/comas antes de convertir y guardar
              final limpio = controlador.text.replaceAll(RegExp(r'[^0-9\-]'), '');
              final nuevoValor = double.tryParse(limpio) ?? 0;
              await docRef.set({'otros_ingresos': nuevoValor}, SetOptions(merge: true));
              if (mounted) setState(() => _resumenFinancieroStream = _obtenerResumenFinancieroStream());
              Navigator.pop(context);
            },
            child: const Text('Guardar'),
          )
        ],
      ),
    );
  }

  /// ---------------- REINICIAR TOTALES ----------------
  Future<void> _reiniciarTotales() async {
    final docRef = FirebaseFirestore.instance.collection('resumen_financiero').doc('global');
    final snap = await docRef.get();
    final data = snap.data();
    if (data == null) return;

    double _toDouble(dynamic v) {
      if (v == null) return 0.0;
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v.replaceAll(',', '').replaceAll('\$', '')) ?? 0.0;
      return 0.0;
    }

    DateTime ahora = DateTime.now();
    DateTime mesAnterior = DateTime(ahora.year, ahora.month - 1, 1);
    DateTime fechaCierre = DateTime(mesAnterior.year, mesAnterior.month + 1, 0);
    String mesClave = "${fechaCierre.year}-${fechaCierre.month.toString().padLeft(2, '0')}";

    final capitalInicialActual = _toDouble(data['capital_inicial']);
    final totalRecaudadoActual = _toDouble(data['total_recaudado']);
    final interesesGanadosActual = _toDouble(data['intereses_ganados']);
    final gananciaActual = interesesGanadosActual > 0.0 ? interesesGanadosActual : _toDouble(data['ganancia']);

    await FirebaseFirestore.instance.collection('historial_mensual').doc(mesClave).set({
      'mes': mesClave,
      'capitalInicial': capitalInicialActual,
      'ganancia': gananciaActual,
      'interesesGanados': interesesGanadosActual,
      'totalRecaudado': totalRecaudadoActual,
      'fecha': Timestamp.fromDate(fechaCierre),
    }, SetOptions(merge: true));

    final confirmacion = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text('Confirmar Reinicio', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Esto pondrá en cero el total recaudado, ganancia e intereses ganados. ¿Desea continuar?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar', style: TextStyle(color: Colors.white))),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reiniciar')),
        ],
      ),
    );

    if (confirmacion == true) {
      await docRef.update({
        'total_recaudado': 0.0,
        'ganancia': 0.0,
        'intereses_ganados': 0.0,
      });
      if (mounted) setState(() => _resumenFinancieroStream = _obtenerResumenFinancieroStream());
    }
  }

  /// ---------------- REGISTRAR GASTO ----------------
  /// IMPORTANTE: Aquí NO se descuenta del capital disponible.
  /// Solo se registra el gasto pendiente con 'pagado': false.
  /// El descuento real ocurre en `_marcarComoPagado`.
  void _registrarGastoDialog() {
    final _formKey = GlobalKey<FormState>();
    final descripcionController = TextEditingController();
    final montoController = TextEditingController();
    String? categoriaSeleccionada;
    DateTime? fechaVencimiento;

    final List<String> categorias = [
      'Servicios',
      'Bancos',
      'Educación',
      'Alimentación',
      'Transporte',
      'Entretenimiento',
      'Otros'
    ];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: const Text(
            'Registrar Gasto',
            style: TextStyle(color: Colors.white),
          ),
          content: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: categoriaSeleccionada,
                    dropdownColor: Colors.grey[900],
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      hintText: 'Categoría',
                      hintStyle: TextStyle(color: Colors.white70),
                    ),
                    items: categorias.map((cat) {
                      return DropdownMenuItem(
                        value: cat,
                        child: Text(cat, style: const TextStyle(color: Colors.white)),
                      );
                    }).toList(),
                    onChanged: (valor) =>
                        setStateDialog(() => categoriaSeleccionada = valor),
                    validator: (v) => v == null ? 'Seleccione una categoría' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: descripcionController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      hintText: 'Descripción del gasto',
                      hintStyle: TextStyle(color: Colors.white70),
                    ),
                    validator: (v) =>
                    v == null || v.isEmpty ? 'Ingrese descripción' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: montoController,
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      hintText: 'Monto del gasto',
                      hintStyle: TextStyle(color: Colors.white70),
                    ),
                    validator: (v) => double.tryParse(v ?? '') == null
                        ? 'Ingrese monto válido'
                        : null,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          fechaVencimiento == null
                              ? 'Fecha de vencimiento: (no seleccionada)'
                              : 'Vence: ${fechaVencimiento!.day}/${fechaVencimiento!.month}/${fechaVencimiento!.year}',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final fecha = await showDatePicker(
                            context: context,
                            initialDate: fechaVencimiento ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100),
                          );
                          if (fecha != null) {
                            setStateDialog(() => fechaVencimiento = fecha);
                          }
                        },
                        child: const Text('Seleccionar', style: TextStyle(color: Colors.white)),
                      ),
                      if (fechaVencimiento != null)
                        IconButton(
                          icon: const Icon(Icons.clear, color: Colors.white70),
                          onPressed: () => setStateDialog(() => fechaVencimiento = null),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar', style: TextStyle(color: Colors.white)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!_formKey.currentState!.validate()) return;
                if (fechaVencimiento == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Seleccione la fecha de vencimiento')),
                  );
                  return;
                }

                final descripcion = descripcionController.text.trim();
                final monto = double.parse(montoController.text.trim());
                final categoria = categoriaSeleccionada ?? 'Otros';

                await FirebaseFirestore.instance.collection('gastos').add({
                  'categoria': categoria,
                  'descripcion': descripcion,
                  'monto': monto,
                  'fecha_registro': Timestamp.now(),
                  'fecha_vencimiento': Timestamp.fromDate(fechaVencimiento!),
                  'pagado': false,
                });

                if (mounted) {
                  setState(() => _resumenFinancieroStream = _obtenerResumenFinancieroStream());
                  Navigator.pop(context);
                }
              },
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );
  }


  /// ---------------- REGISTRAR COBRADOR ----------------
  void _registrarCobradorDialog() {
    final _formKey = GlobalKey<FormState>();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    final nombreController = TextEditingController();
    final Set<String> rutasSeleccionadas = {};

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          backgroundColor: Colors.grey[900],
          title: const Text('Registrar Cobrador', style: TextStyle(color: Colors.white)),
          content: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nombreController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(hintText: 'Nombre', hintStyle: TextStyle(color: Colors.white70)),
                    validator: (v) => v == null || v.isEmpty ? 'Ingrese el nombre' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: emailController,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(hintText: 'Correo', hintStyle: TextStyle(color: Colors.white70)),
                    validator: (v) => v != null && v.contains('@') ? null : 'Correo inválido',
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: passwordController,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(hintText: 'Contraseña', hintStyle: TextStyle(color: Colors.white70)),
                    validator: (v) => v != null && v.length >= 6 ? null : 'Mínimo 6 caracteres',
                  ),
                  const SizedBox(height: 12),
                  const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Seleccionar Rutas:', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                  ..._rutasDisponibles.map((ruta) {
                    return CheckboxListTile(
                      activeColor: Colors.blueAccent,
                      checkColor: Colors.white,
                      title: Text(ruta, style: const TextStyle(color: Colors.white)),
                      value: rutasSeleccionadas.contains(ruta),
                      onChanged: (valor) {
                        setStateDialog(() {
                          if (valor == true) {
                            rutasSeleccionadas.add(ruta);
                          } else {
                            rutasSeleccionadas.remove(ruta);
                          }
                        });
                      },
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                    );
                  }).toList(),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar', style: TextStyle(color: Colors.white))),
            ElevatedButton(
              onPressed: () async {
                if (!_formKey.currentState!.validate()) return;

                final nombre = nombreController.text.trim();
                final email = emailController.text.trim();
                final password = passwordController.text.trim();

                try {
                  UserCredential userCred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);
                  final uid = userCred.user?.uid;
                  if (uid != null) {
                    await FirebaseFirestore.instance.collection('usuarios').doc(uid).set({
                      'nombre': nombre,
                      'email': email,
                      'rol': 'cobrador',
                      'rutas': rutasSeleccionadas.toList(),
                      'creadoEn': Timestamp.now(),
                    });
                    if (mounted) Navigator.pop(context);
                  }
                } on FirebaseAuthException catch (e) {
                  String mensaje = 'Error registrando cobrador';
                  if (e.code == 'email-already-in-use') mensaje = 'El correo ya está registrado';
                  if (e.code == 'weak-password') mensaje = 'La contraseña es muy débil';
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensaje)));
                }
              },
              child: const Text('Registrar'),
            )
          ],
        ),
      ),
    );
  }
  /// ---------------- WIDGET ----------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      drawer: _AdminDrawer(onLogout: () async {
        await FirebaseAuth.instance.signOut();
        if (mounted) Navigator.pushReplacementNamed(context, '/login');
      }),
      appBar: AppBar(
        title: const Text('Juan madrid'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(icon: const Icon(Icons.edit), onPressed: _editarCapitalInicial),
          // botón adicional para editar "Otros ingresos" (no rompe la UI)
          IconButton(icon: const Icon(Icons.attach_money), onPressed: _editarOtrosIngresos),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StreamBuilder<Map<String, dynamic>>(
            stream: _resumenFinancieroStream,
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              return const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 24),
                  ResumenFinancieroWidget(),
                  SizedBox(height: 24),
                ],
              );
            },
          ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            children: [
              // Clientes registrados
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('prestamos').snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final count = snapshot.data!.docs.length;

                  return GestureDetector(
                    onTap: () => Navigator.pushNamed(context, '/listado-clientes'),
                    child: _DashboardCard(
                      color: Colors.green,
                      icon: Icons.person,
                      label: "Clientes",
                      count: count.toString(),
                    ),
                  );
                },
              ),


              // Préstamos
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('prestamos').snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final count = snapshot.data!.docs.length;
                  return _DashboardCard(
                    color: Colors.blue,
                    icon: Icons.attach_money,
                    label: "Préstamos",
                    count: count.toString(),
                  );
                },
              ),

              // Alertas de Mora (clientes en mora)
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('prestamos').snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final prestamos = snapshot.data!.docs;

                  // Para cada préstamo, obtenemos los pagos y calculamos si hay mora
                  return FutureBuilder<List<int>>(
                    future: Future.wait(prestamos.map((prestamo) async {
                      final pagosSnap = await prestamo.reference.collection('pagos').get();
                      for (var pago in pagosSnap.docs) {
                        final data = pago.data() as Map<String, dynamic>;
                        final estado = data['estado'] ?? '';
                        final fechaVencimiento =
                        (data['fechaVencimiento'] as Timestamp).toDate();

                        if (estado == 'pendiente' &&
                            fechaVencimiento.isBefore(DateTime.now())) {
                          return 1; // Este préstamo tiene mora
                        }
                      }
                      return 0; // No está en mora
                    })),
                    builder: (context, moraSnapshot) {
                      if (!moraSnapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      // Sumamos los préstamos en mora
                      final countMora =
                      moraSnapshot.data!.fold<int>(0, (sum, item) => sum + item);

                      return GestureDetector(
                        onTap: () => Navigator.pushNamed(context, '/alertas-mora'),
                        child: _DashboardCard(
                          color: Colors.red,
                          icon: Icons.warning,
                          label: "Alertas de Mora",
                          count: countMora.toString(),
                        ),
                      );
                    },
                  );
                },
              ),

              // Historial mensual
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance.collection('historial_mensual').snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final count = snapshot.data!.docs.length;
                  return GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const HistorialMensualScreen()),
                    ),
                    child: _DashboardCard(
                      color: Colors.purple,
                      icon: Icons.history,
                      label: "Historial",
                      count: count.toString(),
                    ),
                  );
                },
              ),
            ],
          ),




          const SizedBox(height: 24),
          const Text("Funciones", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _FunctionTile(icon: Icons.group_add, label: "Registrar Cobrador", onTap: _registrarCobradorDialog),
          _FunctionTile(icon: Icons.visibility, label: "Ver Cobradores", onTap: () => Navigator.pushNamed(context, '/ver-cobradores')),
          _FunctionTile(icon: Icons.add, label: "Nuevo Préstamo", onTap: () => Navigator.pushNamed(context, '/nuevo-prestamo')),
          _FunctionTile(icon: Icons.person, label: "Listado de Clientes", onTap: () => Navigator.pushNamed(context, '/listado-clientes')),
          _FunctionTile(icon: Icons.money_off, label: "Registrar Gasto", onTap: _registrarGastoDialog),
          _FunctionTile(icon: Icons.list, label: "Ver Gastos", onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GastosScreen()))),
          _FunctionTile(icon: Icons.grid_on, label: "Exportar a Excel", onTap: () => Navigator.pushNamed(context, '/exportar-excel')),
          _FunctionTile(icon: Icons.refresh, label: "Reiniciar Totales", onTap: _reiniciarTotales),

        ],
      ),
    );
  }


  Future<int> _contarClientesEnMora() async {
    final cuotas = await FirebaseFirestore.instance.collection('cuotas').get();
    final now = DateTime.now();
    int mora = 0;
    for (var cuota in cuotas.docs) {
      final data = cuota.data();
      final pagado = data['pagado'] ?? false;
      final fecha = (data['fecha'] as Timestamp?)?.toDate();
      if (!pagado && fecha != null && fecha.isBefore(now)) mora++;
    }

    // 🔹 Guardar automáticamente en resumen_financiero/global
    await FirebaseFirestore.instance.collection('resumen_financiero').doc('global').set({
      'clientes_morosos': mora,
    }, SetOptions(merge: true));

    return mora;
  }
}

/// ---------------- COMPONENTES ----------------
class _AdminDrawer extends StatelessWidget {
  final VoidCallback onLogout;
  const _AdminDrawer({required this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.black,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const UserAccountsDrawerHeader(
            decoration: BoxDecoration(color: Colors.grey),
            accountName: Text("Administrador"),
            accountEmail: Text("admin@cobrapro.com"),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.black,
              child: Icon(Icons.person, color: Colors.white),
            ),
          ),
          ListTile(leading: const Icon(Icons.person, color: Colors.white), title: const Text('Mi Perfil', style: TextStyle(color: Colors.white)), onTap: () {}),
          ListTile(leading: const Icon(Icons.settings, color: Colors.white), title: const Text('Configuraciones', style: TextStyle(color: Colors.white)), onTap: () {}),
          const Divider(color: Colors.grey),
          ListTile(
              leading: const Icon(Icons.logout, color: Colors.white),
              title: const Text('Cerrar Sesión', style: TextStyle(color: Colors.white)),
              onTap: onLogout),
        ],
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;
  final String count;

  const _DashboardCard({required this.color, required this.icon, required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 32, color: Colors.white),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          Text(count, style: const TextStyle(color: Colors.white, fontSize: 18)),
        ],
      ),
    );
  }
}

class _FunctionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _FunctionTile({required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Colors.white),
      title: Text(label, style: const TextStyle(color: Colors.white)),
      onTap: onTap,
    );
  }
}
