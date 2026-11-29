// Representa una foto recibida desde JSONPlaceholder.
class FotoRemota {
  final int id;
  final int albumId;
  final String titulo;
  final String url;
  final String thumbnailUrl;

  FotoRemota({
    required this.id,
    required this.albumId,
    required this.titulo,
    required this.url,
    required this.thumbnailUrl,
  });

  // Convierte el JSON de la API en un objeto Dart.
  factory FotoRemota.fromJson(Map<String, dynamic> json) {
    return FotoRemota(
      id: json['id'] as int,
      albumId: json['albumId'] as int,
      titulo: json['title'] as String,
      url: json['url'] as String,
      thumbnailUrl: json['thumbnailUrl'] as String,
    );
  }
}