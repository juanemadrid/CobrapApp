import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class GastosScreen extends StatefulWidget {
  const GastosScreen({Key? key}) : super(key: key);

  @override
  State<GastosScreen> createState() => _GastosScreenState();
}

class _GastosScreenState extends State<GastosScreen> {
  final NumberFormat currencyFormat = NumberFormat.currency(
    locale: 'es_CO',
    symbol: '\$',
    decimalDigits: 0,
  );

  /// ------------------
  /// MARCAR COMO PAGADO
  /// ------------------
  Future<void> _marcarComoPagado(String gastoId, double montoFinal) async {
    final gastosRef =
    FirebaseFirestore.instance.collection('gastos').doc(gastoId);
    final now = DateTime.now();

    // Marcar gasto como pagado y registrar fecha de pago
    await gastosRef.update({
      'pagado': true,
      'fecha_pago': Timestamp.fromDate(now),
      'fechaPago': Timestamp.fromDate(now),
    });

    // Restar del capital disponible en resumen_financiero/global
    final docRefResumen = FirebaseFirestore.instance
        .collection('resumen_financiero')
        .doc('global');
    final snap = await docRefResumen.get();
    final data = snap.data() ?? {};
    final double capitalDisponible =
    (data['capital_disponible'] ?? data['capitalDisponible'] ?? 0)
        .toDouble();

    await docRefResumen.set({
      'capital_disponible': capitalDisponible - montoFinal,
      'capitalDisponible': capitalDisponible - montoFinal,
    }, SetOptions(merge: true));
  }

  /// ------------------
  /// REACTIVAR GASTOS (INICIO DE MES)
  /// ------------------
  Future<void> _reactivarGastosSiNuevoMes() async {
    final ahora = DateTime.now();
    final gastosSnapshot =
    await FirebaseFirestore.instance.collection('gastos').get();

    for (var doc in gastosSnapshot.docs) {
      final Map<String, dynamic> g = doc.data() as Map<String, dynamic>;
      final bool pagado = g['pagado'] ?? false;

      final fechaPagoTs = g['fecha_pago'] ?? g['fechaPago'];
      final fechaVencTs = g['fecha_vencimiento'] ?? g['fechaVencimiento'];

      DateTime? fechaPago;
      DateTime? fechaVenc;

      if (fechaPagoTs is Timestamp) fechaPago = fechaPagoTs.toDate();
      if (fechaVencTs is Timestamp) fechaVenc = fechaVencTs.toDate();

      bool debeReactivar = false;

      if (pagado) {
        if (fechaPago != null) {
          if (fechaPago.year < ahora.year ||
              (fechaPago.year == ahora.year && fechaPago.month < ahora.month)) {
            debeReactivar = true;
          }
        } else if (fechaVenc != null) {
          if (fechaVenc.year < ahora.year ||
              (fechaVenc.year == ahora.year && fechaVenc.month < ahora.month)) {
            debeReactivar = true;
          }
        } else {
          debeReactivar = true;
        }
      }

      if (debeReactivar) {
        int diaDeseado = 1;
        if (fechaVenc != null) {
          diaDeseado = fechaVenc.day;
        } else if (fechaPago != null) {
          diaDeseado = fechaPago.day;
        }

        final int ultimoDiaMes =
        DateUtils.getDaysInMonth(ahora.year, ahora.month);
        final int diaFinal =
        diaDeseado <= ultimoDiaMes ? diaDeseado : ultimoDiaMes;

        final nuevaFechaVenc = DateTime(ahora.year, ahora.month, diaFinal);

        await doc.reference.update({
          'pagado': false,
          'fecha_vencimiento': Timestamp.fromDate(nuevaFechaVenc),
          'fechaVencimiento': Timestamp.fromDate(nuevaFechaVenc),
        });
      }
    }
  }

  /// ------------------
  /// ELIMINAR GASTO
  /// ------------------
  Future<void> _eliminarGasto(String gastoId) async {
    await FirebaseFirestore.instance.collection('gastos').doc(gastoId).delete();
  }

  Color _estadoColor(bool pagado, bool retrasado) {
    if (pagado) return Colors.green;
    if (retrasado) return Colors.red;
    return Colors.orange;
  }

  String _estadoTexto(bool pagado, bool retrasado, int mesesAtraso) {
    if (pagado) return "Pagado";
    if (retrasado) return "Retrasado ($mesesAtraso)";
    return "Pendiente";
  }

  @override
  void initState() {
    super.initState();
    _reactivarGastosSiNuevoMes();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text("Gastos"),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('gastos')
            .orderBy('fecha_vencimiento')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Text("No hay gastos registrados",
                  style: TextStyle(color: Colors.black87)),
            );
          }

          final gastos = snapshot.data!.docs;
          double totalPendiente = 0;
          List<Widget> items = [];

          for (var g in gastos) {
            final data = g.data() as Map<String, dynamic>;
            final descripcion = data['descripcion'] ?? '';
            final monto = (data['monto'] ?? 0).toDouble();
            final categoria = data['categoria'] ?? 'Otros';

            final fechaVencTs =
                data['fecha_vencimiento'] ?? data['fechaVencimiento'];
            DateTime? fechaVenc =
            fechaVencTs is Timestamp ? fechaVencTs.toDate() : null;

            final pagado = data['pagado'] ?? false;

            int mesesAtraso = 0;
            double montoFinal = monto;
            bool retrasado = false;

            if (fechaVenc != null) {
              final hoy = DateTime.now();
              if (!pagado &&
                  fechaVenc.isBefore(DateTime(hoy.year, hoy.month, hoy.day))) {
                mesesAtraso =
                    (hoy.year - fechaVenc.year) * 12 + (hoy.month - fechaVenc.month);
                if (mesesAtraso < 1) mesesAtraso = 1;
                retrasado = true;
                montoFinal = monto * mesesAtraso;
              }
            }

            if (!pagado && (retrasado || fechaVenc != null)) {
              totalPendiente += montoFinal;
            }

            final fechaVencStr = fechaVenc != null
                ? DateFormat("d MMM yy", "es_CO").format(fechaVenc)
                : "Sin fecha";

            items.add(
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListTile(
                  dense: true,
                  contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor:
                    _estadoColor(pagado, retrasado).withOpacity(0.15),
                    child: Icon(
                      Icons.payments,
                      color: _estadoColor(pagado, retrasado),
                      size: 14,
                    ),
                  ),
                  title: Text(
                    descripcion,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    "${currencyFormat.format(montoFinal)} • $categoria\n"
                        "Vence: $fechaVencStr"
                        "${retrasado ? "\nDebes $mesesAtraso mes(es)" : ""}",
                    style:
                    const TextStyle(fontSize: 11, color: Colors.black87),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: _estadoColor(pagado, retrasado),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _estadoTexto(pagado, retrasado, mesesAtraso),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 9),
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (!pagado)
                        IconButton(
                          icon: const Icon(Icons.check_circle,
                              color: Colors.green, size: 18),
                          onPressed: () {
                            _marcarComoPagado(g.id, montoFinal);
                          },
                        ),
                      IconButton(
                        icon: const Icon(Icons.delete,
                            color: Colors.redAccent, size: 18),
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text("Confirmar eliminación"),
                              content: Text(
                                  "¿Seguro que deseas eliminar el gasto \"$descripcion\"?"),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(ctx).pop(),
                                  child: const Text("Cancelar"),
                                ),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.red),
                                  onPressed: () {
                                    _eliminarGasto(g.id);
                                    Navigator.of(ctx).pop();
                                  },
                                  child: const Text("Eliminar"),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return Column(
            children: [
              Container(
                width: double.infinity,
                color: Colors.black,
                padding: const EdgeInsets.all(6),
                child: Text(
                  "Pendiente por pagar: ${currencyFormat.format(totalPendiente)}",
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              Expanded(child: ListView(children: items)),
            ],
          );
        },
      ),
    );
  }
}
