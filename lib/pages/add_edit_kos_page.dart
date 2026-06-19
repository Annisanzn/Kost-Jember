import 'dart:io' show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';
import '../models/kos_model.dart';

class IndonPriceFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) {
      return newValue;
    }
    // Remove dots first
    final cleanText = newValue.text.replaceAll('.', '');
    if (int.tryParse(cleanText) == null) {
      return oldValue;
    }
    // Format cleanText with dots
    final formatted = cleanText.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class AddEditKosPage extends StatefulWidget {
  final KosModel? kos;

  const AddEditKosPage({super.key, this.kos});

  @override
  State<AddEditKosPage> createState() => _AddEditKosPageState();
}

class _AddEditKosPageState extends State<AddEditKosPage> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _namaController;
  late TextEditingController _hargaController;
  late TextEditingController _lainnyaFasilitasController;
  late TextEditingController _noWaController;

  String _jenisKos = 'Putra';
  bool _isLoading = false;
  bool _isLoadingLocation = false;

  double? _latitude;
  double? _longitude;
  String? _locationText;

  // Multi-image state
  List<XFile> _pickedImages = [];
  List<String> _existingImagePaths = [];

  final List<String> _jenisOptions = ['Putra', 'Putri', 'Campur'];
  final ImagePicker _picker = ImagePicker();

  // Facility options
  final List<String> _predefinedFacilities = [
    'WiFi',
    'AC',
    'Kamar Mandi Dalam',
    'Kamar Mandi Luar',
    'Dapur Bersama',
    'Parkir Motor',
    'Parkir Mobil',
    'Kipas Angin',
  ];
  final List<String> _selectedFacilities = [];

  @override
  void initState() {
    super.initState();
    _namaController = TextEditingController(text: widget.kos?.namaKos ?? '');
    
    // Format initial price with dots
    if (widget.kos != null) {
      final priceStr = widget.kos!.harga.toString();
      final formattedPrice = priceStr.replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (Match m) => '${m[1]}.',
      );
      _hargaController = TextEditingController(text: formattedPrice);
    } else {
      _hargaController = TextEditingController();
    }

    _lainnyaFasilitasController = TextEditingController();
    _noWaController = TextEditingController(text: widget.kos?.noWa ?? '');

    // Parse facilities
    if (widget.kos != null) {
      _jenisKos = widget.kos!.jenisKos;
      _latitude = widget.kos!.latitude;
      _longitude = widget.kos!.longitude;
      _locationText =
          'Lat: ${_latitude!.toStringAsFixed(5)}, Lng: ${_longitude!.toStringAsFixed(5)}';
      
      if (widget.kos!.imagePath != null && widget.kos!.imagePath!.isNotEmpty) {
        _existingImagePaths = widget.kos!.imagePath!.split('|');
      }

      final listFasilitas = widget.kos!.fasilitas.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty);
      final customList = <String>[];
      for (final f in listFasilitas) {
        if (_predefinedFacilities.contains(f)) {
          _selectedFacilities.add(f);
        } else {
          customList.add(f);
        }
      }
      if (customList.isNotEmpty) {
        _lainnyaFasilitasController.text = customList.join(', ');
      }
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _hargaController.dispose();
    _lainnyaFasilitasController.dispose();
    _noWaController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.photo_library_rounded,
                    color: Color(0xFF4F46E5)),
              ),
              title: const Text('Pilih dari Galeri (Bisa Banyak)',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              onTap: () async {
                Navigator.pop(ctx);
                final List<XFile> files = await _picker.pickMultiImage(
                  imageQuality: 70,
                );
                if (files.isNotEmpty) {
                  setState(() => _pickedImages.addAll(files));
                }
              },
            ),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.camera_alt_rounded,
                    color: Color(0xFF4F46E5)),
              ),
              title: const Text('Ambil Foto Kamera',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              onTap: () async {
                Navigator.pop(ctx);
                final XFile? file = await _picker.pickImage(
                  source: ImageSource.camera,
                  imageQuality: 70,
                );
                if (file != null) {
                  setState(() => _pickedImages.add(file));
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _getLocation() async {
    setState(() => _isLoadingLocation = true);

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          _showError(
              'Layanan GPS tidak aktif. Mohon aktifkan GPS di pengaturan HP.');
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) _showError('Izin lokasi ditolak.');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          _showError(
              'Izin lokasi ditolak permanen. Buka Pengaturan HP untuk mengaktifkannya.');
        }
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      if (mounted) {
        setState(() {
          _latitude = position.latitude;
          _longitude = position.longitude;
          _locationText =
              'Lat: ${position.latitude.toStringAsFixed(5)}, Lng: ${position.longitude.toStringAsFixed(5)}';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('✓ Lokasi berhasil diambil!'),
            backgroundColor: Colors.green.shade600,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } catch (e) {
      if (mounted) _showError('Gagal mengambil lokasi: $e');
    } finally {
      if (mounted) setState(() => _isLoadingLocation = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_latitude == null || _longitude == null) {
      _showError('Lokasi belum diambil. Tekan tombol "Ambil Lokasi Saat Ini".');
      return;
    }

    final totalImages = _existingImagePaths.length + _pickedImages.length;
    if (totalImages == 0) {
      _showError('Mohon unggah minimal 1 foto kos.');
      return;
    }

    // Combine facilities
    final finalFacilities = [..._selectedFacilities];
    final customFac = _lainnyaFasilitasController.text.trim();
    if (customFac.isNotEmpty) {
      // Split custom by commas in case user wrote multiple custom items
      final customItems = customFac.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty);
      finalFacilities.addAll(customItems);
    }

    if (finalFacilities.isEmpty) {
      _showError('Mohon pilih atau tulis minimal 1 fasilitas.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final currentUserId = prefs.getInt('user_id');

      // Clean the dots in price
      final hargaStr = _hargaController.text.trim().replaceAll('.', '');

      // Join multi-image paths
      final allPaths = [..._existingImagePaths, ..._pickedImages.map((e) => e.path)];
      final imagePathStr = allPaths.join('|');

      final db = DatabaseHelper();
      final kos = KosModel(
        id: widget.kos?.id,
        namaKos: _namaController.text.trim(),
        jenisKos: _jenisKos,
        harga: int.parse(hargaStr),
        fasilitas: finalFacilities.join(', '),
        latitude: _latitude!,
        longitude: _longitude!,
        imageAsset: widget.kos?.imageAsset ?? 'kos1',
        imagePath: imagePathStr,
        noWa: _noWaController.text.trim(),
        userId: widget.kos?.userId ?? currentUserId,
      );

      if (widget.kos == null) {
        await db.insertKos(kos);
      } else {
        await db.updateKos(kos);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.kos == null
              ? 'Data kos berhasil ditambahkan!'
              : 'Data kos berhasil diperbarui!'),
          backgroundColor: Colors.green.shade600,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      _showError('Gagal menyimpan data: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.kos != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FF),
      appBar: AppBar(
        title: Text(
          isEdit ? 'Edit Data Kos' : 'Tambah Kos Baru',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Foto Kos ─────────────────────────────────────
                _buildSectionHeader(Icons.photo_camera_outlined, 'Foto-Foto Kos (Bisa Lebih Dari 1)'),
                const SizedBox(height: 12),
                _buildMultiPhotoManager(),
                const SizedBox(height: 24),

                // ── Informasi Utama ───────────────────────────────
                _buildSectionHeader(
                    Icons.home_work_outlined, 'Informasi Utama Kos'),
                const SizedBox(height: 16),
                _buildCard([
                  _buildTextField(
                    controller: _namaController,
                    label: 'Nama Kos',
                    hint: 'Contoh: Kos Putri Sakinah',
                    icon: Icons.title_rounded,
                    validator: (v) => (v == null || v.isEmpty)
                        ? 'Nama kos tidak boleh kosong'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  _buildDropdownField(),
                  const SizedBox(height: 16),
                  _buildTextField(
                    controller: _hargaController,
                    label: 'Harga per Bulan (Rp)',
                    hint: 'Contoh: 500.000',
                    icon: Icons.money_rounded,
                    keyboardType: TextInputType.number,
                    formatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      IndonPriceFormatter(),
                    ],
                    validator: (v) {
                      if (v == null || v.isEmpty) {
                        return 'Harga tidak boleh kosong';
                      }
                      final cleaned = v.replaceAll('.', '');
                      if (int.tryParse(cleaned) == null ||
                          int.parse(cleaned) <= 0) {
                        return 'Masukkan harga yang valid (angka positif)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    controller: _noWaController,
                    label: 'Nomor WhatsApp Pemilik',
                    hint: 'Contoh: 081234567890 atau 6281234567890',
                    icon: Icons.phone_android_rounded,
                    keyboardType: TextInputType.phone,
                    validator: (v) {
                      if (v == null || v.isEmpty) {
                        return 'Nomor WhatsApp tidak boleh kosong';
                      }
                      final cleaned = v.trim().replaceAll('+', '').replaceAll('-', '').replaceAll(' ', '');
                      if (cleaned.length < 9 || int.tryParse(cleaned) == null) {
                        return 'Nomor WhatsApp tidak valid';
                      }
                      return null;
                    },
                  ),
                ]),
                const SizedBox(height: 24),

                // ── Fasilitas (Checklist & Custom) ─────────────────
                _buildSectionHeader(
                    Icons.featured_play_list_outlined, 'Pilih & Tambah Fasilitas'),
                const SizedBox(height: 16),
                _buildFacilitiesCard(),
                const SizedBox(height: 24),

                // ── Lokasi GPS ───────────────────────────────────
                _buildSectionHeader(
                    Icons.location_on_outlined, 'Lokasi Kos'),
                const SizedBox(height: 16),
                _buildLocationCard(),
                const SizedBox(height: 36),

                _buildSaveButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMultiPhotoManager() {
    final totalImages = _existingImagePaths.length + _pickedImages.length;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3949ab).withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (totalImages > 0)
            SizedBox(
              height: 110,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: totalImages + 1,
                itemBuilder: (context, index) {
                  if (index == totalImages) {
                    return _buildAddImageButton();
                  }

                  final isExisting = index < _existingImagePaths.length;
                  final imagePath = isExisting
                      ? _existingImagePaths[index]
                      : _pickedImages[index - _existingImagePaths.length].path;

                  return Container(
                    width: 100,
                    margin: const EdgeInsets.only(right: 12),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: kIsWeb
                              ? Image.network(
                                  imagePath,
                                  fit: BoxFit.cover,
                                )
                              : Image.file(
                                  File(imagePath),
                                  fit: BoxFit.cover,
                                ),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                if (isExisting) {
                                  _existingImagePaths.removeAt(index);
                                } else {
                                  _pickedImages.removeAt(index - _existingImagePaths.length);
                                }
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            )
          else
            GestureDetector(
              onTap: _pickImages,
              child: Container(
                width: double.infinity,
                height: 140,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5, style: BorderStyle.solid),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                        color: Color(0xFFEEF2FF),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.add_photo_alternate_outlined,
                        color: Color(0xFF4F46E5),
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Pilih Gambar Kos',
                      style: TextStyle(
                        color: Color(0xFF4F46E5),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Klik untuk pilih satu atau lebih foto',
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                    )
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAddImageButton() {
    return GestureDetector(
      onTap: _pickImages,
      child: Container(
        width: 100,
        height: 100,
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
        ),
        child: const Icon(
          Icons.add_rounded,
          color: Color(0xFF4F46E5),
          size: 32,
        ),
      ),
    );
  }

  Widget _buildFacilitiesCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3949ab).withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Fasilitas Umum',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1a237e),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _predefinedFacilities.map((fac) {
              final isSelected = _selectedFacilities.contains(fac);
              return FilterChip(
                label: Text(fac),
                selected: isSelected,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? Colors.white : const Color(0xFF1a237e),
                ),
                selectedColor: const Color(0xFF4F46E5),
                backgroundColor: const Color(0xFFF5F7FF),
                checkmarkColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: isSelected ? Colors.transparent : const Color(0xFFE2E8F0),
                  ),
                ),
                onSelected: (bool selected) {
                  setState(() {
                    if (selected) {
                      _selectedFacilities.add(fac);
                    } else {
                      _selectedFacilities.remove(fac);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 12),
          _buildTextField(
            controller: _lainnyaFasilitasController,
            label: 'Fasilitas Lainnya (Kustom)',
            hint: 'Contoh: TV, Laundry, Penjaga Kos (Pisahkan dengan koma)',
            icon: Icons.add_circle_outline_rounded,
            maxLines: 2,
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3949ab).withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          if (_locationText != null)
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded,
                      color: Colors.green.shade600, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lokasi Berhasil Diambil',
                          style: TextStyle(
                            color: Colors.green.shade700,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _locationText!,
                          style: TextStyle(
                            color: Colors.green.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      color: Colors.orange.shade600, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Lokasi belum diambil. Tekan tombol di bawah ini saat berada di lokasi kos.',
                      style: TextStyle(
                          color: Colors.orange.shade700, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _isLoadingLocation ? null : _getLocation,
              icon: _isLoadingLocation
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.my_location_rounded, size: 20),
              label: Text(
                _isLoadingLocation
                    ? 'Mengambil Lokasi...'
                    : (_locationText != null
                        ? 'Perbarui Lokasi'
                        : 'Ambil Lokasi Saat Ini'),
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 14),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3949ab),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, size: 20, color: const Color(0xFF3949ab)),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1a237e),
          ),
        ),
      ],
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3949ab).withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1a237e),
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          validator: validator,
          maxLines: maxLines,
          keyboardType: keyboardType,
          inputFormatters: formatters,
          style: const TextStyle(fontSize: 14, color: Color(0xFF1a237e)),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
            prefixIcon: Icon(icon, color: const Color(0xFF5c6bc0), size: 20),
            filled: true,
            fillColor: const Color(0xFFF5F7FF),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: Color(0xFF3949ab), width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.red.shade400, width: 1.5),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.red.shade400, width: 1.5),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Jenis Kos',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1a237e),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7FF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonFormField<String>(
            value: _jenisKos,
            icon: const Icon(Icons.arrow_drop_down_rounded,
                color: Color(0xFF5c6bc0)),
            style: const TextStyle(fontSize: 14, color: Color(0xFF1a237e)),
            decoration: const InputDecoration(
              border: InputBorder.none,
              prefixIcon: Icon(Icons.people_outline_rounded,
                  color: Color(0xFF5c6bc0), size: 20),
            ),
            items: _jenisOptions.map((String val) {
              return DropdownMenuItem<String>(
                value: val,
                child: Text(val),
              );
            }).toList(),
            onChanged: (newVal) {
              if (newVal != null) {
                setState(() => _jenisKos = newVal);
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _save,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF3949ab),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 4,
          shadowColor: const Color(0xFF3949ab).withValues(alpha: 0.4),
        ),
        child: _isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : const Text(
                'Simpan Data',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
      ),
    );
  }
}
