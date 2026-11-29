import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:http/http.dart' as http;
import 'package:proyecto1/FbObjects/FotoRemota.dart';

typedef RegistroRed = void Function(String mensaje);

// Guarda las fotos y los tiempos de descarga y conversión por separado.
class ResultadoFotos {
  final List<FotoRemota> fotos;
  final Duration tiempoHttp;
  final Duration tiempoJson;

  ResultadoFotos({
    required this.fotos,
    required this.tiempoHttp,
    required this.tiempoJson,
  });
}

class ResultadoLote {
  final int concurrencia;
  final int fotos;
  final int correctas;
  final int fallidas;
  final Duration tiempo;

  ResultadoLote({
    required this.concurrencia,
    required this.fotos,
    required this.correctas,
    required this.fallidas,
    required this.tiempo,
  });
}

class ResultadoDuplicados {
  final int rondas;
  final int peticionesSinProteccion;
  final int peticionesCompartidas;

  ResultadoDuplicados({
    required this.rondas,
    required this.peticionesSinProteccion,
    required this.peticionesCompartidas,
  });
}

class RedService {
  final http.Client _cliente = http.Client();
  final Map<String, Future<List<FotoRemota>>> _peticionesEnCurso = {};
  int _peticionesHttp = 0;

  int get peticionesHttp => _peticionesHttp;

  Future<ResultadoFotos> obtenerFotos({bool usarIsolate = true}) async {
    final cronometroHttp = Stopwatch()..start();
    final respuesta = await _cliente.get(
      Uri.parse('https://jsonplaceholder.typicode.com/photos'),
    );
    cronometroHttp.stop();
    _peticionesHttp++;

    if (respuesta.statusCode != 200) {
      throw Exception('Error HTTP: ${respuesta.statusCode}');
    }

    final cronometroJson = Stopwatch()..start();
    // await sirve para la red; Isolate.run separa el trabajo de CPU del JSON.
    final fotos = usarIsolate
        ? await Isolate.run(() => decodificarFotos(respuesta.body))
        : decodificarFotos(respuesta.body);
    cronometroJson.stop();

    return ResultadoFotos(
      fotos: fotos,
      tiempoHttp: cronometroHttp.elapsed,
      tiempoJson: cronometroJson.elapsed,
    );
  }

  // Dos llamadas al mismo álbum permiten medir duplicados antes y después.
  Future<int> probarDuplicado({
    required bool deduplicar,
    RegistroRed? registrar,
  }) async {
    final antes = _peticionesHttp;
    await Future.wait([
      _obtenerAlbum(1, deduplicar: deduplicar),
      _obtenerAlbum(1, deduplicar: deduplicar),
    ]);
    final ejecutadas = _peticionesHttp - antes;
    registrar?.call(
      '${_hora()} id=duplicado deduplicar=$deduplicar '
      'peticionesEjecutadas=$ejecutadas',
    );
    return ejecutadas;
  }

  // Repite cada caso 100 veces para comparar los recuentos que pide la actividad.
  Future<ResultadoDuplicados> probarDuplicados100({
    RegistroRed? registrar,
  }) async {
    final inicioSinProteccion = _peticionesHttp;
    for (var inicio = 0; inicio < 100; inicio += 5) {
      final pruebas = <Future<void>>[];
      for (var ronda = inicio; ronda < inicio + 5; ronda++) {
        final album = ronda + 1;
        pruebas.add(() async {
          await Future.wait([
            _obtenerAlbum(album, deduplicar: false),
            _obtenerAlbum(album, deduplicar: false),
          ]);
        }());
      }
      await Future.wait(pruebas);
      registrar?.call(
        '${_hora()} id=duplicados-100 modo=sin-proteccion '
        'progreso=${inicio + 5}/100',
      );
    }
    final peticionesSinProteccion = _peticionesHttp - inicioSinProteccion;

    final inicioCompartidas = _peticionesHttp;
    for (var inicio = 0; inicio < 100; inicio += 5) {
      final pruebas = <Future<void>>[];
      for (var ronda = inicio; ronda < inicio + 5; ronda++) {
        final album = ronda + 1;
        pruebas.add(() async {
          await Future.wait([
            _obtenerAlbum(album, deduplicar: true),
            _obtenerAlbum(album, deduplicar: true),
          ]);
        }());
      }
      await Future.wait(pruebas);
      registrar?.call(
        '${_hora()} id=duplicados-100 modo=compartido '
        'progreso=${inicio + 5}/100',
      );
    }
    final peticionesCompartidas = _peticionesHttp - inicioCompartidas;

    registrar?.call(
      '${_hora()} id=duplicados-100 rondasPorModo=100 '
      'peticionesSin=$peticionesSinProteccion '
      'peticionesCompartidas=$peticionesCompartidas',
    );
    return ResultadoDuplicados(
      rondas: 100,
      peticionesSinProteccion: peticionesSinProteccion,
      peticionesCompartidas: peticionesCompartidas,
    );
  }

  Future<List<FotoRemota>> _obtenerAlbum(
    int albumId, {
    required bool deduplicar,
  }) async {
    final uri = Uri.parse(
      'https://jsonplaceholder.typicode.com/albums/$albumId/photos',
    );
    final clave = uri.toString();
    if (deduplicar && _peticionesEnCurso.containsKey(clave)) {
      return _peticionesEnCurso[clave]!;
    }

    final peticion = _descargarFotos(uri);
    if (!deduplicar) return peticion;

    _peticionesEnCurso[clave] = peticion;
    try {
      return await peticion;
    } finally {
      _peticionesEnCurso.remove(clave);
    }
  }

  Future<List<FotoRemota>> _descargarFotos(Uri uri) async {
    final respuesta = await _cliente.get(uri);
    _peticionesHttp++;
    if (respuesta.statusCode != 200) {
      throw Exception('Error HTTP: ${respuesta.statusCode}');
    }
    return decodificarFotos(respuesta.body);
  }

  // Pool de K trabajadores: limita cuántas peticiones se ejecutan a la vez.
  Future<ResultadoLote> cargarLote({
    required int k,
    required RegistroRed registrar,
  }) async {
    final cronometro = Stopwatch()..start();
    final albumes = List<int>.generate(20, (indice) => indice + 1);
    var siguiente = 0;
    var fotos = 0;
    var correctas = 0;
    var fallidas = 0;

    Future<void> trabajador() async {
      while (true) {
        final indice = siguiente++;
        if (indice >= albumes.length) return;
        final album = albumes[indice];
        final id = 'album-$album';
        registrar('${_hora()} id=$id estado=queued');
        var intento = 0;

        while (intento < 3) {
          registrar('${_hora()} id=$id estado=running intento=${intento + 1}');
          try {
            final respuesta = await _cliente.get(
              Uri.parse(
                'https://jsonplaceholder.typicode.com/albums/$album/photos',
              ),
            );
            _peticionesHttp++;

            if (respuesta.statusCode != 200) {
              throw Exception('HTTP ${respuesta.statusCode}');
            }

            fotos += decodificarFotos(respuesta.body).length;
            correctas++;
            registrar('${_hora()} id=$id estado=done status=200');
            break;
          } catch (error) {
            registrar('${_hora()} id=$id estado=failed error=$error');
            intento++;
            if (intento < 3) {
              final espera = 250 * intento;
              registrar('${_hora()} id=$id estado=retry esperaMs=$espera');
              await Future.delayed(Duration(milliseconds: espera));
            } else {
              fallidas++;
            }
          }
        }
      }
    }

    await Future.wait(
      List.generate(k.clamp(1, 20).toInt(), (_) => trabajador()),
    );
    cronometro.stop();

    return ResultadoLote(
      concurrencia: k,
      fotos: fotos,
      correctas: correctas,
      fallidas: fallidas,
      tiempo: cronometro.elapsed,
    );
  }

  // Ruta inexistente: fuerza un HTTP 404 y muestra reintentos con espera creciente.
  Future<void> provocarFallo({required RegistroRed registrar}) async {
    for (var intento = 1; intento <= 3; intento++) {
      registrar(
        '${_hora()} id=fallo-controlado estado=running intento=$intento',
      );
      var estado = 'sin respuesta';
      try {
        final respuesta = await _cliente.get(
          Uri.parse('https://jsonplaceholder.typicode.com/ut02-no-existe'),
        );
        _peticionesHttp++;
        estado = 'status=${respuesta.statusCode}';
      } catch (error) {
        estado = 'error=$error';
      }
      registrar('${_hora()} id=fallo-controlado estado=failed $estado');
      if (intento < 3) {
        final espera = 250 * intento;
        registrar(
          '${_hora()} id=fallo-controlado estado=retry esperaMs=$espera',
        );
        await Future.delayed(Duration(milliseconds: espera));
      }
    }
  }

  String _hora() => DateTime.now().toIso8601String();

  void cerrar() {
    _cliente.close();
  }
}

// Función de nivel superior para que pueda ejecutarse también en Isolate.run.
List<FotoRemota> decodificarFotos(String textoJson) {
  final datos = jsonDecode(textoJson) as List<dynamic>;
  return datos.map((dato) {
    return FotoRemota.fromJson(Map<String, dynamic>.from(dato as Map));
  }).toList();
}
