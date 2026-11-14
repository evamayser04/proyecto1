import 'package:flutter/material.dart';

class BotBarStyle extends StatelessWidget {
  final int indiceSeleccionado;
  final ValueChanged<int> alSeleccionar;

  const BotBarStyle({
    super.key,
    required this.indiceSeleccionado,
    required this.alSeleccionar,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color(0xFF263238),
        selectedItemColor: const Color(0xFF80CBC4),
        unselectedItemColor: Colors.white70,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        elevation: 8,
        currentIndex: indiceSeleccionado,
        onTap: alSeleccionar,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: "Inicio",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.list),
            label: "Lista",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.grid_view),
            label: "Cuadrícula",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.map_outlined),
            label: "Mapa",
          ),
        ],
      ),
    );
  }
}
