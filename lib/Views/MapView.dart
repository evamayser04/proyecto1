import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:proyecto1/FbObjects/Elemento.dart';
import 'package:proyecto1/FbObjects/Perfil.dart';
import 'package:proyecto1/Views/ElementoDetailView.dart';

// Isolate que calcula y ordena las distancias sin bloquear la interfaz.
void _workerOrdenarDistancias(List<dynamic> mensaje) {
  final enviar = mensaje[0] as SendPort;
  final latOrigen = mensaje[1] as double;
  final lonOrigen = mensaje[2] as double;
  final puntos = (mensaje[3] as List).cast<List<dynamic>>();
  final resultados = <List<double>>[];
  for (var i = 0; i < puntos.length; i++) {
    final lat = puntos[i][1] as double;
    final lon = puntos[i][2] as double;
    const radioTierra = 6371000.0;
    final dLat = (lat - latOrigen) * math.pi / 180;
    final dLon = (lon - lonOrigen) * math.pi / 180;
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(latOrigen * math.pi / 180) *
            math.cos(lat * math.pi / 180) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final distancia =
        radioTierra * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    resultados.add([puntos[i][0] as double, distancia]);
    if (i % 5 == 0 || i == puntos.length - 1) {
      enviar.send(['progreso', puntos.isEmpty ? 1.0 : (i + 1) / puntos.length]);
    }
  }
  resultados.sort((a, b) => a[1].compareTo(b[1]));
  enviar.send(['resultado', resultados]);
}
// Crea un contador que conserva su valor entre llamadas.
int Function() crearContador() {
  var contador = 0;
  return () => ++contador;
}
class MapView extends StatefulWidget {
  const MapView({super.key});
  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  static const LatLng _centroMadrid = LatLng(40.4168, -3.7038);
  final MapController _mapController = MapController();
  LatLng? _posicionUsuario;
  String? _aviso;
  bool _cargandoUbicacion = true;
  bool _ordenando = false;
  double _progresoOrden = 0;
  List<QueryDocumentSnapshot<Elemento>>? _ordenCercania;
  bool _mapaListo = false;

  CollectionReference<Elemento> get _elementos => FirebaseFirestore.instance
      .collection('Elementos')
      .withConverter<Elemento>(
        fromFirestore: Elemento.fromFirestore,
        toFirestore: (elemento, _) => elemento.toFirestore(),
      );
  CollectionReference<Perfil> get _perfiles => FirebaseFirestore.instance
      .collection('Perfiles')
      .withConverter<Perfil>(
        fromFirestore: Perfil.fromFirestore,
        toFirestore: (perfil, _) => perfil.toFirestore(),
      );

  @override
  void initState() {
    super.initState();
    _obtenerUbicacion();
  }

  Future<void> _obtenerUbicacion() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _ponerAviso('Activa la ubicación para centrar el mapa.');
        return;
      }
      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      if (permiso == LocationPermission.denied ||
          permiso == LocationPermission.deniedForever) {
        _ponerAviso(
          permiso == LocationPermission.deniedForever
              ? 'Activa el permiso de ubicación desde Ajustes.'
              : 'Has denegado el permiso de ubicación.',
        );
        return;
      }
      final posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      final nueva = LatLng(posicion.latitude, posicion.longitude);
      setState(() {
        _posicionUsuario = nueva;
        _aviso = null;
        _ordenCercania = null;
      });
      if (_mapaListo) _mapController.move(nueva, 14);
      final usuario = FirebaseAuth.instance.currentUser;
      if (usuario != null) {
        try {
          await FirebaseFirestore.instance
              .collection('Perfiles')
              .doc(usuario.uid)
              .set({
                'posicion': GeoPoint(posicion.latitude, posicion.longitude),
                'fechaPosicion': Timestamp.now(),
              }, SetOptions(merge: true));
          // Typed Firestore read demonstrates GeoPoint/Timestamp decoding in Perfil.
          final perfilGuardado = await _perfiles.doc(usuario.uid).get();
          final coordenadaGuardada = perfilGuardado.data()?.posicion;
          if (coordenadaGuardada != null && mounted) {
            final coordenada = LatLng(
              coordenadaGuardada.latitude,
              coordenadaGuardada.longitude,
            );
            setState(() => _posicionUsuario = coordenada);
            if (_mapaListo) _mapController.move(coordenada, 14);
          }
        } on FirebaseException {
          _ponerAviso(
            'Ubicación obtenida, pero no se pudo guardar en tu perfil.',
          );
        }
      }
    } on TimeoutException {
      _ponerAviso('La ubicación tardó demasiado. El mapa sigue disponible.');
    } catch (_) {
      _ponerAviso('No se pudo obtener la ubicación. El mapa sigue disponible.');
    } finally {
      if (mounted) setState(() => _cargandoUbicacion = false);
    }
  }

  void _ponerAviso(String aviso) {
    if (mounted && _aviso != aviso) setState(() => _aviso = aviso);
  }

  Future<void> _ordenarCercania(
    List<QueryDocumentSnapshot<Elemento>> docs,
  ) async {
    final origen = _posicionUsuario;
    if (origen == null) {
      _ponerAviso('Primero permite la ubicación para ordenar por cercanía.');
      return;
    }
    final conPosicion = <QueryDocumentSnapshot<Elemento>>[];
    final puntos = <List<dynamic>>[];
    final siguienteIndice = crearContador();
    for (final doc in docs) {
      final punto = doc.data().posicion;
      if (punto != null) {
        conPosicion.add(doc);
        puntos.add([
          (siguienteIndice() - 1).toDouble(),
          punto.latitude,
          punto.longitude,
        ]);
      }
    }
    setState(() {
      _ordenando = true;
      _progresoOrden = 0;
    });
    try {
      List<int> indices;
      if (kIsWeb) {
        // En web se calcula por bloques y se cede tiempo al navegador.
        final valores = <MapEntry<int, double>>[];
        for (var i = 0; i < conPosicion.length; i++) {
          final p = conPosicion[i].data().posicion!;
          valores.add(
            MapEntry(
              i,
              Geolocator.distanceBetween(
                origen.latitude,
                origen.longitude,
                p.latitude,
                p.longitude,
              ),
            ),
          );
          if (i % 10 == 0) {
            if (mounted) {
              setState(
                () => _progresoOrden =
                    (i + 1) / (conPosicion.isEmpty ? 1 : conPosicion.length),
              );
            }
            await Future<void>.delayed(Duration.zero);
          }
        }
        valores.sort((a, b) => a.value.compareTo(b.value));
        indices = valores.map((v) => v.key).toList();
      } else {
        final receive = ReceivePort();
        final done = Completer<List<int>>();
        final sub = receive.listen((dynamic msg) {
          if (msg is! List || msg.isEmpty) return;
          if (msg[0] == 'progreso' && mounted) {
            setState(() => _progresoOrden = msg[1] as double);
          }
          if (msg[0] == 'resultado' && !done.isCompleted) {
            done.complete(
              (msg[1] as List).map<int>((r) => (r as List)[0].toInt()).toList(),
            );
          } else if (msg[0] == 'error' && !done.isCompleted) {
            done.completeError(StateError(msg[1].toString()));
          } else if (msg.length > 1 &&
              msg[0] != 'progreso' &&
              msg[0] != 'resultado' &&
              !done.isCompleted) {
            done.completeError(StateError(msg[0].toString()));
          }
        });
        final isolate = await Isolate.spawn<List<dynamic>>(
          _workerOrdenarDistancias,
          [receive.sendPort, origen.latitude, origen.longitude, puntos],
          onError: receive.sendPort,
        );
        indices = await done.future;
        isolate.kill(priority: Isolate.immediate);
        await sub.cancel();
        receive.close();
      }
      if (mounted) {
        setState(
          () => _ordenCercania = [for (final i in indices) conPosicion[i]],
        );
      }
    } catch (_) {
      _ponerAviso('No se pudo ordenar por distancia.');
    } finally {
      if (mounted) setState(() => _ordenando = false);
    }
  }

  Future<void> _abrirDetalle(Elemento elemento) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ElementoDetailView(elemento: elemento)),
    );
  }

  void _mostrarCercanos(List<QueryDocumentSnapshot<Elemento>> docs) {
    final ordenados =
        _ordenCercania ?? docs.where((d) => d.data().posicion != null).toList();
    final origen = _posicionUsuario;

    // Sumamos las distancias para calcular la media.
    final distanciaTotal = origen == null
        ? 0.0
        : ordenados.fold<double>(0.0, (total, doc) {
      final posicion = doc.data().posicion!;
      return total + Geolocator.distanceBetween(
        origen.latitude,
        origen.longitude,
        posicion.latitude,
        posicion.longitude,
      );
    });

    final distanciaMedia = origen == null || ordenados.isEmpty
        ? null
        : distanciaTotal / ordenados.length;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .6,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Elementos con ubicación más cercanos',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (distanciaMedia != null)
                Text('Distancia media: ${_formatoDistancia(distanciaMedia)}'),
              Expanded(
                child: ordenados.isEmpty
                    ? const Center(
                        child: Text('Todavía no hay elementos geolocalizados'),
                      )
                    : ListView.builder(
                        itemCount: ordenados.length,
                        itemBuilder: (context, i) {
                          final item = ordenados[i].data();
                          final p = item.posicion!;
                          final distancia = _posicionUsuario == null
                              ? null
                              : Geolocator.distanceBetween(
                                  _posicionUsuario!.latitude,
                                  _posicionUsuario!.longitude,
                                  p.latitude,
                                  p.longitude,
                                );
                          return ListTile(
                            title: Text(item.nombre),
                            subtitle: Text(
                              distancia == null
                                  ? 'Ubicación guardada'
                                  : _formatoDistancia(distancia),
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              _abrirDetalle(item);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatoDistancia(double metros) => metros < 1000
      ? '${metros.round()} m de ti'
      : '${(metros / 1000).toStringAsFixed(1)} km de ti';

  @override
  Widget build(BuildContext context) {
    final centro = _posicionUsuario ?? _centroMadrid;
    return Stack(
      children: [
        StreamBuilder<QuerySnapshot<Elemento>>(
          stream: _elementos.where('posicion', isNull: false).snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _ponerAviso(
                  'No se pudieron cargar los elementos del mapa. Revisa las reglas de Firestore.',
                ),
              );
            }
            final docs = snapshot.data?.docs ?? [];
            final docsMarcador = _ordenCercania ?? docs;
            return FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: centro,
                initialZoom: _posicionUsuario == null ? 5 : 14,
                onMapReady: () {
                  _mapaListo = true;
                  if (_posicionUsuario != null) {
                    _mapController.move(_posicionUsuario!, 14);
                  }
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.proyecto1.proyecto1',
                ),
                MarkerLayer(
                  markers: [
                    if (_posicionUsuario != null)
                      Marker(
                        point: _posicionUsuario!,
                        width: 42,
                        height: 42,
                        child: const Icon(
                          Icons.my_location,
                          color: Colors.blue,
                          size: 32,
                        ),
                      ),
                    for (final doc in docsMarcador)
                      if (doc.data().posicion != null)
                        Marker(
                          point: LatLng(
                            doc.data().posicion!.latitude,
                            doc.data().posicion!.longitude,
                          ),
                          width: 46,
                          height: 54,
                          child: Tooltip(
                            message: doc.data().nombre,
                            child: GestureDetector(
                              onTap: () => _abrirDetalle(doc.data()),
                              child: const Icon(
                                Icons.location_on,
                                color: Colors.deepOrange,
                                size: 42,
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
                RichAttributionWidget(
                  alignment: AttributionAlignment.bottomLeft,
                  attributions: const [
                    TextSourceAttribution('© OpenStreetMap contributors'),
                  ],
                ),
              ],
            );
          },
        ),
        if (_aviso != null)
          Positioned(
            top: 12,
            left: 12,
            right: 68,
            child: Material(
              elevation: 2,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(_aviso!),
              ),
            ),
          ),
        Positioned(
          top: 12,
          right: 12,
          child: Column(
            children: [
              FloatingActionButton.small(
                heroTag: 'centrar_mapa',
                tooltip: 'Centrar en mi ubicación',
                onPressed: _cargandoUbicacion ? null : _obtenerUbicacion,
                child: _cargandoUbicacion
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'cercania_mapa',
                tooltip: 'Cerca de mí',
                onPressed: _posicionUsuario == null || _ordenando
                    ? null
                    : () async {
                        final docs = await _elementos
                            .where('posicion', isNull: false)
                            .get();
                        await _ordenarCercania(docs.docs);
                        if (mounted) _mostrarCercanos(docs.docs);
                      },
                child: _ordenando
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          value: _progresoOrden,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.near_me),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
