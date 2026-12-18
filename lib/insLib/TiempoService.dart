import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:proyecto1/FbObjects/TiempoActual.dart';

class TiempoService {
  // La URL se recibe al ejecutar Flutter.
  static const String _url = String.fromEnvironment('TIEMPO_API_URL');

  Future<TiempoActual?> obtenerTiempo({
    required double latitud,
    required double longitud,
  }) async {
    if (_url.isEmpty) {
      throw StateError('Falta configurar TIEMPO_API_URL');
    }

    final uri = Uri.parse(_url).replace(
      queryParameters: {
        'latitude': latitud.toString(),
        'longitude': longitud.toString(),
        'current': 'temperature_2m',
      },
    );

    // Una petición inicial y un reintento si falla la conexión.
    for (var intento = 0; intento < 2; intento++) {
      try {
        final respuesta = await http
            .get(uri)
            .timeout(const Duration(seconds: 8));

        if (respuesta.statusCode >= 500 && intento == 0) {
          continue;
        }

        if (respuesta.statusCode != 200) {
          throw Exception('Error HTTP ${respuesta.statusCode}');
        }

        if (respuesta.body.trim().isEmpty) return null;

        final json = jsonDecode(respuesta.body) as Map<String, dynamic>;
        if (json['current'] == null) return null;

        return TiempoActual.fromJson(json);
      } on TimeoutException {
        if (intento == 1) rethrow;
      } on http.ClientException {
        if (intento == 1) rethrow;
      }
    }

    throw Exception('No se pudo consultar el tiempo');
  }
}