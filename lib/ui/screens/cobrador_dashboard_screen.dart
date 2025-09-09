import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../widgets/resumen_financiero_widget.dart';
import 'historial_mensual_screen.dart';

class CobradorDashboardScreen extends StatefulWidget {
  final String uidCobrador;
  final String nombreCobrador;
  final String correoCobrador;

  const CobradorDashboardScreen({
    super.key,
    required this.uidCobrador,
    required this.nombreCobrador,
    required this.correoCobrador,
  });

  @override
  State<CobradorDashboardScreen> createState() => _CobradorDashboardScreenState();
}

class _CobradorDashboardScreenState extends State<CobradorDashboardScreen> {
  late Stream<Map<String, dynamic>> _resumenFinancieroStream;

  @override
  void initState() {
    super.initState();
    _resumenFinancieroStream = _obtenerResumenFinancieroStream();
  }

  Stream<Map<String, dynamic>> _obtenerResumenFinancieroStream() async* {
    final clientesRef = FirebaseFirestore.instance.collection('clientes');
    yield* clientesRef
        .where('cobradorId', isEqualTo: widget.uidCobrador)
        .snapshots()
        .asyncMap((snapshot) async {
      double totalPrestamo = 0;
      double totalPagado = 0;
      int morosos = 0;

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final prestamo = (data['totalPrestamo'] ?? 0).toDouble();
        final pagado = (data['totalPagado'] ?? 0).toDouble();
        totalPrestamo += prestamo;
        totalPagado += pagado;
        if (prestamo - pagado > 0) morosos++;
      }

      return {
        'totalPrestamo': totalPrestamo,
        'totalPagado': totalPagado,
        'morosos': morosos,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      drawer: _CobradorDrawer(
        nombre: widget.nombreCobrador,
        correo: widget.correoCobrador,
      ),
      appBar: AppBar(
        title: const Text('Dashboard Cobrador'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StreamBuilder<Map<String, dynamic>>(
            stream: _resumenFinancieroStream,
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final data = snapshot.data!;
              final porcentajeRecaudado = data['totalPrestamo'] > 0
                  ? data['totalPagado'] / data['totalPrestamo']
                  : 0.0;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Resumen Financiero',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: porcentajeRecaudado,
                    backgroundColor: Colors.grey[700],
                    color: Colors.greenAccent,
                    minHeight: 12,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Recaudado: ${NumberFormat.currency(locale: 'es_CO', symbol: '\$').format(data['totalPagado'])} / ${NumberFormat.currency(locale: 'es_CO', symbol: '\$').format(data['totalPrestamo'])}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  Text(
                    'Clientes en mora: ${data['morosos']}',
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                  const SizedBox(height: 24),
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
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('clientes')
                    .where('cobradorId', isEqualTo: widget.uidCobrador)
                    .snapshots(),
                builder: (context, snapshot) {
                  final count = snapshot.data?.docs.length ?? 0;
                  return _DashboardCard(
                    color: Colors.green,
                    icon: Icons.person,
                    label: "Mis Clientes",
                    count: count.toString(),
                    onTap: () => Navigator.pushNamed(context, '/listado-clientes-cobrador'),
                  );
                },
              ),
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('prestamos')
                    .where('cobradorId', isEqualTo: widget.uidCobrador)
                    .snapshots(),
                builder: (context, snapshot) {
                  final count = snapshot.data?.docs.length ?? 0;
                  return _DashboardCard(
                    color: Colors.blue,
                    icon: Icons.attach_money,
                    label: "Préstamos",
                    count: count.toString(),
                  );
                },
              ),
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('historial_mensual')
                    .where('cobradorId', isEqualTo: widget.uidCobrador)
                    .snapshots(),
                builder: (context, snapshot) {
                  final count = snapshot.data?.docs.length ?? 0;
                  return _DashboardCard(
                    color: Colors.purple,
                    icon: Icons.history,
                    label: "Historial",
                    count: count.toString(),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const HistorialMensualScreen()),
                      );
                    },
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text("Funciones",
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          _FunctionTile(
            icon: Icons.add,
            label: "Nuevo Préstamo",
            onTap: () => Navigator.pushNamed(context, '/nuevo-prestamo'),
          ),
          _FunctionTile(
            icon: Icons.person,
            label: "Listado de Clientes",
            onTap: () => Navigator.pushNamed(context, '/listado-clientes-cobrador'),
          ),
        ],
      ),
    );
  }
}

class _CobradorDrawer extends StatelessWidget {
  final String nombre;
  final String correo;

  const _CobradorDrawer({required this.nombre, required this.correo});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.grey[850],
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(color: Colors.black),
            accountName: Text(nombre),
            accountEmail: Text(correo),
            currentAccountPicture: const CircleAvatar(
              backgroundColor: Colors.white24,
              child: Icon(Icons.person, color: Colors.white),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.person, color: Colors.white),
            title: const Text('Mi Perfil', style: TextStyle(color: Colors.white)),
            onTap: () {},
          ),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.white),
            title: const Text('Cerrar Sesión', style: TextStyle(color: Colors.white)),
            onTap: () => Navigator.pop(context),
          ),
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
  final VoidCallback? onTap;

  const _DashboardCard({
    required this.color,
    required this.icon,
    required this.label,
    required this.count,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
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
