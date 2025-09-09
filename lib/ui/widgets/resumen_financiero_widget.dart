import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:rxdart/rxdart.dart';

class ResumenFinancieroWidget extends StatelessWidget {
  final String? cobradorId; // null = admin, uid del cobrador = vista de cobrador

  const ResumenFinancieroWidget({super.key, this.cobradorId});

  String formatCurrency(num value) {
    final formatter = NumberFormat.currency(
      locale: 'es_CO',
      symbol: '\$',
      decimalDigits: 0,
    );
    return formatter.format(value);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, num>>(
      stream: cobradorId == null
          ? _streamResumenGlobal()
          : _streamResumenCobrador(cobradorId!),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = snapshot.data!;

        final num capitalInicial = data['capitalInicial'] ?? 0;
        final num otrosIngresosMes = data['otrosIngresosMes'] ?? 0;
        final num capitalDisponible = data['capitalDisponible'] ?? 0;
        final num dineroEnCalle = data['dineroEnCalle'] ?? 0;
        final num totalPrestado = data['totalPrestado'] ?? 0;
        final num totalRecaudadoCapital = data['totalRecaudadoCapital'] ?? 0;
        final num interesesGanados = data['interesesGanados'] ?? 0;
        final num gananciaTotal = data['gananciaTotal'] ?? 0;
        final num metaMensual = data['metaMensual'] ?? 0;
        final num avanceMensual = data['avanceMensual'] ?? 0;
        final num totalGastosPendientes = data['totalGastosPendientes'] ?? 0;

        final double progreso = metaMensual > 0
            ? (avanceMensual / metaMensual).clamp(0, 1).toDouble()
            : 0;

        return _buildResumenContainer(
          capitalInicial,
          otrosIngresosMes,
          capitalDisponible,
          totalPrestado,
          dineroEnCalle,
          totalRecaudadoCapital,
          interesesGanados,
          gananciaTotal,
          progreso,
          metaMensual,
          avanceMensual,
          totalGastosPendientes,
        );
      },
    );
  }

  // ====================== ADMIN (GLOBAL) ======================
  Stream<Map<String, num>> _streamResumenGlobal() {
    final resumenStream = FirebaseFirestore.instance
        .collection('resumen_financiero')
        .doc('global')
        .snapshots();

    final prestamosStream =
    FirebaseFirestore.instance.collection('prestamos').snapshots();

    final abonosStream =
    FirebaseFirestore.instance.collectionGroup('abonos').snapshots();

    final gastosStream =
    FirebaseFirestore.instance.collection('gastos').snapshots();

    return Rx.combineLatest4<
        DocumentSnapshot<Map<String, dynamic>>,
        QuerySnapshot<Map<String, dynamic>>,
        QuerySnapshot<Map<String, dynamic>>,
        QuerySnapshot<Map<String, dynamic>>,
        Map<String, num>>(
      resumenStream,
      prestamosStream,
      abonosStream,
      gastosStream,
          (resumenSnap, prestamosSnap, abonosSnap, gastosSnap) {
        final resumenData = resumenSnap.data() ?? <String, dynamic>{};
        final double capitalInicial =
        (resumenData['capital_inicial'] ?? 0).toDouble();
        final double otrosIngresosMes =
        (resumenData['otros_ingresos'] ?? 0).toDouble();

        double dineroEnCalle = 0;
        double totalPrestado = 0;
        double metaMensual = 0;

        for (final prestamoDoc in prestamosSnap.docs) {
          final p = prestamoDoc.data();
          final estado = (p['estado'] ?? 'activo').toString();
          final double montoInicial = (p['monto'] ?? 0).toDouble();
          final double saldoCapital =
          (p['saldoCapital'] ?? p['saldo'] ?? montoInicial).toDouble();
          final double porcentaje =
          (p['porcentajeInteres'] ?? 0).toDouble();

          if (estado == 'activo') {
            dineroEnCalle += saldoCapital;
            totalPrestado += montoInicial;
            metaMensual += saldoCapital * (porcentaje / 100.0);
          }
        }

        double totalRecaudadoCapital = 0;
        double totalRecaudadoIntereses = 0;
        double interesesDelMes = 0;

        final now = DateTime.now();
        final inicioMes = DateTime(now.year, now.month, 1);
        final inicioMesSiguiente = DateTime(now.year, now.month + 1, 1);

        for (final abDoc in abonosSnap.docs) {
          final a = abDoc.data();
          final String tipo = (a['tipo'] ?? '').toString();
          final double monto = (a['monto'] ?? 0).toDouble();
          final double capital = (a['capital'] ?? 0).toDouble();
          final double interes = (a['interes'] ?? 0).toDouble();

          double sumCapital = 0;
          double sumInteres = 0;

          if (capital > 0 || interes > 0) {
            sumCapital = capital;
            sumInteres = interes;
          } else {
            if (tipo == 'interes') {
              sumInteres = monto;
            } else if (tipo == 'abono_capital') {
              sumCapital = monto;
            } else if (tipo == 'capital+interes') {
              sumCapital = monto;
            } else {
              sumCapital = monto;
            }
          }

          totalRecaudadoCapital += sumCapital;
          totalRecaudadoIntereses += sumInteres;

          final ts = a['fecha'];
          if (ts is Timestamp) {
            final f = ts.toDate();
            if (!f.isBefore(inicioMes) && f.isBefore(inicioMesSiguiente)) {
              interesesDelMes += sumInteres;
            }
          }
        }

        double totalGastosPendientes = 0;
        double totalGastosPagados = 0;

        for (final gastoDoc in gastosSnap.docs) {
          final g = gastoDoc.data();
          final bool pagado = g['pagado'] ?? false;
          final double monto = (g['monto'] ?? 0).toDouble();
          final Timestamp? fechaVenc = g['fechaVencimiento'];

          int mesesVencidos = 0;
          if (fechaVenc != null) {
            final vencDate = fechaVenc.toDate();
            mesesVencidos =
                (now.year - vencDate.year) * 12 + (now.month - vencDate.month);
            if (mesesVencidos < 0) mesesVencidos = 0;
          }

          if (pagado) {
            totalGastosPagados += monto;
          } else {
            totalGastosPendientes += monto * (mesesVencidos + 1);
          }
        }

        final double capitalDisponible = capitalInicial +
            otrosIngresosMes +
            totalRecaudadoCapital +
            totalRecaudadoIntereses -
            totalPrestado -
            totalGastosPagados;

        final double gananciaTotal = totalRecaudadoIntereses;
        final double avanceMensual = interesesDelMes;

        return {
          'capitalInicial': capitalInicial,
          'otrosIngresosMes': otrosIngresosMes,
          'capitalDisponible': capitalDisponible,
          'dineroEnCalle': dineroEnCalle,
          'totalPrestado': totalPrestado,
          'totalRecaudadoCapital': totalRecaudadoCapital,
          'interesesGanados': totalRecaudadoIntereses,
          'gananciaTotal': gananciaTotal,
          'metaMensual': metaMensual,
          'avanceMensual': avanceMensual,
          'totalGastosPendientes': totalGastosPendientes,
        };
      },
    );
  }

  // ====================== COBRADOR ======================
  Stream<Map<String, num>> _streamResumenCobrador(String cobradorId) {
    final prestamosStream = FirebaseFirestore.instance
        .collection('prestamos')
        .where('cobradorId', isEqualTo: cobradorId)
        .snapshots();

    final gastosStream =
    FirebaseFirestore.instance.collection('gastos').snapshots();

    return Rx.combineLatest2<QuerySnapshot<Map<String, dynamic>>,
        QuerySnapshot<Map<String, dynamic>>, Map<String, num>>(
      prestamosStream,
      gastosStream,
          (prestamosSnap, gastosSnap) {
        final prestamos = prestamosSnap.docs;

        if (prestamos.isEmpty) {
          return <String, num>{
            'capitalInicial': 0,
            'otrosIngresosMes': 0,
            'capitalDisponible': 0,
            'dineroEnCalle': 0,
            'totalPrestado': 0,
            'totalRecaudadoCapital': 0,
            'interesesGanados': 0,
            'gananciaTotal': 0,
            'metaMensual': 0,
            'avanceMensual': 0,
            'totalGastosPendientes': 0,
          };
        }

        double dineroEnCalle = 0;
        double totalPrestado = 0;
        double metaMensual = 0;
        double totalRecaudadoCapital = 0;
        double totalRecaudadoIntereses = 0;
        double interesesDelMes = 0;

        final now = DateTime.now();
        final inicioMes = DateTime(now.year, now.month, 1);
        final inicioMesSiguiente = DateTime(now.year, now.month + 1, 1);

        for (final pDoc in prestamos) {
          final p = pDoc.data();
          final estado = (p['estado'] ?? 'activo').toString();
          final double montoInicial = (p['monto'] ?? 0).toDouble();
          final double saldoCapital =
          (p['saldoCapital'] ?? p['saldo'] ?? montoInicial).toDouble();
          final double porcentaje =
          (p['porcentajeInteres'] ?? 0).toDouble();

          if (estado == 'activo') {
            dineroEnCalle += saldoCapital;
            totalPrestado += montoInicial;
            metaMensual += saldoCapital * (porcentaje / 100.0);
          }
        }

        double totalGastosPendientes = 0;
        double totalGastosPagados = 0;

        for (final gastoDoc in gastosSnap.docs) {
          final g = gastoDoc.data();
          final bool pagado = g['pagado'] ?? false;
          final double monto = (g['monto'] ?? 0).toDouble();
          final Timestamp? fechaVenc = g['fechaVencimiento'];

          int mesesVencidos = 0;
          if (fechaVenc != null) {
            final vencDate = fechaVenc.toDate();
            mesesVencidos =
                (now.year - vencDate.year) * 12 + (now.month - vencDate.month);
            if (mesesVencidos < 0) mesesVencidos = 0;
          }

          if (pagado) {
            totalGastosPagados += monto;
          } else {
            totalGastosPendientes += monto * (mesesVencidos + 1);
          }
        }

        // 👉 Para el cobrador dejamos otrosIngresosMes en 0
        final double otrosIngresosMes = 0;

        final double capitalDisponible = 0 +
            otrosIngresosMes +
            totalRecaudadoCapital +
            totalRecaudadoIntereses -
            totalPrestado -
            totalGastosPagados;

        final double gananciaTotal = totalRecaudadoIntereses;

        return <String, num>{
          'capitalInicial': 0,
          'otrosIngresosMes': otrosIngresosMes,
          'capitalDisponible': capitalDisponible,
          'dineroEnCalle': dineroEnCalle,
          'totalPrestado': totalPrestado,
          'totalRecaudadoCapital': totalRecaudadoCapital,
          'interesesGanados': totalRecaudadoIntereses,
          'gananciaTotal': gananciaTotal,
          'metaMensual': metaMensual,
          'avanceMensual': interesesDelMes,
          'totalGastosPendientes': totalGastosPendientes,
        };
      },
    );
  }

  // ====================== UI ======================
  Widget _buildResumenContainer(
      num capitalInicial,
      num otrosIngresosMes,
      num capitalDisponible,
      num totalPrestado,
      num dineroEnCalle,
      num totalRecaudadoCapital,
      num interesesGanados,
      num gananciaTotal,
      double progreso,
      num metaMensual,
      num avanceMensual,
      num totalGastosPendientes,
      ) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("📊 Resumen Financiero",
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),

          const Text("Meta Mensual",
              style: TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: progreso,
            backgroundColor: Colors.grey[800],
            valueColor: AlwaysStoppedAnimation<Color>(
              progreso < 0.4
                  ? Colors.redAccent
                  : (progreso < 0.8
                  ? Colors.amberAccent
                  : Colors.greenAccent),
            ),
            minHeight: 12,
            borderRadius: BorderRadius.circular(10),
          ),
          const SizedBox(height: 6),
          Text(
            "${(progreso * 100).toStringAsFixed(1)}% completado - ${formatCurrency(avanceMensual)} de ${formatCurrency(metaMensual)}",
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),

          const Divider(color: Colors.grey, height: 24),
          const Text("Capital",
              style: TextStyle(color: Colors.white70, fontSize: 14)),
          _buildRow("Capital Inicial", formatCurrency(capitalInicial)),
          _buildRow("Otros Ingresos (mes)", formatCurrency(otrosIngresosMes)),
          _buildRow("Capital Disponible", formatCurrency(capitalDisponible)),

          const Divider(color: Colors.grey),
          const Text("Préstamos",
              style: TextStyle(color: Colors.white70, fontSize: 14)),
          _buildRow("Total Prestado", formatCurrency(totalPrestado)),
          _buildRow("Dinero en Calle", formatCurrency(dineroEnCalle)),

          const Divider(color: Colors.grey),
          const Text("Ganancias",
              style: TextStyle(color: Colors.white70, fontSize: 14)),
          _buildRow("Intereses Ganados", formatCurrency(interesesGanados)),
          _buildRow("Ganancia Total", formatCurrency(gananciaTotal),
              isHighlight: true, positive: true),

          const Divider(color: Colors.grey),
          const Text("Gastos",
              style: TextStyle(color: Colors.white70, fontSize: 14)),
          _buildRow("Pendientes", formatCurrency(totalGastosPendientes),
              isHighlight: true, positive: false),
        ],
      ),
    );
  }

  Widget _buildRow(String title, String value,
      {bool isHighlight = false, bool positive = true}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title,
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
          Text(
            value,
            style: TextStyle(
              color: isHighlight
                  ? (positive ? Colors.greenAccent : Colors.redAccent)
                  : Colors.white,
              fontSize: isHighlight ? 16 : 13,
              fontWeight:
              isHighlight ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
