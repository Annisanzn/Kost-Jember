import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';
import '../models/user_model.dart';
import '../models/kos_model.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  // Web persistence keys
  static const String _keyUsers = 'web_mock_users';
  static const String _keyKosList = 'web_mock_kos';
  static const String _keyMessages = 'web_mock_messages';
  static const String _keyInitialized = 'web_mock_initialized';

  // Mock data for Web platform (loaded from SharedPreferences)
  static List<UserModel> _mockUsers = [];
  static List<Map<String, dynamic>> _mockMessages = [];
  static List<KosModel> _mockKosList = [];
  static bool _webDataLoaded = false;

  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  // ======================== WEB PERSISTENCE ========================

  /// Load mock data from SharedPreferences on web
  Future<void> _loadWebData() async {
    if (!kIsWeb || _webDataLoaded) return;

    final prefs = await SharedPreferences.getInstance();
    final initialized = prefs.getBool(_keyInitialized) ?? false;

    if (initialized) {
      // Load users
      final usersJson = prefs.getString(_keyUsers);
      if (usersJson != null) {
        final List<dynamic> decoded = jsonDecode(usersJson);
        _mockUsers = decoded.map((e) => UserModel.fromMap(Map<String, dynamic>.from(e))).toList();
      }

      // Load kos
      final kosJson = prefs.getString(_keyKosList);
      if (kosJson != null) {
        final List<dynamic> decoded = jsonDecode(kosJson);
        _mockKosList = decoded.map((e) => KosModel.fromMap(Map<String, dynamic>.from(e))).toList();
      }

      // Load messages
      final messagesJson = prefs.getString(_keyMessages);
      if (messagesJson != null) {
        final List<dynamic> decoded = jsonDecode(messagesJson);
        _mockMessages = decoded.map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } else {
      // First time: set default data
      _mockUsers = [
        UserModel(
          id: 1,
          username: 'admin',
          password: 'password123',
          email: 'admin@gmail.com',
          role: 'admin',
        )
      ];

      _mockKosList = [
        KosModel(
          id: 1,
          namaKos: 'Kos Putri Sakinah',
          jenisKos: 'Putri',
          harga: 500000,
          fasilitas: 'WiFi, AC, Kamar Mandi Dalam, Dapur Bersama, Parkir Motor',
          latitude: -8.169123,
          longitude: 113.716456,
          imageAsset: 'kos1',
          noWa: '081234567890',
        ),
        KosModel(
          id: 2,
          namaKos: 'Kos Putra Barokah',
          jenisKos: 'Putra',
          harga: 450000,
          fasilitas: 'WiFi, Kipas Angin, Kamar Mandi Luar, Parkir Motor & Mobil',
          latitude: -8.172544,
          longitude: 113.721098,
          imageAsset: 'kos2',
          noWa: '081234567890',
        ),
        KosModel(
          id: 3,
          namaKos: 'Kos Eksklusif Jember',
          jenisKos: 'Campur',
          harga: 1200000,
          fasilitas: 'WiFi Fiber, AC, TV, Kamar Mandi Dalam, Dapur Pribadi, Parkir, Keamanan 24 Jam',
          latitude: -8.165432,
          longitude: 113.719876,
          imageAsset: 'kos3',
          noWa: '081234567890',
        ),
        KosModel(
          id: 4,
          namaKos: 'Kos Flamboyan',
          jenisKos: 'Putri',
          harga: 650000,
          fasilitas: 'WiFi, AC, Kamar Mandi Dalam, Laundry, Dapur Bersama',
          latitude: -8.174210,
          longitude: 113.714567,
          imageAsset: 'kos4',
          noWa: '081234567890',
        ),
        KosModel(
          id: 5,
          namaKos: 'Kos Griya Mahasiswa',
          jenisKos: 'Campur',
          harga: 750000,
          fasilitas: 'WiFi, AC, Kamar Mandi Dalam, Masjid Dekat, Parkir Luas',
          latitude: -8.167890,
          longitude: 113.723456,
          imageAsset: 'kos5',
          noWa: '081234567890',
        ),
      ];

      _mockMessages = [];

      // Save initial data
      await _saveWebData();
    }

    _webDataLoaded = true;
  }

  /// Save all mock data to SharedPreferences
  Future<void> _saveWebData() async {
    if (!kIsWeb) return;
    final prefs = await SharedPreferences.getInstance();

    // Save users
    final usersJson = jsonEncode(_mockUsers.map((u) => u.toMap()).toList());
    await prefs.setString(_keyUsers, usersJson);

    // Save kos
    final kosJson = jsonEncode(_mockKosList.map((k) => k.toMap()).toList());
    await prefs.setString(_keyKosList, kosJson);

    // Save messages
    final messagesJson = jsonEncode(_mockMessages);
    await prefs.setString(_keyMessages, messagesJson);

    // Mark as initialized
    await prefs.setBool(_keyInitialized, true);
  }

  // ======================== DATABASE INIT ========================

  Future<Database> get database async {
    if (kIsWeb) {
      throw UnsupportedError('SQLite is not supported on Web. Using Mock Memory Database instead.');
    }
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'kos_jember.db');

    return await openDatabase(
      path,
      version: 5,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 5) {
      await db.execute('DROP TABLE IF EXISTS users');
      await db.execute('DROP TABLE IF EXISTS kos_locations');
      await db.execute('DROP TABLE IF EXISTS messages');
      await _onCreate(db, newVersion);
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    // Create users table
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL UNIQUE,
        password TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        photo_url TEXT,
        role TEXT NOT NULL DEFAULT 'user'
      )
    ''');

    // Create kos_locations table
    await db.execute('''
      CREATE TABLE kos_locations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama_kos TEXT NOT NULL,
        jenis_kos TEXT NOT NULL,
        harga INTEGER NOT NULL,
        fasilitas TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        image_asset TEXT NOT NULL,
        image_path TEXT,
        no_wa TEXT,
        user_id INTEGER
      )
    ''');

    // Create messages table
    await db.execute('''
      CREATE TABLE messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sender_id INTEGER NOT NULL,
        receiver_id INTEGER NOT NULL,
        kos_id INTEGER,
        message TEXT NOT NULL,
        timestamp TEXT NOT NULL
      )
    ''');

    // Insert dummy kos data
    await _insertDummyData(db);
  }

  Future<void> _insertDummyData(Database db) async {
    final defaultKosList = [
      KosModel(
        namaKos: 'Kos Putri Sakinah',
        jenisKos: 'Putri',
        harga: 500000,
        fasilitas: 'WiFi, AC, Kamar Mandi Dalam, Dapur Bersama, Parkir Motor',
        latitude: -8.169123,
        longitude: 113.716456,
        imageAsset: 'kos1',
        noWa: '081234567890',
      ),
      KosModel(
        namaKos: 'Kos Putra Barokah',
        jenisKos: 'Putra',
        harga: 450000,
        fasilitas: 'WiFi, Kipas Angin, Kamar Mandi Luar, Parkir Motor & Mobil',
        latitude: -8.172544,
        longitude: 113.721098,
        imageAsset: 'kos2',
        noWa: '081234567890',
      ),
      KosModel(
        namaKos: 'Kos Eksklusif Jember',
        jenisKos: 'Campur',
        harga: 1200000,
        fasilitas: 'WiFi Fiber, AC, TV, Kamar Mandi Dalam, Dapur Pribadi, Parkir, Keamanan 24 Jam',
        latitude: -8.165432,
        longitude: 113.719876,
        imageAsset: 'kos3',
        noWa: '081234567890',
      ),
      KosModel(
        namaKos: 'Kos Flamboyan',
        jenisKos: 'Putri',
        harga: 650000,
        fasilitas: 'WiFi, AC, Kamar Mandi Dalam, Laundry, Dapur Bersama',
        latitude: -8.174210,
        longitude: 113.714567,
        imageAsset: 'kos4',
        noWa: '081234567890',
      ),
      KosModel(
        namaKos: 'Kos Griya Mahasiswa',
        jenisKos: 'Campur',
        harga: 750000,
        fasilitas: 'WiFi, AC, Kamar Mandi Dalam, Masjid Dekat, Parkir Luas',
        latitude: -8.167890,
        longitude: 113.723456,
        imageAsset: 'kos5',
        noWa: '081234567890',
      ),
    ];

    for (final kos in defaultKosList) {
      final map = kos.toMap()..remove('id');
      map['user_id'] = 1;
      await db.insert('kos_locations', map);
    }
  }

  // ======================== USER OPERATIONS ========================

  Future<int> insertUser(UserModel user) async {
    if (kIsWeb) {
      await _loadWebData();
      final id = _mockUsers.isNotEmpty ? (_mockUsers.map((u) => u.id ?? 0).reduce((a, b) => a > b ? a : b) + 1) : 1;
      final newUser = user.copyWith(id: id);
      _mockUsers.add(newUser);
      await _saveWebData();
      return id;
    }

    final db = await database;
    return await db.insert(
      'users',
      user.toMap()..remove('id'),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<UserModel?> loginUser(String username, String password) async {
    if (kIsWeb) {
      await _loadWebData();
      try {
        return _mockUsers.firstWhere(
          (u) => u.username == username && u.password == password,
        );
      } catch (_) {
        return null;
      }
    }

    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      where: 'username = ? AND password = ?',
      whereArgs: [username, password],
    );
    if (maps.isEmpty) return null;
    return UserModel.fromMap(maps.first);
  }

  Future<bool> isUsernameExists(String username) async {
    if (kIsWeb) {
      await _loadWebData();
      return _mockUsers.any((u) => u.username.toLowerCase() == username.toLowerCase());
    }

    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      where: 'username = ?',
      whereArgs: [username],
    );
    return maps.isNotEmpty;
  }

  Future<bool> isEmailExists(String email) async {
    if (kIsWeb) {
      await _loadWebData();
      return _mockUsers.any((u) => u.email.toLowerCase() == email.toLowerCase());
    }

    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email],
    );
    return maps.isNotEmpty;
  }

  Future<int> updateUser(UserModel user) async {
    if (kIsWeb) {
      await _loadWebData();
      final index = _mockUsers.indexWhere((u) => u.id == user.id);
      if (index != -1) {
        _mockUsers[index] = user;
        await _saveWebData();
        return 1;
      }
      return 0;
    }

    final db = await database;
    return await db.update(
      'users',
      user.toMap(),
      where: 'id = ?',
      whereArgs: [user.id],
    );
  }

  Future<UserModel?> getUserById(int id) async {
    if (kIsWeb) {
      await _loadWebData();
      try {
        return _mockUsers.firstWhere((u) => u.id == id);
      } catch (_) {
        return null;
      }
    }

    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isEmpty) return null;
    return UserModel.fromMap(maps.first);
  }

  // ======================== KOS OPERATIONS ========================

  Future<List<KosModel>> getAllKos() async {
    if (kIsWeb) {
      await _loadWebData();
      return List.from(_mockKosList);
    }

    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('kos_locations');
    return List.generate(maps.length, (i) => KosModel.fromMap(maps[i]));
  }

  Future<List<KosModel>> searchKos(String keyword) async {
    if (kIsWeb) {
      await _loadWebData();
      return _mockKosList.where((k) {
        return k.namaKos.toLowerCase().contains(keyword.toLowerCase()) ||
            k.jenisKos.toLowerCase().contains(keyword.toLowerCase()) ||
            k.fasilitas.toLowerCase().contains(keyword.toLowerCase());
      }).toList();
    }

    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'kos_locations',
      where: 'nama_kos LIKE ? OR jenis_kos LIKE ? OR fasilitas LIKE ?',
      whereArgs: ['%$keyword%', '%$keyword%', '%$keyword%'],
    );
    return List.generate(maps.length, (i) => KosModel.fromMap(maps[i]));
  }

  Future<int> insertKos(KosModel kos) async {
    if (kIsWeb) {
      await _loadWebData();
      final id = _mockKosList.isNotEmpty ? (_mockKosList.map((k) => k.id ?? 0).reduce((a, b) => a > b ? a : b) + 1) : 1;
      final newKos = KosModel(
        id: id,
        namaKos: kos.namaKos,
        jenisKos: kos.jenisKos,
        harga: kos.harga,
        fasilitas: kos.fasilitas,
        latitude: kos.latitude,
        longitude: kos.longitude,
        imageAsset: kos.imageAsset,
        imagePath: kos.imagePath,
        noWa: kos.noWa,
        userId: kos.userId,
      );
      _mockKosList.add(newKos);
      await _saveWebData();
      return id;
    }

    final db = await database;
    return await db.insert(
      'kos_locations',
      kos.toMap()..remove('id'),
    );
  }

  Future<int> updateKos(KosModel kos) async {
    if (kIsWeb) {
      await _loadWebData();
      final index = _mockKosList.indexWhere((k) => k.id == kos.id);
      if (index != -1) {
        _mockKosList[index] = kos;
        await _saveWebData();
        return 1;
      }
      return 0;
    }

    final db = await database;
    return await db.update(
      'kos_locations',
      kos.toMap(),
      where: 'id = ?',
      whereArgs: [kos.id],
    );
  }

  Future<int> deleteKos(int id) async {
    if (kIsWeb) {
      await _loadWebData();
      final index = _mockKosList.indexWhere((k) => k.id == id);
      if (index != -1) {
        _mockKosList.removeAt(index);
        await _saveWebData();
        return 1;
      }
      return 0;
    }

    final db = await database;
    return await db.delete(
      'kos_locations',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ======================== CHAT / MESSAGE OPERATIONS ========================

  Future<int> insertMessage(int senderId, int receiverId, int? kosId, String message) async {
    final timestamp = DateTime.now().toIso8601String();
    if (kIsWeb) {
      await _loadWebData();
      final id = _mockMessages.isNotEmpty ? ((_mockMessages.map((m) => m['id'] as int).reduce((a, b) => a > b ? a : b)) + 1) : 1;
      _mockMessages.add({
        'id': id,
        'sender_id': senderId,
        'receiver_id': receiverId,
        'kos_id': kosId,
        'message': message,
        'timestamp': timestamp,
      });
      await _saveWebData();
      return id;
    }

    final db = await database;
    return await db.insert('messages', {
      'sender_id': senderId,
      'receiver_id': receiverId,
      'kos_id': kosId,
      'message': message,
      'timestamp': timestamp,
    });
  }

  Future<List<Map<String, dynamic>>> getMessagesBetweenUsers(int user1Id, int user2Id) async {
    if (kIsWeb) {
      await _loadWebData();
      final list = _mockMessages.where((m) {
        final s = m['sender_id'] as int;
        final r = m['receiver_id'] as int;
        return (s == user1Id && r == user2Id) || (s == user2Id && r == user1Id);
      }).toList();
      // Sort by id or timestamp
      list.sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
      return list;
    }

    final db = await database;
    return await db.query(
      'messages',
      where: '(sender_id = ? AND receiver_id = ?) OR (sender_id = ? AND receiver_id = ?)',
      whereArgs: [user1Id, user2Id, user2Id, user1Id],
      orderBy: 'timestamp ASC',
    );
  }

  Future<List<UserModel>> getActiveChatPartners(int currentUserId) async {
    if (kIsWeb) {
      await _loadWebData();
      final partnerIds = <int>{};
      for (final m in _mockMessages) {
        final s = m['sender_id'] as int;
        final r = m['receiver_id'] as int;
        if (s == currentUserId) partnerIds.add(r);
        if (r == currentUserId) partnerIds.add(s);
      }

      final List<UserModel> list = [];
      for (final pid in partnerIds) {
        final user = await getUserById(pid);
        if (user != null) list.add(user);
      }
      return list;
    }

    final db = await database;
    final List<Map<String, dynamic>> results = await db.rawQuery('''
      SELECT DISTINCT partner_id FROM (
        SELECT receiver_id AS partner_id FROM messages WHERE sender_id = ?
        UNION
        SELECT sender_id AS partner_id FROM messages WHERE receiver_id = ?
      )
    ''', [currentUserId, currentUserId]);

    final List<UserModel> list = [];
    for (final row in results) {
      final pid = row['partner_id'] as int;
      final user = await getUserById(pid);
      if (user != null) list.add(user);
    }
    return list;
  }
}
