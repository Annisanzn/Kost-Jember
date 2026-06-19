import 'dart:io' show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../database/database_helper.dart';
import '../models/kos_model.dart';
import '../models/user_model.dart';
import 'chat_room_page.dart';

class KosDetailPage extends StatefulWidget {
  final KosModel kos;

  const KosDetailPage({super.key, required this.kos});

  @override
  State<KosDetailPage> createState() => _KosDetailPageState();
}

class _KosDetailPageState extends State<KosDetailPage> {
  bool _showFacilities = false;
  int _currentImageIndex = 0;
  UserModel? _ownerUser;
  int? _currentUserId;
  bool _isLoadingOwner = true;

  final Map<String, IconData> _facilityIcons = {
    'wifi': Icons.wifi_rounded,
    'ac': Icons.ac_unit_rounded,
    'kamar mandi dalam': Icons.bathtub_rounded,
    'kamar mandi luar': Icons.bathroom_rounded,
    'dapur bersama': Icons.kitchen_rounded,
    'parkir motor': Icons.motorcycle_rounded,
    'parkir mobil': Icons.directions_car_rounded,
    'kipas angin': Icons.toys_rounded,
  };

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    final prefs = await SharedPreferences.getInstance();
    _currentUserId = prefs.getInt('user_id');

    final db = DatabaseHelper();
    if (widget.kos.userId != null) {
      _ownerUser = await db.getUserById(widget.kos.userId!);
    }

    if (mounted) {
      setState(() {
        _isLoadingOwner = false;
      });
    }
  }

  IconData _getFacilityIcon(String name) {
    final normalized = name.trim().toLowerCase();
    for (final key in _facilityIcons.keys) {
      if (normalized.contains(key)) {
        return _facilityIcons[key]!;
      }
    }
    return Icons.check_circle_outline_rounded;
  }

  Future<void> _launchWhatsApp() async {
    final rawNo = widget.kos.noWa ?? '081234567890';
    // Format to international format: if starts with 0, replace with 62
    var formattedNo = rawNo.replaceAll('+', '').replaceAll('-', '').replaceAll(' ', '');
    if (formattedNo.startsWith('0')) {
      formattedNo = '62${formattedNo.substring(1)}';
    }

    final message = Uri.encodeComponent(
      'Halo, saya tertarik dengan kos Anda "${widget.kos.namaKos}". Apakah masih tersedia?'
    );
    final waUrl = Uri.parse('https://wa.me/$formattedNo?text=$message');

    try {
      if (await launchUrl(waUrl, mode: LaunchMode.externalApplication)) {
        // WhatsApp opened successfully
      } else {
        _showError('Tidak dapat membuka WhatsApp.');
      }
    } catch (e) {
      _showError('Gagal membuka WhatsApp: $e');
    }
  }

  Future<void> _openMaps() async {
    final url = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${widget.kos.latitude},${widget.kos.longitude}');
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) {
        // Maps opened
      } else {
        _showError('Tidak dapat membuka peta Google Maps.');
      }
    } catch (e) {
      _showError('Gagal membuka peta: $e');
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
    final images = widget.kos.imagePaths;
    final hasImages = images.isNotEmpty;
    final facilities = widget.kos.fasilitas
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    // Gender styling
    final Color genderColor;
    if (widget.kos.jenisKos == 'Putri') {
      genderColor = const Color(0xFFEC4899);
    } else if (widget.kos.jenisKos == 'Putra') {
      genderColor = const Color(0xFF3B82F6);
    } else {
      genderColor = const Color(0xFF10B981);
    }

    final isOwner = _currentUserId == widget.kos.userId;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: CustomScrollView(
        slivers: [
          // ── App Bar with Carousel ──────────────────────────────
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            stretch: true,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: Colors.black45,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: hasImages
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        PageView.builder(
                          itemCount: images.length,
                          onPageChanged: (index) {
                            setState(() => _currentImageIndex = index);
                          },
                          itemBuilder: (context, index) {
                            final path = images[index];
                            return kIsWeb
                                ? Image.network(
                                    path,
                                    fit: BoxFit.cover,
                                  )
                                : Image.file(
                                    File(path),
                                    fit: BoxFit.cover,
                                  );
                          },
                        ),
                        // Indicator Dots
                        if (images.length > 1)
                          Positioned(
                            bottom: 16,
                            left: 0,
                            right: 0,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                images.length,
                                (idx) => AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  margin: const EdgeInsets.symmetric(horizontal: 4),
                                  width: _currentImageIndex == idx ? 16 : 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: _currentImageIndex == idx
                                        ? Colors.white
                                        : Colors.white54,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    )
                  : _buildGradientPlaceholder(genderColor),
            ),
          ),

          // ── Detail Info Content ───────────────────────────────
          SliverList(
            delegate: SliverChildListDelegate([
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Badge Jenis & Harga
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: genderColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Text(
                            'Kos ${widget.kos.jenisKos}',
                            style: TextStyle(
                              color: genderColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Text(
                          widget.kos.formattedHarga,
                          style: TextStyle(
                            color: genderColor,
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Title / Nama Kos
                    Text(
                      widget.kos.namaKos,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Owner Card
                    _buildOwnerSection(),
                    const SizedBox(height: 24),

                    // Lokasi section
                    const Text(
                      'Lokasi Kos',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildLocationCard(),
                    const SizedBox(height: 24),

                    // Fasilitas section
                  const Text(
                    'Fasilitas Kos',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () => setState(() => _showFacilities = !_showFacilities),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4F46E5),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(_showFacilities ? 'Sembunyikan Detail' : 'Lihat Detail'),
                  ),
                  const SizedBox(height: 12),
                  _showFacilities ? _buildFacilitiesGrid(facilities, genderColor) : const SizedBox.shrink(),
                  ],
                ),
              ),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: isOwner
          ? const SizedBox.shrink()
          : _buildBottomActions(),
    );
  }

  Widget _buildGradientPlaceholder(Color color) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.7), color],
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.home_work_rounded,
          size: 72,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildOwnerSection() {
    if (_isLoadingOwner) {
      return const LinearProgressIndicator(color: Color(0xFF4F46E5));
    }

    final ownerName = _ownerUser?.username ?? 'Pemilik Kos';
    final ownerEmail = _ownerUser?.email ?? 'Tidak ada email';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: const Color(0xFFEEF2FF),
            child: Text(
              ownerName[0].toUpperCase(),
              style: const TextStyle(
                color: Color(0xFF4F46E5),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ownerName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
                Text(
                  ownerEmail,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFFF1F5F9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.location_on_rounded, color: Color(0xFF64748B), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Koordinat GPS',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    Text(
                      '${widget.kos.latitude.toStringAsFixed(5)}, ${widget.kos.longitude.toStringAsFixed(5)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: _openMaps,
              icon: const Icon(Icons.navigation_rounded, size: 16),
              label: const Text('Buka Google Maps', style: TextStyle(fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF3B82F6)),
                foregroundColor: const Color(0xFF3B82F6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFacilitiesGrid(List<String> list, Color accent) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 2.8,
      ),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final fac = list[index];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Icon(_getFacilityIcon(fac), color: accent, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  fac,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBottomActions() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Button App Chat
          Expanded(
            child: SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () {
                  if (_ownerUser == null) {
                    _showError('Informasi pemilik belum siap.');
                    return;
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (ctx) => ChatRoomPage(
                        receiver: _ownerUser!,
                        kosId: widget.kos.id,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.forum_outlined, size: 18),
                label: const Text('Chat Aplikasi', style: TextStyle(fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF4F46E5),
                  side: const BorderSide(color: Color(0xFF4F46E5), width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Button WhatsApp
          Expanded(
            child: SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _launchWhatsApp,
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: const Text('Chat WhatsApp', style: TextStyle(fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
