import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

class NuevoPrestamoScreen extends StatefulWidget {
  const NuevoPrestamoScreen({super.key});

  @override
  State<NuevoPrestamoScreen> createState() => _NuevoPrestamoScreenState();
}

class _NuevoPrestamoScreenState extends State<NuevoPrestamoScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nombreClienteController = TextEditingController();
  final TextEditingController _telefonoClienteController = TextEditingController();
  final TextEditingController _nombrePrestamistaController = TextEditingController();
  final TextEditingController _direccionController = TextEditingController();
  final TextEditingController _montoController = TextEditingController();
  final TextEditingController _porcentajeController = TextEditingController();
  final TextEditingController _cuotasController = TextEditingController();

  double? _latitud;
  double? _longitud;

  double? _totalAPagar;
  double? _valorCuota;

  String? _rutaSeleccionada;
  String? _tipoPagoSeleccionado;
  String? _modoPagoSeleccionado;

  DateTime? _fechaSeleccionada;

  final List<String> _rutasDisponibles = ['Sur', 'Norte', 'Centro', 'Occidente'];
  final List<String> _tiposPagoDisponibles = ['Diario', 'Quincenal', 'Mensual'];
  final List<String> _modosPagoDisponibles = ['Capital + Intereses', 'Solo Intereses'];

  Map<String, dynamic>? _clienteExistente;
  bool _dialogoMostrado = false;

  @override
  void initState() {
    super.initState();
    _montoController.addListener(_calcularPrestamo);
    _porcentajeController.addListener(_calcularPrestamo);
    _cuotasController.addListener(_calcularPrestamo);
    _telefonoClienteController.addListener(_validarNumeroCliente);
  }

  @override
  void dispose() {
    _nombreClienteController.dispose();
    _telefonoClienteController.dispose();
    _nombrePrestamistaController.dispose();
    _direccionController.dispose();
    _montoController.dispose();
    _porcentajeController.dispose();
    _cuotasController.dispose();
    super.dispose();
  }

  Future<void> _validarNumeroCliente() async {
    final numero = _telefonoClienteController.text.trim();

    if (numero.length >= 10 && !_dialogoMostrado) {
      final query = await FirebaseFirestore.instance
          .collection('prestamos')
          .where('telefono', isEqualTo: numero)
          .where('estado', isEqualTo: 'activo')
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        final data = query.docs.first.data();
        _clienteExistente = data;
        _dialogoMostrado = true;
        _mostrarDialogoCliente(data);
      } else {
        _clienteExistente = null;
        _dialogoMostrado = false;
      }
    }
  }

  /// ✅ Diálogo con solo SÍ o NO (sin WhatsApp)
  void _mostrarDialogoCliente(Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Cliente con préstamo activo"),
          content: Text(
              "El cliente ${data['nombreCliente']} ya tiene un préstamo activo por \$${data['monto']}.\n¿Quieres realizarle otro préstamo?"),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text("NO"),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _cargarDatosCliente(data);
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text("SÍ"),
            ),
          ],
        );
      },
    );
  }

  /// ✅ Carga datos del cliente excepto valores
  void _cargarDatosCliente(Map<String, dynamic> data) {
    setState(() {
      _nombreClienteController.text = data['nombreCliente'] ?? '';
      _telefonoClienteController.text = data['telefono'] ?? '';
      _nombrePrestamistaController.text = data['nombrePrestamista'] ?? '';
      _direccionController.text = data['direccion'] ?? '';
      _rutaSeleccionada = data['ruta'];
      _tipoPagoSeleccionado = data['tipoPago'];
      _modoPagoSeleccionado = data['modoPago'];

      _montoController.clear();
      _porcentajeController.clear();
      _cuotasController.clear();
    });
  }

  Future<void> _obtenerUbicacion() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    if (permission == LocationPermission.deniedForever) return;

    Position position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
    setState(() {
      _latitud = position.latitude;
      _longitud = position.longitude;
    });
  }

  void _calcularPrestamo() {
    final monto = double.tryParse(_montoController.text);
    final porcentaje = double.tryParse(_porcentajeController.text);
    final cuotas = int.tryParse(_cuotasController.text);

    if (monto != null &&
        porcentaje != null &&
        (_modoPagoSeleccionado == 'Solo Intereses' ||
            (cuotas != null && cuotas > 0))) {
      double total;
      double cuota;

      if (_modoPagoSeleccionado == 'Solo Intereses') {
        final interes = monto * (porcentaje / 100);
        total = interes;
        cuota = interes;
      } else {
        final interes = monto * (porcentaje / 100);
        total = monto + interes;
        cuota = total / cuotas!;
      }

      setState(() {
        _totalAPagar = total;
        _valorCuota = cuota;
      });
    } else {
      setState(() {
        _totalAPagar = null;
        _valorCuota = null;
      });
    }
  }

  Future<void> _guardarPrestamo() async {
    if (!_formKey.currentState!.validate() ||
        _rutaSeleccionada == null ||
        _tipoPagoSeleccionado == null ||
        _modoPagoSeleccionado == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('⚠️ Completa todos los campos')),
      );
      return;
    }

    _calcularPrestamo();
    if (_totalAPagar == null || _valorCuota == null) return;

    try {
      final firestore = FirebaseFirestore.instance;
      final monto = double.parse(_montoController.text.trim());

      final prestamosCol = firestore.collection('prestamos');
      final prestamoRef = prestamosCol.doc();
      final prestamoId = prestamoRef.id;

      await prestamoRef.set({
        'clienteId': _telefonoClienteController.text.trim(),
        'nombreCliente': _nombreClienteController.text.trim(),
        'telefono': _telefonoClienteController.text.trim(),
        'nombrePrestamista': _nombrePrestamistaController.text.trim(),
        'direccion': _direccionController.text.trim(),
        'latitud': _latitud ?? '',
        'longitud': _longitud ?? '',
        'monto': monto,
        'porcentajeInteres': double.parse(_porcentajeController.text.trim()),
        'cuotas': _modoPagoSeleccionado == 'Solo Intereses'
            ? 0
            : int.parse(_cuotasController.text.trim()),
        'totalAPagar': _totalAPagar,
        'valorCuota': _valorCuota,
        'ruta': _rutaSeleccionada,
        'tipoPago': _tipoPagoSeleccionado,
        'modoPago': _modoPagoSeleccionado,
        'fechaRegistro': _fechaSeleccionada != null
            ? Timestamp.fromDate(_fechaSeleccionada!)
            : Timestamp.now(),
        'estado': 'activo',
        'saldoCapital': monto,
        'saldoTotal':
        _modoPagoSeleccionado == 'Solo Intereses' ? monto : _totalAPagar,
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Préstamo creado con éxito')),
      );
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("❌ Error: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text("Nuevo Préstamo"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              _campoTexto(_telefonoClienteController,
                  "Número de WhatsApp del Cliente",
                  tipo: TextInputType.phone),
              const SizedBox(height: 10),
              _campoTexto(_nombreClienteController, "Nombre del Cliente"),
              const SizedBox(height: 10),
              _campoTexto(_nombrePrestamistaController,
                  "Nombre del Prestamista o Cobrador"),
              const SizedBox(height: 10),
              _campoTexto(_direccionController, "Dirección manual (opcional)"),
              const SizedBox(height: 10),
              _dropdown("Ruta", _rutasDisponibles, _rutaSeleccionada,
                      (v) => _rutaSeleccionada = v),
              const SizedBox(height: 10),
              _dropdown("Tipo de pago", _tiposPagoDisponibles,
                  _tipoPagoSeleccionado, (v) => _tipoPagoSeleccionado = v),
              const SizedBox(height: 10),
              _dropdown("Modo de pago", _modosPagoDisponibles,
                  _modoPagoSeleccionado, (v) {
                    _modoPagoSeleccionado = v;
                    _calcularPrestamo();
                  }),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _obtenerUbicacion,
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red, foregroundColor: Colors.white),
                child: const Text("📍 Obtener ubicación exacta"),
              ),
              const SizedBox(height: 20),
              _campoTexto(_montoController, "Valor del préstamo",
                  tipo: TextInputType.number),
              const SizedBox(height: 10),
              _campoTexto(_porcentajeController, "Porcentaje de interés",
                  tipo: TextInputType.number),
              const SizedBox(height: 10),
              if (_modoPagoSeleccionado != 'Solo Intereses')
                _campoTexto(_cuotasController, "Número de cuotas",
                    tipo: TextInputType.number),
              const SizedBox(height: 20),
              if (_totalAPagar != null && _valorCuota != null) ...[
                Text("💰 Total a pagar: \$${_totalAPagar!.toStringAsFixed(2)}",
                    style: const TextStyle(color: Colors.green, fontSize: 16)),
                Text("📆 Valor cuota: \$${_valorCuota!.toStringAsFixed(2)}",
                    style: const TextStyle(
                        color: Colors.greenAccent, fontSize: 16)),
                const SizedBox(height: 20),
              ],
              ElevatedButton(
                onPressed: _seleccionarFecha,
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueGrey,
                    foregroundColor: Colors.white),
                child: Text(
                  _fechaSeleccionada == null
                      ? "📅 Seleccionar fecha inicio"
                      : "📅 Fecha: ${_fechaSeleccionada!.day}/${_fechaSeleccionada!.month}/${_fechaSeleccionada!.year}",
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _guardarPrestamo,
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red, foregroundColor: Colors.white),
                child: const Text("💾 Guardar préstamo"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _campoTexto(TextEditingController controller, String label,
      {TextInputType tipo = TextInputType.text}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        controller: controller,
        keyboardType: tipo,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.white70),
          filled: true,
          fillColor: Colors.grey[900],
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        validator: (value) {
          if (_modoPagoSeleccionado == 'Solo Intereses' &&
              controller == _cuotasController) return null;
          return value == null || value.isEmpty
              ? "Este campo es obligatorio"
              : null;
        },
      ),
    );
  }

  Widget _dropdown(String label, List<String> items, String? value,
      Function(String?) onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: DropdownButtonFormField<String>(
        value: value,
        items: items
            .map((item) =>
            DropdownMenuItem<String>(value: item, child: Text(item)))
            .toList(),
        onChanged: (val) => setState(() => onChanged(val)),
        dropdownColor: Colors.grey[900],
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.white70),
          filled: true,
          fillColor: Colors.grey[900],
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        style: const TextStyle(color: Colors.white),
        validator: (value) =>
        value == null ? "Selecciona una opción" : null,
      ),
    );
  }

  Future<void> _seleccionarFecha() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _fechaSeleccionada) {
      setState(() {
        _fechaSeleccionada = picked;
      });
    }
  }
}
