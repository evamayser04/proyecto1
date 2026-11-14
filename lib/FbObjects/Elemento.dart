import 'package:cloud_firestore/cloud_firestore.dart';

/// Documento que se publica en la colección Elementos.
class Elemento {
  final String id;
  final String nombre;
  final String descripcion;
  final int edad;
  final String ownerUid;
  final Timestamp? fechaCreacion;
  final GeoPoint? posicion;
  final Timestamp? fechaPosicion;
  final String? fotoBase64;

  const Elemento({
    this.id = '',
    required this.nombre,
    this.descripcion = '',
    required this.edad,
    required this.ownerUid,
    this.fechaCreacion,
    this.posicion,
    this.fechaPosicion,
    this.fotoBase64,
  });

  factory Elemento.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    SnapshotOptions? options,
  ) {
    final data = snapshot.data() ?? const <String, dynamic>{};
    return Elemento(
      id: snapshot.id,
      nombre: data['nombre'] as String? ?? '',
      descripcion: data['descripcion'] as String? ?? '',
      edad: (data['edad'] as num?)?.toInt() ?? 0,
      ownerUid: data['ownerUid'] as String? ?? '',
      fechaCreacion: data['fechaCreacion'] as Timestamp?,
      posicion: data['posicion'] as GeoPoint?,
      fechaPosicion: data['fechaPosicion'] as Timestamp?,
      fotoBase64: data['fotoBase64'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() => {
    'nombre': nombre,
    'descripcion': descripcion,
    'edad': edad,
    'ownerUid': ownerUid,
    if (fechaCreacion != null) 'fechaCreacion': fechaCreacion,
    if (posicion != null) 'posicion': posicion,
    if (fechaPosicion != null) 'fechaPosicion': fechaPosicion,
    if (fotoBase64 != null) 'fotoBase64': fotoBase64,
  };
}
