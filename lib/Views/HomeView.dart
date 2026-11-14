import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:proyecto1/insLib/BotBarStyle.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:proyecto1/FbObjects/Perfil.dart';
import 'package:proyecto1/Views/MapView.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  int indiceSeleccionado = 0;

  late final streamElementos = FirebaseFirestore.instance
      .collection('Elementos')
      .where('edad', isGreaterThanOrEqualTo: 0)
      .where('edad', isLessThanOrEqualTo: 120)
      .withConverter<Perfil>(
    fromFirestore: Perfil.fromFirestore,
    toFirestore: (perfil, _) => perfil.toFirestore(),
  )

      .snapshots();

  late final streamElementosOrdenados = FirebaseFirestore.instance
      .collection('Elementos')
      .orderBy('edad', descending: true)
      .limit(5)
      .withConverter<Perfil>(
    fromFirestore: Perfil.fromFirestore,
    toFirestore: (perfil, _) => perfil.toFirestore(),
  )
      .snapshots();
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
        Expanded(
          child: indiceSeleccionado == 3
              ? const MapView()
              : indiceSeleccionado == 1 || indiceSeleccionado == 2
              ? StreamBuilder<QuerySnapshot<Perfil>>(
                stream: indiceSeleccionado == 2
                ? streamElementosOrdenados
                : streamElementos,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Center(
                        child: Text('Error al cargar los datos'),
                      );
                    }

                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final documentos = snapshot.data!.docs;

                    if (documentos.isEmpty) {
                      return const Center(child: Text('No hay elementos'));
                    }

                    if (indiceSeleccionado == 2) {
                      return GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                        ),
                        itemCount: documentos.length,
                        itemBuilder: (context, index) {
                          final elemento = documentos[index].data();

                          return Card(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(elemento.nombre ?? ''),
                                Text('Edad: ${elemento.edad ?? 0}'),
                              ],
                            ),
                          );
                        },
                      );
                    }

                    return ListView(
                      children: documentos.map((documento) {
                        final elemento = documento.data();
                        return ListTile(
                          title: Text(elemento.nombre ?? ''),
                          subtitle: Text('Edad: ${elemento.edad ?? 0}'),
                        );
                      }).toList(),
                    );
                  },
                )
              : Center(
                  child: Text(
                    indiceSeleccionado == 0 ? 'INICIO' : 'CUADRÍCULA',
                  ),
                ),
        ),
          TextButton(
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              Navigator.pushReplacementNamed(context, '/loginview');
            },
            child: const Text("Cerrar sesión"),
          ),
        ],
      ),
      bottomNavigationBar: BotBarStyle(
        indiceSeleccionado: indiceSeleccionado,
        alSeleccionar: (indice) {
          setState(() {
            indiceSeleccionado = indice;
          });
        },
      ),
    );
  }
}
