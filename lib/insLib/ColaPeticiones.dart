import 'dart:async';

import 'package:http/http.dart' as http;

class _TrabajoRed {
  final String id;
  final int album;
  final int prioridad;
  final int orden;
  final Completer<void> completado = Completer<void>();

  _TrabajoRed(this.id, this.album, this.prioridad, this.orden);
}

// La cola vive mientras vive la aplicación, aunque se cierre RedView.
class ColaPeticiones {
  ColaPeticiones._();

  static final ColaPeticiones instancia = ColaPeticiones._();

  final http.Client _cliente = http.Client();
  final List<_TrabajoRed> _pendientes = [];
  final List<String> historial = [];
  final StreamController<String> _eventos = StreamController.broadcast();
  int _orden = 0;
  int _usuariosSeguidos = 0;
  bool _procesando = false;

  Stream<String> get eventos => _eventos.stream;

  void demostrarPrioridad() {
    final tareas = <Future<void>>[];
    // Se encolan primero las tareas de fondo, pero tienen prioridad menor.
    for (var album = 1; album <= 5; album++) {
      tareas.add(_encolar('fondo-$album', album, 1));
    }
    tareas.add(_encolar('usuario', 20, 0));
    unawaited(Future.wait<void>(tareas).then((_) {}));
  }

  // Estas tareas no se cancelan cuando la pantalla que las inició se cierra.
  void iniciarSincronizacionFondo() {
    for (var album = 6; album <= 15; album++) {
      unawaited(_encolar('sync-$album', album, 1));
    }
  }

  // Deja pasar una tarea de fondo como máximo tras tres tareas de usuario.
  void demostrarEquidad() {
    final tareas = <Future<void>>[];
    for (var album = 1; album <= 3; album++) {
      tareas.add(_encolar('equidad-fondo-$album', album, 1));
    }
    for (var album = 16; album <= 25; album++) {
      tareas.add(_encolar('equidad-usuario-$album', album, 0));
    }
    unawaited(Future.wait<void>(tareas));
  }

  Future<void> _encolar(String id, int album, int prioridad) {
    final trabajo = _TrabajoRed(id, album, prioridad, _orden++);
    _pendientes.add(trabajo);
    _registrar('${_hora()} id=$id estado=queued prioridad=$prioridad');

    if (!_procesando) {
      _procesando = true;
      scheduleMicrotask(_procesar);
    }
    return trabajo.completado.future;
  }

  Future<void> _procesar() async {
    while (_pendientes.isNotEmpty) {
      _pendientes.sort((a, b) {
        final porPrioridad = a.prioridad.compareTo(b.prioridad);
        return porPrioridad != 0 ? porPrioridad : a.orden.compareTo(b.orden);
      });
      // Cada tres trabajos de usuario, damos paso al fondo para evitar inanición.
      final hayFondo = _pendientes.any((trabajo) => trabajo.prioridad > 0);
      final indiceFondo = _pendientes.indexWhere(
        (trabajo) => trabajo.prioridad > 0,
      );
      final indice = hayFondo && _usuariosSeguidos >= 3 ? indiceFondo : 0;
      final trabajo = _pendientes.removeAt(indice);
      if (trabajo.prioridad == 0) {
        _usuariosSeguidos++;
      } else {
        _usuariosSeguidos = 0;
      }
      _registrar('${_hora()} id=${trabajo.id} estado=running');
      try {
        final respuesta = await _cliente.get(
          Uri.parse(
            'https://jsonplaceholder.typicode.com/albums/${trabajo.album}/photos',
          ),
        );
        final estado = respuesta.statusCode == 200 ? 'done' : 'failed';
        _registrar(
          '${_hora()} id=${trabajo.id} estado=$estado '
          'status=${respuesta.statusCode}',
        );
        trabajo.completado.complete();
      } catch (error) {
        _registrar('${_hora()} id=${trabajo.id} estado=failed error=$error');
        trabajo.completado.complete();
      }
    }
    _procesando = false;
    _usuariosSeguidos = 0;
  }

  void _registrar(String mensaje) {
    historial.add(mensaje);
    _eventos.add(mensaje);
  }

  String _hora() => DateTime.now().toIso8601String();
}
