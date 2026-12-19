import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<String> recibir(StreamIterator<dynamic> mensajes) async {
  if (!await mensajes.moveNext().timeout(const Duration(seconds: 10))) {
    throw StateError('El servidor cerró la conexión.');
  }
  return jsonDecode(mensajes.current as String)['contenido'] as String;
}

Future<void> main() async {
  const direccion = 'ws://127.0.0.1:8085';
  WebSocket? primero;
  WebSocket? segundo;
  WebSocket? reconectado;
  try {
    primero = await WebSocket.connect(direccion).timeout(const Duration(seconds: 10));
    segundo = await WebSocket.connect(direccion).timeout(const Duration(seconds: 10));
    final mensajesA = StreamIterator<dynamic>(primero);
    final mensajesB = StreamIterator<dynamic>(segundo);
    final lecturaA = recibir(mensajesA);
    final lecturaB = recibir(mensajesB);
    primero.add('Mensaje simultáneo');
    final recibidos = await Future.wait([lecturaA, lecturaB]);
    if (recibidos.any((texto) => texto != 'Mensaje simultáneo')) {
      throw StateError('Los clientes recibieron mensajes distintos.');
    }
    print('Dos clientes recibieron: ${recibidos.first}');

    await segundo.close();
    reconectado = await WebSocket.connect(direccion).timeout(const Duration(seconds: 10));
    final mensajesC = StreamIterator<dynamic>(reconectado);
    final lecturaTrasReconectar = recibir(mensajesA);
    final lecturaNuevoCliente = recibir(mensajesC);
    reconectado.add('Mensaje tras reconectar');
    final trasReconectar = await Future.wait([
      lecturaTrasReconectar,
      lecturaNuevoCliente,
    ]);
    if (trasReconectar.any((texto) => texto != 'Mensaje tras reconectar')) {
      throw StateError('No se recibió el mensaje tras reconectar.');
    }
    print('Reconexión verificada: ${trasReconectar.first}');
  } finally {
    await primero?.close();
    await segundo?.close();
    await reconectado?.close();
  }
}
