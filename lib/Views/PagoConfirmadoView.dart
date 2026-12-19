import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class PagoConfirmadoView extends StatefulWidget {
  const PagoConfirmadoView({super.key, required this.pagoId});

  final String pagoId;

  @override
  State<PagoConfirmadoView> createState() => _PagoConfirmadoViewState();
}

class _PagoConfirmadoViewState extends State<PagoConfirmadoView> {
  late final Future<DocumentSnapshot<Map<String, dynamic>>> _pago =
      FirebaseFirestore.instance
          .collection('PagosPrueba')
          .doc(widget.pagoId)
          .get();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pago confirmado')),
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: _pago,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final datos = snapshot.data?.data();
          if (snapshot.hasError ||
              datos == null ||
              datos['estado'] != 'pagado') {
            return const Center(child: Text('No se pudo consultar el pago.'));
          }
          final importe = (datos['importe'] as num?)?.toDouble();
          final moneda = (datos['moneda'] as String?)?.toUpperCase() ?? '';
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Tu pago de prueba se ha registrado.'),
                if (importe != null)
                  Text('${(importe / 100).toStringAsFixed(2)} $moneda'),
              ],
            ),
          );
        },
      ),
    );
  }
}
