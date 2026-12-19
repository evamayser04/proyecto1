import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:proyecto1/FbObjects/Elemento.dart';
import 'package:proyecto1/Views/ElementoDetailView.dart';
import 'package:proyecto1/Views/ElementoFormView.dart';
import 'package:proyecto1/Views/MapView.dart';
import 'package:proyecto1/insLib/BotBarStyle.dart';
import 'package:proyecto1/Views/RedView.dart';
import 'package:proyecto1/Widgets/ElementoTile.dart';
import 'package:proyecto1/Views/WebSocketView.dart';
import 'package:proyecto1/insLib/NotificacionService.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});
  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) NotificacionService.marcarAppLista();
    });
  }

  @override
  void dispose() {
    NotificacionService.marcarAppNoLista();
    super.dispose();
  }

  int indiceSeleccionado = 0;
  DateTimeRange? _rangoFechas;
  bool _paginando = false;
  bool _cargandoPagina = false;
  List<QueryDocumentSnapshot<Elemento>> _documentosPagina = [];
  QueryDocumentSnapshot<Elemento>? _ultimoDocumento;
  bool _hayMas = true;

  CollectionReference<Elemento> get _elementos => FirebaseFirestore.instance
      .collection('Elementos')
      .withConverter<Elemento>(
        fromFirestore: Elemento.fromFirestore,
        toFirestore: (elemento, _) => elemento.toFirestore(),
      );

  Stream<QuerySnapshot<Elemento>> _stream() {
    if (indiceSeleccionado == 1 && _rangoFechas != null) {
      final inicio = DateTime(
        _rangoFechas!.start.year,
        _rangoFechas!.start.month,
        _rangoFechas!.start.day,
      );
      final fin = DateTime(
        _rangoFechas!.end.year,
        _rangoFechas!.end.month,
        _rangoFechas!.end.day,
        23,
        59,
        59,
        999,
      );
      final uid = FirebaseAuth.instance.currentUser?.uid;
      return _elementos
          .where('ownerUid', isEqualTo: uid)
          .where(
            'fechaCreacion',
            isGreaterThanOrEqualTo: Timestamp.fromDate(inicio),
          )
          .where('fechaCreacion', isLessThanOrEqualTo: Timestamp.fromDate(fin))
          .orderBy('fechaCreacion')
          .snapshots();
    }
    if (indiceSeleccionado == 2) {
      return _elementos.orderBy('edad', descending: true).limit(5).snapshots();
    }
    // Dos condiciones where sobre el mismo campo (rango de edad válido).
    return _elementos
        .where('edad', isGreaterThanOrEqualTo: 0)
        .where('edad', isLessThanOrEqualTo: 120)
        .snapshots();
  }

  Future<void> _elegirFechas() async {
    final hoy = DateTime.now();
    final elegido = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(hoy.year + 2),
      initialDateRange: _rangoFechas,
    );
    if (elegido != null) {
      setState(() {
        _rangoFechas = elegido;
        _paginando = false;
      });
    }
  }

  Future<void> _cargarPagina({bool reiniciar = false}) async {
    setState(() => _cargandoPagina = true);
    try {
      Query<Elemento> consulta = _elementos
          .orderBy('edad', descending: true)
          .limit(5);
      if (!reiniciar && _ultimoDocumento != null) {
        consulta = consulta.startAfterDocument(_ultimoDocumento!);
      }
      final resultado = await consulta
          .get(); // Paginación puntual: get + startAfterDocument.
      setState(() {
        _paginando = true;
        _documentosPagina = reiniciar
            ? resultado.docs
            : [..._documentosPagina, ...resultado.docs];
        if (resultado.docs.isNotEmpty) {
          _ultimoDocumento = resultado.docs.last;
        }
        _hayMas = resultado.docs.length == 5;
      });
    } on FirebaseException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo cargar la página (${error.code}).'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _cargandoPagina = false);
    }
  }

  Future<void> _abrirCrear() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const ElementoFormView()),
    );
  }

  Future<void> _abrirDetalle(Elemento elemento) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ElementoDetailView(elemento: elemento)),
    );
  }

  Widget _tarjeta(Elemento elemento, {bool cuadricula = false}) {
    final foto = elemento.fotoBase64;
    if (cuadricula) {
      return Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _abrirDetalle(elemento),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (foto != null)
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12),
                  ),
                  child: Image.memory(
                    base64Decode(foto),
                    height: 190,
                    fit: BoxFit.cover,
                  ),
                )
              else
                const SizedBox(
                  height: 190,
                  child: Icon(Icons.place_outlined, size: 52),
                ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  elemento.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text('Edad: ${elemento.edad}'),
              ),
            ],
          ),
        ),
      );
    }
    return ElementoTile(
      elemento: elemento,
      onSeleccionar: (seleccionado) => _abrirDetalle(seleccionado),
    );
  }

  Widget _consultaElementos({required bool cuadricula}) {
    return Column(
      children: [
        if (!cuadricula)
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _elegirFechas,
                icon: const Icon(Icons.date_range),
                label: Text(
                  _rangoFechas == null ? 'Filtrar por fecha' : 'Cambiar fechas',
                ),
              ),
              if (_rangoFechas != null)
                TextButton(
                  onPressed: () => setState(() => _rangoFechas = null),
                  child: const Text('Quitar filtro'),
                ),
              OutlinedButton.icon(
                onPressed: _cargandoPagina
                    ? null
                    : () => _cargarPagina(reiniciar: true),
                icon: const Icon(Icons.more_horiz),
                label: const Text('Paginación (5)'),
              ),
            ],
          ),
        Expanded(
          child: _paginando && indiceSeleccionado == 1 && _rangoFechas == null
              ? _listaDeDocumentos(
                  _documentosPagina,
                  cuadricula: cuadricula,
                  vacio: 'No hay más elementos en esta página',
                )
              : StreamBuilder<QuerySnapshot<Elemento>>(
                  stream: _stream(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'No se pudieron consultar los elementos. Revisa la conexión y los índices de Firestore.\n${snapshot.error}',
                          ),
                        ),
                      );
                    }
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return _listaDeDocumentos(
                      snapshot.data?.docs ?? [],
                      cuadricula: cuadricula,
                      vacio: 'No hay elementos que coincidan con esta consulta',
                    );
                  },
                ),
        ),
        if (_paginando && indiceSeleccionado == 1 && _rangoFechas == null)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${_documentosPagina.length} cargados'),
                const SizedBox(width: 12),
                if (_hayMas)
                  FilledButton.tonal(
                    onPressed: _cargandoPagina ? null : () => _cargarPagina(),
                    child: Text(
                      _cargandoPagina ? 'Cargando…' : 'Siguiente página',
                    ),
                  ),
                TextButton(
                  onPressed: () => setState(() {
                    _paginando = false;
                    _documentosPagina = [];
                    _ultimoDocumento = null;
                  }),
                  child: const Text('Volver a tiempo real'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _listaDeDocumentos(
    List<QueryDocumentSnapshot<Elemento>> docs, {
    required bool cuadricula,
    required String vacio,
  }) {
    if (docs.isEmpty) {
      return Center(child: Text(vacio));
    }
    if (cuadricula) {
      return GridView.builder(
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 300,
          childAspectRatio: .82,
        ),
        itemCount: docs.length,
        itemBuilder: (context, index) =>
            _tarjeta(docs[index].data(), cuadricula: true),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: docs.length,
      itemBuilder: (context, index) => _tarjeta(docs[index].data()),
    );
  }

  @override
  Widget build(BuildContext context) {
    String titulo;
    if (indiceSeleccionado == 0) {
      titulo = 'Elementos cercanos';
    } else if (indiceSeleccionado == 1) {
      titulo = 'Elementos';
    } else if (indiceSeleccionado == 2) {
      titulo = 'Cinco edades más altas';
    } else {
      titulo = 'Mapa';
    }

    Widget contenido;
    if (indiceSeleccionado == 0) {
      contenido = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.explore_outlined, size: 64),
              const SizedBox(height: 12),
              const Text(
                'Comparte elementos con foto y ubicación. Aparecerán en la lista y en el mapa.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _abrirCrear,
                icon: const Icon(Icons.add),
                label: const Text('Crear elemento'),
              ),
            ],
          ),
        ),
      );
    } else if (indiceSeleccionado == 1) {
      contenido = _consultaElementos(cuadricula: false);
    } else if (indiceSeleccionado == 2) {
      contenido = _consultaElementos(cuadricula: true);
    } else {
      contenido = const MapView();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(titulo),
        actions: [
          if (kIsWeb)
            IconButton(
              tooltip: 'Activar notificaciones',
              icon: const Icon(Icons.notifications_active_outlined),
              onPressed: () async {
                final activado = await NotificacionService.activarWeb();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(activado
                      ? 'Notificaciones activadas'
                      : 'Revisa el permiso y la clave VAPID')),
                );
              },
            ),
          IconButton(
            tooltip: 'Canal WebSocket',
            icon: const Icon(Icons.sync_alt),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const WebSocketView(),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Prueba HTTP e isolate',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const RedView(),
                ),
              );
            },
            icon: const Icon(Icons.cloud_download),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: () async {
              final navegador = Navigator.of(context);
              await FirebaseAuth.instance.signOut();
              if (!mounted) {
                return;
              }
              navegador.pushReplacementNamed('/loginview');
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: contenido,
      floatingActionButton: indiceSeleccionado == 0
          ? null
          : FloatingActionButton(
              tooltip: 'Crear elemento',
              onPressed: _abrirCrear,
              child: const Icon(Icons.add),
            ),
      bottomNavigationBar: BotBarStyle(
        indiceSeleccionado: indiceSeleccionado,
        alSeleccionar: (indice) => setState(() {
          indiceSeleccionado = indice;
          if (indice != 1) _rangoFechas = null;
        }),
      ),
    );
  }
}
