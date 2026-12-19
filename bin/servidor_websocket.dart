import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

Future<void> main() async {
  final clientes = <WebSocketChannel>{};

  final socketHandler = webSocketHandler((socket, _) {
    clientes.add(socket);
    print('Cliente conectado. Total: ${clientes.length}');

    socket.stream.listen(
          (mensaje) {
        final respuesta = jsonEncode({
          'tipo': 'mensaje',
          'contenido': mensaje.toString(),
          'fecha': DateTime.now().toUtc().toIso8601String(),
        });

        for (final cliente in clientes.toList()) {
          cliente.sink.add(respuesta);
        }
      },
      onDone: () {
        clientes.remove(socket);
        print('Cliente desconectado. Total: ${clientes.length}');
      },
      onError: (Object error) {
        clientes.remove(socket);
        print('Error de conexión: $error');
      },
    );
  });

  final server = await shelf_io.serve(
        (Request request) {
      if (request.url.path == 'salud') {
        return Response.ok(
          '{"estado":"ok"}',
          headers: {'content-type': 'application/json'},
        );
      }
      return socketHandler(request);
    },
    '127.0.0.1',
    8085,
  );

  print('WebSocket disponible en ws://${server.address.host}:${server.port}');
  print('Salud disponible en http://127.0.0.1:8085/salud');
}