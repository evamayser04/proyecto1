// Datos meteorológicos de una ubicación.
class TiempoActual {
  final double temperatura;
  final String hora;

  const TiempoActual({
    required this.temperatura,
    required this.hora,
  });

  // Convierte la respuesta JSON de Open-Meteo en un objeto Dart.
  factory TiempoActual.fromJson(Map<String, dynamic> json) {
    final actual = json['current'] as Map<String, dynamic>;

    return TiempoActual(
      temperatura: (actual['temperature_2m'] as num).toDouble(),
      hora: actual['time'] as String,
    );
  }
}