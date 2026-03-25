import 'package:mongo_dart/mongo_dart.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:logbook_app_001/features/logbook/models/log_model.dart';
import 'package:logbook_app_001/helpers/log_helper.dart';

class MongoService {
  static final MongoService _instance = MongoService._internal();

  Db? _db;
  DbCollection? _collection;       // 'logs' collection
  DbCollection? _usersCollection;  // 'users' collection — for login profiles

  final String _source = "mongo_service.dart";

  factory MongoService() => _instance;
  MongoService._internal();

  // ── Network check ─────────────────────────────────────────────────────────
  Future<bool> _isNetworkAvailable() async {
    final result = await Connectivity().checkConnectivity();
    if (result == ConnectivityResult.none) {
      await LogHelper.writeLog(
        "WARNING: Tidak ada koneksi internet — operasi Cloud dibatalkan",
        source: _source,
        level: 1,
      );
      return false;
    }
    return true;
  }

  // ── Ensure connection is alive before every operation ─────────────────────
  // FIX: After going offline and back online, _db exists but isConnected=false.
  // _getSafeCollection only checked _collection null, not the connection state.
  // This method closes the stale connection and reopens it cleanly.
  Future<void> _ensureConnected() async {
    if (_db != null) {
      try { await _db!.close(); } catch (_) {}
      _db = null;
      _collection = null;
      _usersCollection = null;
    }

    await LogHelper.writeLog(
      "INFO: Membuka koneksi segar ke Atlas...",
      source: _source,
      level: 2,
    );

    await connect();
  }

  Future<DbCollection> _getSafeCollection() async {
    await _ensureConnected();
    return _collection!;
  }

  // ── CONNECT ───────────────────────────────────────────────────────────────
  Future<void> connect() async {
    // Already connected — skip
    if (_db != null && _db!.isConnected) return;

    if (!await _isNetworkAvailable()) {
      throw Exception(
          "Offline Mode: Tidak ada koneksi internet untuk terhubung ke Atlas.");
    }

    try {
      final mongoUrl = dotenv.env['MONGO_URL'];
      final collectionName = dotenv.env['MONGO_COLLECTION'] ?? 'logs';
      final usersCollectionName =
          dotenv.env['MONGO_USERS_COLLECTION'] ?? 'users';

      if (mongoUrl == null) {
        throw Exception("Missing MONGO_URL in .env");
      }

      _db = await Db.create(mongoUrl);

      await _db!.open().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception(
              "Koneksi Timeout (15s). Periksa IP Whitelist (0.0.0.0/0) atau sinyal jaringan.");
        },
      );

      _collection = _db!.collection(collectionName);
      _usersCollection = _db!.collection(usersCollectionName);

      await LogHelper.writeLog(
        "SUCCESS: Connected to MongoDB Atlas",
        source: _source,
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog(
        "ERROR: Connection Failed - $e",
        source: _source,
        level: 1,
      );
      rethrow;
    }
  }

  // ── AUTH: Fetch user profile by username ──────────────────────────────────
  Future<Map<String, dynamic>?> getUserByUsername(String username) async {
    if (!await _isNetworkAvailable()) return null;

    try {
      await _ensureConnected();

      final result = await _usersCollection!
          .findOne(where.eq('username', username));

      if (result != null) {
        await LogHelper.writeLog(
          "AUTH: User '$username' ditemukan di Atlas",
          source: _source,
          level: 2,
        );
      } else {
        await LogHelper.writeLog(
          "AUTH: User '$username' tidak ditemukan di koleksi users",
          source: _source,
          level: 1,
        );
      }

      return result;
    } catch (e) {
      await LogHelper.writeLog(
        "AUTH: getUserByUsername gagal - $e",
        source: _source,
        level: 1,
      );
      return null;
    }
  }

  // ── LOGS CRUD ─────────────────────────────────────────────────────────────

  /// READ: Fetch logs filtered by teamId
  Future<List<LogModel>> getLogs(String teamId) async {
    if (teamId.isEmpty) return [];
    if (!await _isNetworkAvailable()) return [];

    try {
      final collection = await _getSafeCollection();
      await LogHelper.writeLog(
        "INFO: Fetching data for Team: $teamId",
        source: _source,
        level: 3, 
        /// DEBUG level for detailed fetch info, can be toggled off in production
      );
      final List<Map<String, dynamic>> data =
          await collection.find(where.eq('teamId', teamId)).toList();
      return data.map((json) => LogModel.fromMap(json)).toList();
    } catch (e) {
      await LogHelper.writeLog(
        "ERROR: Fetch Failed - $e",
        source: _source,
        level: 1,
      );
      return [];
    }
  }

  /// Check if a username already exists
  Future<bool> usernameExists(String username) async {
    if (!await _isNetworkAvailable()) return false;
    try {
      await _ensureConnected();
      final result = await _usersCollection!
          .findOne(where.eq('username', username));
      return result != null;
    } catch (e) {
      await LogHelper.writeLog("AUTH: usernameExists error - $e",
          source: _source, level: 1);
      return false;
    }
  }

  /// Check if a teamId exists and return its current Ketua count
  Future<Map<String, dynamic>> getTeamInfo(String teamId) async {
    if (!await _isNetworkAvailable()) {
      return {'exists': false, 'hasKetua': false};
    }
    try {
      await _ensureConnected();
      // Find any member of this team
      final members = await _usersCollection!
          .find(where.eq('teamId', teamId))
          .toList();
      if (members.isEmpty) return {'exists': false, 'hasKetua': false};
      final hasKetua = members.any((m) => m['role'] == 'Ketua');
      return {'exists': true, 'hasKetua': hasKetua};
    } catch (e) {
      await LogHelper.writeLog("AUTH: getTeamInfo error - $e",
          source: _source, level: 1);
      return {'exists': false, 'hasKetua': false};
    }
  }

  /// Register a new user into the users collection
  Future<void> registerUser({
    required String username,
    required String password,
    required String role,
    required String teamId,
  }) async {
    if (!await _isNetworkAvailable()) {
      throw Exception("Offline: tidak bisa mendaftar tanpa koneksi internet.");
    }
    try {
      await _ensureConnected();
      await _usersCollection!.insertOne({
        'uid': username,
        'username': username,
        'password': password, // In production: hash this
        'role': role,
        'teamId': teamId,
      });
      await LogHelper.writeLog(
        "AUTH: User '$username' berhasil didaftarkan ke tim '$teamId' sebagai $role",
        source: _source, level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog("AUTH: registerUser error - $e",
          source: _source, level: 1);
      rethrow;
    }
  }

  /// CREATE
  Future<void> insertLog(LogModel log) async {
    if (!await _isNetworkAvailable()) {
      throw Exception("Offline: insertLog dibatalkan.");
    }
    try {
      final collection = await _getSafeCollection();

      // FIX: Strip pending_ or null id before sending to Atlas.
      // If we leave a 'pending_<timestamp>' string as _id, Atlas stores it
      // as a string instead of generating a proper ObjectId, which breaks
      // all future where.id() queries on that document.
      final Map<String, dynamic> doc = log.toMap();
      if (doc['_id'] == null ||
          (doc['_id'] is String &&
              (doc['_id'] as String).startsWith('pending_'))) {
        doc.remove('_id');
      }

      await collection.insertOne(doc);
      await LogHelper.writeLog(
        "SUCCESS: Inserted '${log.title}'",
        source: _source,
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog(
        "ERROR: Insert Failed - $e",
        source: _source,
        level: 1,
      );
      rethrow;
    }
  }

  /// UPDATE
  Future<void> updateLog(LogModel log) async {
    if (!await _isNetworkAvailable()) {
      throw Exception("Offline: updateLog dibatalkan.");
    }
    try {
      final collection = await _getSafeCollection();
      if (log.id == null || log.id!.isEmpty || log.id!.startsWith('pending_')) {
        throw Exception("Cannot update: invalid log id '${log.id}'");
      }
      await collection.replaceOne(
          where.id(ObjectId.fromHexString(log.id!)), log.toMap());
      await LogHelper.writeLog(
        "DATABASE: Update '${log.title}' Berhasil",
        source: _source,
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog(
        "DATABASE: Update Gagal - $e",
        source: _source,
        level: 1,
      );
      rethrow;
    }
  }

  /// DELETE
  Future<void> deleteLog(String id) async {
    if (id.isEmpty || id.startsWith('pending_')) return;
    if (!await _isNetworkAvailable()) {
      throw Exception("Offline: deleteLog dibatalkan.");
    }
    try {
      final collection = await _getSafeCollection();
      await collection.remove(where.id(ObjectId.fromHexString(id)));
      await LogHelper.writeLog(
        "DATABASE: Delete Berhasil",
        source: _source,
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog(
        "DATABASE: Delete Gagal - $e",
        source: _source,
        level: 1,
      );
      rethrow;
    }
  }

  Future<void> close() async {
    if (_db != null) await _db!.close();
  }
}