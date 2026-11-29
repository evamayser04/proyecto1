import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:proyecto1/insLib/ColaPeticiones.dart';
import 'package:proyecto1/insLib/RedService.dart';

class RedView extends StatefulWidget {
  const RedView({super.key});

  @override
  State<RedView> createState() => _RedViewState();
}

class _RedViewState extends State<RedView> {
  final RedService _servicio = RedService();
  final ColaPeticiones _cola = ColaPeticiones.instancia;
  late final StreamSubscription<String> _suscripcion;

  ResultadoFotos? _resultado;
  String? _mensaje;
  bool _cargando = false;
  final List<String> _trazas = [];

  @override
  void initState() {
    super.initState();
    _trazas.addAll(_cola.historial);
    _suscripcion = _cola.eventos.listen((evento) {
      if (mounted) setState(() => _trazas.add(evento));
    });
  }

  void _registrar(String texto) {
    if (mounted) setState(() => _trazas.add(texto));
  }

  Future<void> _cargarFotos({required bool usarIsolate}) async {
    setState(() {
      _cargando = true;
      _mensaje = usarIsolate ? 'Parseando con Isolate.run…' : 'Parseando JSON…';
    });
    try {
      final resultado = await _servicio.obtenerFotos(usarIsolate: usarIsolate);
      if (!mounted) return;
      setState(() {
        _resultado = resultado;
        _mensaje = 'Conversión terminada.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _mensaje = 'Error al cargar: $error');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _cargarLote(int k) async {
    setState(() {
      _cargando = true;
      _mensaje = 'Consultando 20 álbumes con K=$k…';
    });
    try {
      final resultado = await _servicio.cargarLote(k: k, registrar: _registrar);
      if (!mounted) return;
      setState(() {
        _mensaje =
            'K=${resultado.concurrencia}: '
            '${resultado.correctas} correctas, ${resultado.fallidas} fallidas, '
            '${resultado.fotos} fotos, ${resultado.tiempo.inMilliseconds} ms.';
      });
    } catch (error) {
      if (mounted) setState(() => _mensaje = 'Error en el lote: $error');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _probarDuplicado(bool deduplicar) async {
    setState(() {
      _cargando = true;
      _mensaje = 'Lanzando dos llamadas simultáneas al mismo álbum…';
    });
    try {
      final ejecutadas = await _servicio.probarDuplicado(
        deduplicar: deduplicar,
        registrar: _registrar,
      );
      if (mounted) {
        setState(() => _mensaje = 'Peticiones HTTP reales: $ejecutadas.');
      }
    } catch (error) {
      if (mounted) setState(() => _mensaje = 'Error en duplicados: $error');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _probarDuplicados100() async {
    setState(() {
      _cargando = true;
      _mensaje = 'Ejecutando 100 comparaciones; pueden tardar unos segundos…';
    });
    try {
      final resultado = await _servicio.probarDuplicados100(
        registrar: _registrar,
      );
      if (mounted) {
        setState(() {
          _mensaje =
              '100 rondas: ${resultado.peticionesSinProteccion} HTTP '
              'sin protección y ${resultado.peticionesCompartidas} compartidas.';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _mensaje = 'Error en las 100 rondas: $error');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _probarFallo() async {
    setState(() {
      _cargando = true;
      _mensaje = 'Solicitando una ruta inexistente para provocar un 404…';
    });
    try {
      await _servicio.provocarFallo(registrar: _registrar);
      if (mounted) setState(() => _mensaje = 'Fallo y reintentos registrados.');
    } catch (error) {
      if (mounted) setState(() => _mensaje = 'Error de red: $error');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  void _salirMientrasSincroniza() {
    _cola.iniciarSincronizacionFondo();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sincronización iniciada; continúa en segundo plano.'),
      ),
    );
    // La cola es de aplicación, por eso sigue aunque se cierre esta pantalla.
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  void dispose() {
    unawaited(_suscripcion.cancel());
    _servicio.cerrar();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('UT02 · Peticiones e isolates')),
      body: Column(
        children: [
          if (_cargando) const LinearProgressIndicator(),
          if (_mensaje != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(_mensaje!, textAlign: TextAlign.center),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                const Text(
                  'JSON e isolate',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    ElevatedButton(
                      onPressed: _cargando
                          ? null
                          : () => _cargarFotos(usarIsolate: false),
                      child: const Text('JSON normal'),
                    ),
                    ElevatedButton(
                      onPressed: _cargando
                          ? null
                          : () => _cargarFotos(usarIsolate: true),
                      child: const Text('JSON con isolate'),
                    ),
                  ],
                ),
                if (_resultado != null) ...[
                  Text('Fotos: ${_resultado!.fotos.length}'),
                  Text('HTTP: ${_resultado!.tiempoHttp.inMilliseconds} ms'),
                  Text('JSON: ${_resultado!.tiempoJson.inMilliseconds} ms'),
                  Text('Peticiones HTTP totales: ${_servicio.peticionesHttp}'),
                ],
                const Divider(),
                const Text(
                  'Pool concurrente: 20 álbumes',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Wrap(
                  spacing: 6,
                  children: [1, 4, 8, 16].map((k) {
                    return ElevatedButton(
                      onPressed: _cargando ? null : () => _cargarLote(k),
                      child: Text('K=$k'),
                    );
                  }).toList(),
                ),
                ElevatedButton(
                  onPressed: _cargando ? null : _probarFallo,
                  child: const Text('Forzar fallo y registrar reintentos'),
                ),
                const Divider(),
                const Text(
                  'Llamadas duplicadas',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    ElevatedButton(
                      onPressed: _cargando
                          ? null
                          : () => _probarDuplicado(false),
                      child: const Text('Duplicado sin protección'),
                    ),
                    ElevatedButton(
                      onPressed: _cargando
                          ? null
                          : () => _probarDuplicado(true),
                      child: const Text('Duplicado compartido'),
                    ),
                  ],
                ),
                ElevatedButton(
                  onPressed: _cargando ? null : _probarDuplicados100,
                  child: const Text('Comparar duplicados (100 rondas)'),
                ),
                const Divider(),
                const Text(
                  'Prioridades',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ElevatedButton(
                  onPressed: _cola.demostrarPrioridad,
                  child: const Text('Encolar fondo y petición de usuario'),
                ),
                ElevatedButton(
                  onPressed: _cola.demostrarEquidad,
                  child: const Text('Probar equidad de la cola'),
                ),
                ElevatedButton(
                  onPressed: _salirMientrasSincroniza,
                  child: const Text('Iniciar sync y salir de esta pantalla'),
                ),
                const Text(
                  'El fondo avanza como máximo tras tres peticiones de usuario.',
                ),
                const Divider(),
                Text(
                  'Trazas (${_trazas.length})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                ElevatedButton.icon(
                  onPressed: _trazas.isEmpty
                      ? null
                      : () async {
                          await Clipboard.setData(
                            ClipboardData(text: _trazas.join('\n')),
                          );
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Trazas copiadas. Pégalas en docs/ut02/trazas.md.',
                                ),
                              ),
                            );
                          }
                        },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar trazas para el informe'),
                ),
                Container(
                  height: 260,
                  padding: const EdgeInsets.all(8),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: ListView.builder(
                    itemCount: _trazas.length,
                    itemBuilder: (context, index) =>
                        SelectableText(_trazas[index]),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
