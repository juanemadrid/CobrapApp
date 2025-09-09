import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';

class DetalleClienteScreen extends StatefulWidget {
  final Map<String, dynamic> prestamo;
  final String prestamoId;

  const DetalleClienteScreen({
    super.key,
    required this.prestamo,
    required this.prestamoId,
  });

  @override
  State<DetalleClienteScreen> createState() => _DetalleClienteScreenState();
}

class _DetalleClienteScreenState extends State<DetalleClienteScreen> {
  late Map<String, dynamic> prestamo;

  bool get _soloIntereses {
    final cuotas = (prestamo['cuotas'] ?? 0) as int;
    final modoPago = (prestamo['modoPago'] ?? '').toString();
    final modalidad = (prestamo['modalidad'] ?? '').toString();
    return cuotas == 0 || modoPago == 'Solo Intereses' || modalidad == 'intereses';
  }

  bool get _estaPagado {
    final saldo = (prestamo['saldoCapital'] ?? prestamo['monto']).toDouble();
    return saldo <= 0;
  }

  @override
  void initState() {
    super.initState();
    prestamo = widget.prestamo;
    prestamo['id'] = widget.prestamoId;
    _generarFechasSiNoExisten();
  }

  Future<void> _generarFechasSiNoExisten() async {
    final pagosRef = FirebaseFirestore.instance
        .collection("prestamos")
        .doc(prestamo['id'])
        .collection("pagos");

    final snapshot = await pagosRef.get();
    if (snapshot.docs.isNotEmpty) return;

    final DateTime fechaInicio = (prestamo['fechaRegistro'] as Timestamp).toDate();

    final int cuotas = (prestamo['cuotas'] ?? 12).toInt();
    final String tipoPago = (prestamo['tipoPago'] ?? "Mensual").toString();
    final double porcentaje = (prestamo['porcentajeInteres'] ?? 0).toDouble();

    DateTime fecha = fechaInicio;

    for (int i = 1; i <= (cuotas > 0 ? cuotas : 12); i++) {
      if (i > 1) {
        switch (tipoPago.toLowerCase()) {
          case "diario":
            fecha = fecha.add(const Duration(days: 1));
            break;
          case "semanal":
            fecha = fecha.add(const Duration(days: 7));
            break;
          case "quincenal":
            fecha = fecha.add(const Duration(days: 15));
            break;
          default:
            fecha = DateTime(fecha.year, fecha.month + 1, fecha.day);
        }
      }

      final double montoCapital = (prestamo['monto'] ?? 0).toDouble();
      double montoCuota;
      if (_soloIntereses) {
        montoCuota = montoCapital * (porcentaje / 100);
      } else {
        final double total = (prestamo['totalAPagar'] ??
            (montoCapital + (montoCapital * porcentaje / 100)))
            .toDouble();
        final int n = cuotas > 0 ? cuotas : 12;
        montoCuota = total / n;
      }

      await pagosRef.add({
        "numeroCuota": i,
        "fechaVencimiento": fecha,
        "monto": montoCuota,
        "estado": "pendiente",
      });
    }
  }

  Future<void> _actualizarResumenFinanciero(double monto, String tipo,
      {double capitalPart = 0, double interesPart = 0}) async {
    final resumenRef =
    FirebaseFirestore.instance.collection("resumen_financiero").doc("global");
    final snapshot = await resumenRef.get();

    if (!snapshot.exists) {
      await resumenRef.set({
        "capital_inicial": 0,
        "dinero_en_calle": 0,
        "total_recaudado_capital": 0,
        "total_recaudado_intereses": 0,
        "capital_disponible": 0,
      });
    }

    final data = (await resumenRef.get()).data()!;
    double totalRecaudadoCapital =
    (data['total_recaudado_capital'] ?? 0).toDouble();
    double totalRecaudadoIntereses =
    (data['total_recaudado_intereses'] ?? 0).toDouble();
    double dineroEnCalle = (data['dinero_en_calle'] ?? 0).toDouble();
    double capitalDisponible = (data['capital_disponible'] ?? 0).toDouble();

    if (tipo == "capital+interes") {
      double interes = interesPart;
      double capital = capitalPart;
      if (interes == 0 && capital == 0) {
        final porcentaje = (prestamo['porcentajeInteres'] ?? 0).toDouble();
        if (porcentaje > 0) {
          final estInteres = monto * (porcentaje / (100.0 + porcentaje));
          final estCapital = monto - estInteres;
          interes = estInteres;
          capital = estCapital;
        } else {
          capital = monto;
          interes = 0;
        }
      }

      totalRecaudadoCapital += capital;
      totalRecaudadoIntereses += interes;
      dineroEnCalle -= capital;
      if (dineroEnCalle < 0) dineroEnCalle = 0;
      capitalDisponible += capital + interes;
    } else if (tipo == "interes") {
      totalRecaudadoIntereses += monto;
      capitalDisponible += monto;
    } else if (tipo == "abono_capital") {
      final double capital = capitalPart != 0 ? capitalPart : monto;
      totalRecaudadoCapital += capital;
      dineroEnCalle -= capital;
      if (dineroEnCalle < 0) dineroEnCalle = 0;
      capitalDisponible += capital;
    }

    await resumenRef.update({
      "total_recaudado_capital": totalRecaudadoCapital,
      "total_recaudado_intereses": totalRecaudadoIntereses,
      "dinero_en_calle": dineroEnCalle,
      "capital_disponible": capitalDisponible,
      "actualizado_en": FieldValue.serverTimestamp(),
    });
  }

  Future<void> _pagarCuota(
      String cuotaId, double montoCuota, int numeroCuota) async {
    final prestamoId = prestamo['id'];
    final prestamoRef =
    FirebaseFirestore.instance.collection("prestamos").doc(prestamoId);

    final double saldoCapital =
    (prestamo['saldoCapital'] ?? prestamo['monto']).toDouble();

    double nuevoSaldo = saldoCapital;

    double interesCuota = 0;
    double abonoCapital = 0;

    if (!_soloIntereses) {
      interesCuota = saldoCapital *
          ((prestamo['porcentajeInteres'] ?? 0).toDouble() / 100);
      abonoCapital = (montoCuota - interesCuota).clamp(0, montoCuota);
      nuevoSaldo = (saldoCapital - abonoCapital);
      if (nuevoSaldo < 0) nuevoSaldo = 0;
      await prestamoRef.update({"saldoCapital": nuevoSaldo});
    } else {
      interesCuota = montoCuota;
      abonoCapital = 0;
    }

    await prestamoRef.collection("pagos").doc(cuotaId).update({"estado": "pagado"});

    await prestamoRef.collection("abonos").add({
      "monto": montoCuota,
      "fecha": DateTime.now(),
      "cuota": numeroCuota,
      "tipo": _soloIntereses ? "interes" : "capital+interes",
      "capital": abonoCapital,
      "interes": interesCuota,
    });

    await _actualizarResumenFinanciero(montoCuota,
        _soloIntereses ? "interes" : "capital+interes",
        capitalPart: abonoCapital, interesPart: interesCuota);

    setState(() {
      prestamo['saldoCapital'] = nuevoSaldo;
    });

    await _enviarComprobanteWhatsapp(prestamo['nombreCliente'] ?? "Cliente",
        montoCuota, numeroCuota, nuevoSaldo, _soloIntereses);
  }

  Future<void> _recalcularCuotas(double nuevoSaldo) async {
    final pagosRef = FirebaseFirestore.instance
        .collection("prestamos")
        .doc(prestamo['id'])
        .collection("pagos");

    final snapshot = await pagosRef.where("estado", isEqualTo: "pendiente").get();

    final double porcentaje = (prestamo['porcentajeInteres'] ?? 0).toDouble();
    final ahora = DateTime.now();

    final cuotasFuturas = snapshot.docs.where((doc) {
      final fecha = (doc['fechaVencimiento'] as Timestamp).toDate();
      return fecha.isAfter(ahora);
    }).toList();

    final int cuotasRestantes = cuotasFuturas.length;

    for (var doc in cuotasFuturas) {
      double nuevoMonto;
      if (_soloIntereses) {
        nuevoMonto = nuevoSaldo * (porcentaje / 100);
      } else {
        final double total = nuevoSaldo + (nuevoSaldo * (porcentaje / 100));
        nuevoMonto = cuotasRestantes > 0 ? total / cuotasRestantes : 0;
      }

      await pagosRef.doc(doc.id).update({"monto": nuevoMonto});
    }
  }

  Future<void> _hacerAbono(BuildContext context) async {
    if (_estaPagado) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ El cliente ya pagó todo.")),
      );
      return;
    }

    final controller = TextEditingController();
    final abono = await showDialog<double>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Abonar capital"),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText:
            "Monto a abonar (máx. ${NumberFormat.currency(locale: 'es_CO', symbol: '\$', decimalDigits: 0).format((prestamo['saldoCapital'] ?? prestamo['monto']).toDouble())})",
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancelar")),
          ElevatedButton(
              onPressed: () {
                final value = double.tryParse(controller.text) ?? 0;
                Navigator.pop(context, value);
              },
              child: const Text("Aceptar")),
        ],
      ),
    );

    if (abono != null && abono > 0) {
      final prestamoId = prestamo['id'];
      final double saldoActual = (prestamo['saldoCapital'] ?? prestamo['monto']).toDouble();

      double montoAbono = abono;
      if (abono > saldoActual) {
        montoAbono = saldoActual;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "⚠️ El monto ingresado excede la deuda. Se registró solo el saldo restante: ${NumberFormat.currency(locale: 'es_CO', symbol: '\$', decimalDigits: 0).format(montoAbono)}",
            ),
          ),
        );
      }

      double nuevoSaldo = saldoActual - montoAbono;

      await FirebaseFirestore.instance
          .collection("prestamos")
          .doc(prestamoId)
          .collection("abonos")
          .add({
        "monto": montoAbono,
        "fecha": DateTime.now(),
        "tipo": "abono_capital",
        "capital": montoAbono,
      });

      await FirebaseFirestore.instance.collection("prestamos").doc(prestamoId).update({
        "saldoCapital": nuevoSaldo,
        "estado": nuevoSaldo <= 0 ? "pagado" : "activo"
      });

      await _actualizarResumenFinanciero(montoAbono, "abono_capital", capitalPart: montoAbono);

      setState(() {
        prestamo['saldoCapital'] = nuevoSaldo;
      });

      await _recalcularCuotas(nuevoSaldo);

      if (nuevoSaldo <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("🎉 El cliente ya pagó todo su préstamo.")),
        );
      }
    }
  }

  Future<void> _eliminarPrestamo() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Confirmar eliminación"),
        content: const Text(
            "⚠️ Esta acción eliminará el préstamo y todos sus registros. ¿Deseas continuar?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancelar")),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text("Eliminar")),
        ],
      ),
    );

    if (confirmar != true) return;

    final prestamoId = prestamo['id'];
    final prestamoRef = FirebaseFirestore.instance.collection("prestamos").doc(prestamoId);

    final pagos = await prestamoRef.collection("pagos").get();
    for (var doc in pagos.docs) {
      await doc.reference.delete();
    }

    final abonos = await prestamoRef.collection("abonos").get();
    for (var doc in abonos.docs) {
      await doc.reference.delete();
    }

    await prestamoRef.delete();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ Préstamo eliminado correctamente")),
      );
      Navigator.pop(context);
    }
  }

  Future<void> _enviarComprobanteWhatsapp(
      String cliente, double monto, int cuota, double saldo, bool soloInteres) async {
    final telefono = prestamo['telefono']?.toString() ?? '';

    if (telefono.isEmpty || telefono == 'Sin teléfono') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("❌ El cliente no tiene número de WhatsApp"),
      ));
      return;
    }

    // 🔧 Normalizar teléfono: quitar símbolos y asegurar prefijo 57
    String telefonoLimpio = telefono.replaceAll(RegExp(r'[^0-9]'), '');
    if (!telefonoLimpio.startsWith('57')) {
      telefonoLimpio = '57$telefonoLimpio';
    }

    final mensaje = "Hola $cliente,\n"
        "Se ha registrado tu pago:\n\n"
        "📌 Cuota: $cuota\n"
        "💰 Monto: ${NumberFormat.currency(locale: 'es_CO', symbol: '\$', decimalDigits: 0).format(monto)}\n"
        "${soloInteres ? '🔹 Pago de intereses' : '🔹 Capital + Intereses'}\n"
        "Restante Capital: ${NumberFormat.currency(locale: 'es_CO', symbol: '\$', decimalDigits: 0).format(saldo)}";

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Confirmar envío"),
        content: Text("¿Deseas enviar el comprobante por WhatsApp a $cliente?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("No")),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Sí")),
        ],
      ),
    );

    if (confirmar != true) return;

    final url = Uri.parse(
        "https://wa.me/$telefonoLimpio?text=${Uri.encodeComponent(mensaje)}");

    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("❌ Este número no tiene WhatsApp"),
      ));
    }
  }


  @override
  Widget build(BuildContext context) {
    final formatter = NumberFormat.currency(locale: 'es_CO', symbol: '\$', decimalDigits: 0);

    final String nombre = prestamo['nombreCliente'] ?? 'Sin nombre';
    final String direccion = prestamo['direccion'] ?? 'Sin dirección';
    final String telefono = prestamo['telefono']?.toString() ?? 'Sin teléfono';

    final double montoPrestado = (prestamo['monto'] ?? 0).toDouble();
    final double intereses = (prestamo['porcentajeInteres'] ?? 0).toDouble();
    final int cuotas = (prestamo['cuotas'] ?? 0).toInt();

    final double restante = (prestamo['saldoCapital'] ?? montoPrestado).toDouble();
    final double totalPagar = _soloIntereses
        ? (restante * (intereses / 100))
        : (restante + (restante * intereses / 100));

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text('Cliente: $nombre'),
        backgroundColor: Colors.grey[900],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _eliminarPrestamo,
            icon: const Icon(Icons.delete, color: Colors.redAccent),
            tooltip: "Eliminar préstamo",
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              color: Colors.grey[850],
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("📞 $telefono", style: const TextStyle(color: Colors.white70)),
                    Text("📍 $direccion", style: const TextStyle(color: Colors.white70)),
                    const Divider(color: Colors.white24),
                    Text("Monto prestado: ${formatter.format(montoPrestado)}",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    Text("Interés: ${intereses.toStringAsFixed(2)}%", style: const TextStyle(color: Colors.white)),
                    Text("Cuotas: ${_soloIntereses ? 'Intereses indefinidos' : cuotas}",
                        style: const TextStyle(color: Colors.white)),
                    Text("Total a pagar: ${formatter.format(totalPagar)}", style: const TextStyle(color: Colors.white)),
                    const SizedBox(height: 8),
                    Text("Restante: ${formatter.format(restante)}",
                        style: TextStyle(
                          color: restante > 0 ? Colors.orangeAccent : Colors.greenAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        )),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  onPressed: () async {
                    if (direccion.isNotEmpty && direccion != 'Sin dirección') {
                      final Uri url = Uri.parse("https://www.google.com/maps/search/?api=1&query=$direccion");
                      if (await canLaunchUrl(url)) {
                        await launchUrl(url, mode: LaunchMode.externalApplication);
                      }
                    }
                  },
                  icon: const Icon(Icons.map, color: Colors.white),
                  label: const Text("Ver ruta", style: TextStyle(color: Colors.white)),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent),
                  onPressed: () => _hacerAbono(context),
                  icon: const Icon(Icons.attach_money, color: Colors.white),
                  label: const Text("Abonar capital", style: TextStyle(color: Colors.white)),
                ),
              ],
            ),

            const SizedBox(height: 24),
            Text("📆 Fechas de pago",
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(12)),
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection("prestamos")
                    .doc(prestamo['id'])
                    .collection("pagos")
                    .orderBy("fechaVencimiento")
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator(color: Colors.white));
                  }

                  final pagos = snapshot.data!.docs;
                  if (pagos.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text("No hay pagos registrados", style: TextStyle(color: Colors.white70)),
                    );
                  }

                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: pagos.length,
                    itemBuilder: (context, index) {
                      final doc = pagos[index];
                      final numero = doc['numeroCuota'];
                      final monto = (doc['monto'] ?? 0).toDouble();
                      final estado = doc['estado'] ?? "pendiente";
                      final fecha = (doc['fechaVencimiento'] as Timestamp).toDate();

                      return ListTile(
                        leading: const Icon(Icons.calendar_today, color: Colors.orangeAccent),
                        title: Text("Cuota $numero - ${DateFormat('dd/MM/yyyy').format(fecha)}",
                            style: const TextStyle(color: Colors.white)),
                        subtitle: Text("Monto: ${formatter.format(monto)}", style: const TextStyle(color: Colors.white70)),
                        trailing: estado == "pagado"
                            ? const Text("Bien pagado",
                            style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold))
                            : Text(
                          fecha.isBefore(DateTime.now()) ? "Atrasado" : "Pendiente",
                          style: TextStyle(
                            color: fecha.isBefore(DateTime.now()) ? Colors.redAccent : Colors.orangeAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onTap: estado != "pagado" ? () => _pagarCuota(doc.id, monto, numero) : null,
                      );
                    },
                  );
                },
              ),
            ),

            const SizedBox(height: 16),

            Text("🧾 Historial de abonos",
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(12)),
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('prestamos')
                    .doc(prestamo['id'])
                    .collection('abonos')
                    .orderBy('fecha', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator(color: Colors.white));
                  }

                  final abonos = snapshot.data!.docs;
                  if (abonos.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text("No hay abonos registrados", style: TextStyle(color: Colors.white70)),
                    );
                  }

                  final abonosCapital = abonos.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return (data['tipo'] ?? '') == 'abono_capital';
                  }).toList();

                  if (abonosCapital.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text("No hay abonos a capital registrados", style: TextStyle(color: Colors.white70)),
                    );
                  }

                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: abonosCapital.length,
                    itemBuilder: (context, index) {
                      final doc = abonosCapital[index].data() as Map<String, dynamic>;
                      final monto = (doc['monto'] ?? 0).toDouble();
                      final fecha = (doc['fecha'] as Timestamp).toDate();

                      return ListTile(
                        leading: const Icon(Icons.payments, color: Colors.greenAccent),
                        title: Text(DateFormat('dd/MM/yyyy – HH:mm').format(fecha),
                            style: const TextStyle(color: Colors.white)),
                        subtitle: Text("Abono a capital • ${formatter.format(monto)}",
                            style: const TextStyle(color: Colors.white70)),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
