import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:proyecto1/FbObjects/Perfil.dart';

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

  late final perfiles = FirebaseFirestore.instance
      .collection('Perfiles')
      .withConverter<Perfil>(
    fromFirestore: Perfil.fromFirestore,
    toFirestore: (perfil, _) => perfil.toFirestore(),
  );

  @override
  void initState() {
    super.initState();
    _centrarEnUsuario();
  }

  Future<void> _centrarEnUsuario() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _ponerAviso('Activa la ubicación para mostrar tu posición.');
        return;
      }

      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }

      if (permiso == LocationPermission.denied) {
        _ponerAviso('Has denegado el permiso de ubicación.');
        return;
      }

      if (permiso == LocationPermission.deniedForever) {
        _ponerAviso('Activa el permiso de ubicación desde Ajustes.');
        return;
      }

      final posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      if (!mounted) return;
      setState(() {
        _posicionUsuario = LatLng(posicion.latitude, posicion.longitude);
        _aviso = null;
      });
      _mapController.move(_posicionUsuario!, 15);

      final usuario = FirebaseAuth.instance.currentUser;

      if (usuario != null) {
        try {
          await FirebaseFirestore.instance
              .collection('Perfiles')
              .doc(usuario.uid)
              .set(
            {
              'posicion': GeoPoint(posicion.latitude, posicion.longitude),
              'fechaPosicion': Timestamp.now(),
            },
            SetOptions(merge: true),
          );

          final perfilGuardado = await perfiles.doc(usuario.uid).get();
          final geoPointGuardado = perfilGuardado.data()?.posicion;

          if (geoPointGuardado != null && mounted) {
            final posicionGuardada = LatLng(
              geoPointGuardado.latitude,
              geoPointGuardado.longitude,
            );

            setState(() => _posicionUsuario = posicionGuardada);
            _mapController.move(posicionGuardada, 15);
          }
        } catch (_) {
          _ponerAviso('No se pudo guardar o leer la ubicación del perfil.');
        }
      }

    } catch (_) {
      _ponerAviso('No se pudo obtener tu ubicación. El mapa sigue disponible.');
    } finally {
      if (mounted) setState(() => _cargandoUbicacion = false);
    }
  }

  void _ponerAviso(String aviso) {
    if (mounted) setState(() => _aviso = aviso);
  }

  @override
  Widget build(BuildContext context) {
    final centro = _posicionUsuario ?? _centroMadrid;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: centro,
            initialZoom: _posicionUsuario == null ? 5 : 15,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.proyecto1.proyecto1',
            ),
            if (_posicionUsuario case final posicion?)
              MarkerLayer(
                markers: [
                  Marker(
                    point: posicion,
                    width: 44,
                    height: 44,
                    child: const Icon(
                      Icons.my_location,
                      color: Colors.blue,
                      size: 36,
                    ),
                  ),
                ],
              ),
            RichAttributionWidget(
              alignment: AttributionAlignment.bottomRight,
              attributions: [
                TextSourceAttribution('© OpenStreetMap contributors'),
              ],
            ),
          ],
        ),
        if (_aviso case final aviso?)
          Positioned(
            top: 12,
            left: 12,
            right: 68,
            child: Material(
              elevation: 2,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(aviso),
              ),
            ),
          ),
        Positioned(
          top: 12,
          right: 12,
          child: FloatingActionButton.small(
            heroTag: 'centrar_mapa',
            tooltip: 'Centrar en mi ubicación',
            onPressed: _cargandoUbicacion ? null : _centrarEnUsuario,
            child: _cargandoUbicacion
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
          ),
        ),
      ],
    );
  }
}
