import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class WebSocketView extends StatefulWidget {
  const WebSocketView({super.key});

  @override
  State<WebSocketView> createState() => _WebSocketViewState();
}

class _WebSocketViewState extends State<WebSocketView> {
  WebSocketChannel? _canal;
  StreamSubscription<dynamic>? _suscripcion;
  Timer? _reintento;

  final _texto = TextEditingController();
  final _mensajes = <String>[];

  bool _conectado = false;
  bool _cerrado = false;
  int _intento = 0;

  String get _direccion {
    const personalizada = String.fromEnvironment('WS_URL');
    if (personalizada.isNotEmpty) return personalizada;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'ws://10.0.2.2:8085';
    }
    return 'ws://127.0.0.1:8085';
  }

  @override
  void initState() {
    super.initState();
    _conectar();
  }

  Future<void> _conectar() async {
    if (_cerrado) return;
    final intento = ++_intento;

    try {
      final canal = WebSocketChannel.connect(Uri.parse(_direccion));
      _canal = canal;

      _suscripcion = canal.stream.listen(
            (mensaje) {
          if (!mounted || intento != _intento) return;

          final datos = jsonDecode(mensaje as String);
          setState(() {
            _mensajes.insert(0, datos['contenido'].toString());
          });
        },
        onError: (Object error) => _fallo(intento),
        onDone: () => _fallo(intento),
      );

      await canal.ready.timeout(const Duration(seconds: 8));

      if (!mounted || intento != _intento) return;
      setState(() => _conectado = true);
    } catch (_) {
      _fallo(intento);
    }
  }

  Future<void> _cerrarCanal(WebSocketChannel? canal) async {
    try {
      await canal?.sink.close();
    } catch (_) {
      // La conexión puede estar cerrada.
    }
  }

  void _fallo(int intento) {
    if (_cerrado || intento != _intento) return;
    _intento++;

    final canal = _canal;
    _canal = null;
    _suscripcion?.cancel();
    unawaited(_cerrarCanal(canal));

    if (mounted) setState(() => _conectado = false);

    _reintento?.cancel();
    _reintento = Timer(const Duration(seconds: 3), _conectar);
  }

  void _enviar() {
    final mensaje = _texto.text.trim();
    if (!_conectado || mensaje.isEmpty) return;

    _canal?.sink.add(mensaje);
    _texto.clear();
  }

  @override
  void dispose() {
    _cerrado = true;
    _intento++;
    _reintento?.cancel();
    _suscripcion?.cancel();
    unawaited(_cerrarCanal(_canal));
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Canal WebSocket')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(_conectado ? 'Conectado' : 'Desconectado. Reintentando…'),
            TextField(
              controller: _texto,
              decoration: const InputDecoration(labelText: 'Mensaje'),
              onSubmitted: (_) => _enviar(),
            ),
            ElevatedButton(
              onPressed: _conectado ? _enviar : null,
              child: const Text('Enviar'),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: _mensajes.length,
                itemBuilder: (_, i) => ListTile(
                  title: Text(_mensajes[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}