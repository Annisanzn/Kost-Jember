class KosModel {
  final int? id;
  final String namaKos;
  final String jenisKos;
  final int harga;
  final String fasilitas;
  final double latitude;
  final double longitude;
  final String imageAsset;
  final String? imagePath;
  final String? noWa;
  final int? userId;

  KosModel({
    this.id,
    required this.namaKos,
    required this.jenisKos,
    required this.harga,
    required this.fasilitas,
    required this.latitude,
    required this.longitude,
    required this.imageAsset,
    this.imagePath,
    this.noWa,
    this.userId,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nama_kos': namaKos,
      'jenis_kos': jenisKos,
      'harga': harga,
      'fasilitas': fasilitas,
      'latitude': latitude,
      'longitude': longitude,
      'image_asset': imageAsset,
      'image_path': imagePath,
      'no_wa': noWa,
      'user_id': userId,
    };
  }

  factory KosModel.fromMap(Map<String, dynamic> map) {
    return KosModel(
      id: map['id'] as int?,
      namaKos: map['nama_kos'] as String,
      jenisKos: map['jenis_kos'] as String,
      harga: map['harga'] as int,
      fasilitas: map['fasilitas'] as String,
      latitude: map['latitude'] as double,
      longitude: map['longitude'] as double,
      imageAsset: map['image_asset'] as String,
      imagePath: map['image_path'] as String?,
      noWa: map['no_wa'] as String?,
      userId: map['user_id'] as int?,
    );
  }

  String get formattedHarga {
    final formatted = harga.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp $formatted/bulan';
  }

  List<String> get imagePaths {
    if (imagePath == null || imagePath!.isEmpty) return [];
    return imagePath!.split('|');
  }
}

