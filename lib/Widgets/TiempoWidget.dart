import 'package:flutter/material.dart';
import 'package:proyecto1/FbObjects/TiempoActual.dart';
import 'package:proyecto1/insLib/TiempoService.dart';

class TiempoWidget extends StatefulWidget {
  final double latitud;
  final double longitud;

  const TiempoWidget({
    super.key,
    required this.latitud,
    required this.longitud,
  });

  @override
  State<TiempoWidget> createState() => _TiempoWidgetState();
}

class _TiempoWidgetState extends State<TiempoWidget> {
  late Future<TiempoActual?> _consulta;

  @override
  void initState() {
    super.initState();
    _consulta = _consultar();
  }

  Future<TiempoActual?> _consultar() {
    return TiempoService().obtenerTiempo(
      latitud: widget.latitud,
      longitud: widget.longitud,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<TiempoActual?>(
      future: _consulta,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LinearProgressIndicator();
        }

        if (snapshot.hasError) {
          return Column(
            children: [
              const Text('Error al consultar el tiempo'),
              TextButton(
                onPressed: () => setState(() {
                  _consulta = _consultar();
                }),
                child: const Text('Reintentar'),
              ),
            ],
          );
        }

        final tiempo = snapshot.data;

        if (tiempo == null) {
          return const Text('No hay datos meteorológicos');
        }

        return Text('Temperatura actual: ${tiempo.temperatura} °C');
      },
    );
  }
}