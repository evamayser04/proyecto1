import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:camera/camera.dart' as cam;
import 'package:proyecto1/FbObjects/Elemento.dart';

const int _limiteFotoBase64 = 300 * 1024;
const int _objetivoFotoComprimida = 210 * 1024;

/// Compresión CPU intensiva fuera del hilo de la interfaz.
Uint8List _comprimirFoto(Uint8List bytes) {
  final decodificada = img.decodeImage(bytes);
  if (decodificada == null) {
    throw const FormatException('Formato de imagen inválido');
  }
  var foto = decodificada;
  if (foto.width > 1280 || foto.height > 1280) {
    foto = img.copyResize(
      foto,
      width: foto.width >= foto.height ? 1280 : null,
      height: foto.height > foto.width ? 1280 : null,
    );
  }
  var calidad = 82;
  var salida = Uint8List.fromList(img.encodeJpg(foto, quality: calidad));
  while (salida.length > _objetivoFotoComprimida && calidad > 32) {
    calidad -= 10;
    salida = Uint8List.fromList(img.encodeJpg(foto, quality: calidad));
  }
  while (salida.length > _objetivoFotoComprimida && foto.width > 320) {
    foto = img.copyResize(foto, width: (foto.width * .8).round());
    salida = Uint8List.fromList(img.encodeJpg(foto, quality: 55));
  }
  if (base64Encode(salida).length >= _limiteFotoBase64) {
    throw const FormatException(
      'La foto no se pudo comprimir por debajo de 300 KB.',
    );
  }
  return salida;
}

class ElementoFormView extends StatefulWidget {
  const ElementoFormView({super.key, this.elemento});
  final Elemento? elemento;

  @override
  State<ElementoFormView> createState() => _ElementoFormViewState();
}

class _ElementoFormViewState extends State<ElementoFormView> {
  final _formKey = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _descripcion = TextEditingController();
  final _edad = TextEditingController();
  final _picker = ImagePicker();
  Uint8List? _foto;
  String? _fotoBase64;
  GeoPoint? _posicion;
  bool _guardando = false;
  bool _obteniendoUbicacion = false;
  bool _comprimiendo = false;
  String? _mensaje;

  bool get _editando => widget.elemento != null;

  @override
  void initState() {
    super.initState();
    final elemento = widget.elemento;
    if (elemento != null) {
      _nombre.text = elemento.nombre;
      _descripcion.text = elemento.descripcion;
      _edad.text = elemento.edad.toString();
      _fotoBase64 = elemento.fotoBase64;
      _posicion = elemento.posicion;
    }
  }

  @override
  void dispose() {
    _nombre.dispose();
    _descripcion.dispose();
    _edad.dispose();
    super.dispose();
  }

  Future<void> _elegirFoto(ImageSource source) async {
    try {
      final seleccion = await _picker.pickImage(
        source: source,
        imageQuality: 95,
      );
      if (seleccion == null) return;
      await _procesarFoto(await seleccion.readAsBytes());
    } catch (error) {
      if (!mounted) return;
      setState(() => _comprimiendo = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo cargar o comprimir la foto: $error'),
        ),
      );
    }
  }

  // En web ImagePicker abre un selector; camera muestra la webcam del ordenador.
  Future<void> _hacerFoto() async {
    cam.CameraController? controlador;
    try {
      final camaras = await cam.availableCameras();
      if (camaras.isEmpty) {
        throw Exception('No se encontró ninguna cámara disponible.');
      }

      // Inicializar la cámara solicita el permiso en el navegador o Android.
      final cam.CameraController camara = cam.CameraController(
        camaras.first,
        cam.ResolutionPreset.medium,
        enableAudio: false,
      );
      controlador = camara;
      await camara.initialize();
      if (!mounted) return;

      final foto = await showDialog<cam.XFile>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Hacer una foto'),
          content: SizedBox(
            width: 520,
            child: AspectRatio(
              aspectRatio: camara.value.aspectRatio,
              child: cam.CameraPreview(camara),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () async {
                try {
                  final foto = await camara.takePicture();
                  if (context.mounted) Navigator.pop(context, foto);
                } on cam.CameraException catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'No se pudo capturar la foto: ${error.description ?? error.code}',
                        ),
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.camera_alt),
              label: const Text('Capturar'),
            ),
          ],
        ),
      );
      if (foto == null) return;

      await _procesarFoto(await foto.readAsBytes());
    } on cam.CameraException catch (error) {
      if (!mounted) return;
      final permisoDenegado =
          error.code == 'CameraAccessDenied' ||
          error.code == 'CameraAccessDeniedWithoutPrompt';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            permisoDenegado
                ? 'Permiso de cámara denegado. Permítelo en el navegador.'
                : 'No se pudo abrir la cámara: ${error.description ?? error.code}',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo abrir la cámara: $error')),
      );
    } finally {
      // Liberar la webcam evita que quede encendida al cerrar el diálogo.
      await controlador?.dispose();
    }
  }

  // La galería y la cámara pasan por el mismo compresor y límite de Firestore.
  Future<void> _procesarFoto(Uint8List bytes) async {
    if (!mounted) return;
    setState(() {
      _comprimiendo = true;
      _mensaje = 'Comprimiendo foto…';
    });
    try {
      final comprimida = await compute(_comprimirFoto, bytes);
      final texto = base64Encode(comprimida);
      if (!mounted) return;
      setState(() {
        _foto = comprimida;
        _fotoBase64 = texto;
        _comprimiendo = false;
        _mensaje = 'Foto lista (${(texto.length / 1024).ceil()} KB)';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _comprimiendo = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo cargar o comprimir la foto: $error'),
        ),
      );
    }
  }

  Future<void> _elegirOrigenFoto() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Hacer una foto'),
              onTap: () {
                Navigator.pop(context);
                if (kIsWeb) {
                  _hacerFoto();
                } else {
                  // En móvil se conserva el selector nativo que ya usaba la app.
                  _elegirFoto(ImageSource.camera);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Elegir de la galería'),
              onTap: () {
                Navigator.pop(context);
                _elegirFoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _obtenerUbicacion() async {
    setState(() {
      _obteniendoUbicacion = true;
      _mensaje = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Activa el GPS o los servicios de ubicación.');
      }
      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied)
        permiso = await Geolocator.requestPermission();
      if (permiso == LocationPermission.denied ||
          permiso == LocationPermission.deniedForever) {
        throw Exception(
          permiso == LocationPermission.deniedForever
              ? 'Permite la ubicación desde Ajustes.'
              : 'Se necesita permiso de ubicación.',
        );
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      setState(() => _posicion = GeoPoint(p.latitude, p.longitude));
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ubicación: $error')));
    } finally {
      if (mounted) setState(() => _obteniendoUbicacion = false);
    }
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Inicia sesión para guardar.')),
      );
      return;
    }
    setState(() {
      _guardando = true;
      _mensaje = 'Guardando elemento…';
    });
    try {
      final elementos = FirebaseFirestore.instance.collection('Elementos');
      final ahora = Timestamp.now();
      final anterior = widget.elemento;
      final elemento = Elemento(
        id: anterior?.id ?? '',
        nombre: _nombre.text.trim(),
        descripcion: _descripcion.text.trim(),
        edad: int.parse(_edad.text),
        ownerUid: anterior?.ownerUid ?? usuario.uid,
        fechaCreacion: anterior?.fechaCreacion ?? ahora,
        posicion: _posicion,
        fechaPosicion: _posicion == null ? null : ahora,
        fotoBase64: _fotoBase64,
      );
      if (_editando) {
        await elementos.doc(anterior!.id).update(elemento.toFirestore());
      } else {
        await elementos.add(elemento.toFirestore());
      }
      if (mounted) Navigator.pop(context, true);
    } on FirebaseException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.code == 'permission-denied'
                  ? 'Firebase ha rechazado la operación. Revisa las reglas de Firestore.'
                  : 'No se pudo guardar (${error.code}).',
            ),
          ),
        );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo guardar: $error')));
    } finally {
      if (mounted)
        setState(() {
          _guardando = false;
          _mensaje = null;
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_editando ? 'Editar elemento' : 'Nuevo elemento'),
    ),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _nombre,
            decoration: const InputDecoration(labelText: 'Nombre'),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Escribe un nombre' : null,
          ),
          TextFormField(
            controller: _descripcion,
            decoration: const InputDecoration(labelText: 'Descripción'),
            maxLines: 3,
          ),
          TextFormField(
            controller: _edad,
            decoration: const InputDecoration(labelText: 'Edad'),
            keyboardType: TextInputType.number,
            validator: (v) {
              final n = int.tryParse(v ?? '');
              return n == null || n < 0 || n > 120
                  ? 'Introduce una edad de 0 a 120'
                  : null;
            },
          ),
          const SizedBox(height: 12),
          if (_foto != null)
            Image.memory(_foto!, height: 190, fit: BoxFit.cover)
          else if (_fotoBase64 != null)
            Image.memory(
              base64Decode(_fotoBase64!),
              height: 190,
              fit: BoxFit.cover,
            ),
          OutlinedButton.icon(
            onPressed: _guardando ? null : _elegirOrigenFoto,
            icon: const Icon(Icons.add_a_photo),
            label: const Text('Añadir foto (cámara o galería)'),
          ),
          if (_mensaje != null) Text(_mensaje!),
          if (_comprimiendo || _guardando) const LinearProgressIndicator(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              _posicion == null ? Icons.location_off : Icons.location_on,
            ),
            title: Text(
              _posicion == null ? 'Sin ubicación' : 'Ubicación guardada',
            ),
            subtitle: _posicion == null
                ? const Text('Se guarda como GeoPoint con fecha y hora')
                : Text('${_posicion!.latitude}, ${_posicion!.longitude}'),
            trailing: IconButton(
              tooltip: 'Obtener ubicación',
              onPressed: _obteniendoUbicacion ? null : _obtenerUbicacion,
              icon: _obteniendoUbicacion
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
            ),
          ),
          FilledButton(
            onPressed: _guardando ? null : _guardar,
            child: Text(_guardando ? 'Guardando…' : 'Guardar'),
          ),
        ],
      ),
    ),
  );
}
