import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:proyecto1/FbObjects/Elemento.dart';

// Tipo de función que recibe el elemento seleccionado.
typedef SeleccionarElemento = void Function(Elemento elemento);

class ElementoTile extends StatelessWidget {
  final Elemento elemento;
  final SeleccionarElemento onSeleccionar;

  const ElementoTile({
    super.key,
    required this.elemento,
    required this.onSeleccionar,
  });

  @override
  Widget build(BuildContext context) {
    final foto = elemento.fotoBase64;

    return Card(
      child: ListTile(
        leading: foto == null
            ? const CircleAvatar(child: Icon(Icons.place))
            : CircleAvatar(
                backgroundImage: MemoryImage(base64Decode(foto)),
              ),
        title: Text(elemento.nombre),
        subtitle: Text(
          'Edad: ${elemento.edad}'
          '${elemento.posicion == null ? ' · Sin ubicación' : ' · Con ubicación'}',
        ),
        trailing: const Icon(Icons.chevron_right),
        // Avisamos a la pantalla de qué elemento se ha pulsado.
        onTap: () => onSeleccionar(elemento),
      ),
    );
  }
}
