import 'package:flutter/material.dart';

class ResumenFinanciero extends StatelessWidget {
  final int totalClientes;
  final double totalPrestado;
  final double totalPagado;
  final double totalPendiente;

  const ResumenFinanciero({
    super.key,
    required this.totalClientes,
    required this.totalPrestado,
    required this.totalPagado,
    required this.totalPendiente,
  });

  @override
  Widget build(BuildContext context) {
    TextStyle titulo = const TextStyle(
      fontSize: 16,
      color: Colors.white,
      fontWeight: FontWeight.bold,
    );

    TextStyle valor = const TextStyle(
      fontSize: 18,
      color: Colors.greenAccent,
      fontWeight: FontWeight.bold,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Resumen Financiero',
            style: TextStyle(fontSize: 22, color: Colors.white, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        _buildItem('Total Clientes', '$totalClientes', titulo, valor),
        _buildItem('Total Prestado', '\$${totalPrestado.toStringAsFixed(2)}', titulo, valor),
        _buildItem('Total Pagado', '\$${totalPagado.toStringAsFixed(2)}', titulo, valor),
        _buildItem('Total Pendiente', '\$${totalPendiente.toStringAsFixed(2)}', titulo, valor),
      ],
    );
  }

  Widget _buildItem(String titulo, String valor, TextStyle tituloStyle, TextStyle valorStyle) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(titulo, style: tituloStyle),
          Text(valor, style: valorStyle),
        ],
      ),
    );
  }
}
