import 'package:logbook_app_001/services/mongo_service.dart';
import 'package:logbook_app_001/helpers/log_helper.dart';

class LoginController {
  // ── Local credential store (unchanged from your original) ─────────────────
  // Passwords here act as the first gate before we hit the database.
  // In production you would hash these, but for the lab this is fine.
  final Map<String, String> _users = {
    "admin": "123",
    "naira": "nt123",
    "user3": "password123",
  };

  int _failedAttempts = 0;
  bool _isLocked = false;

  bool get isLocked => _isLocked;

  // ── Step 1: Validate credentials locally (instant, no network needed) ─────
  // Returns true only if the username exists AND the password matches.
  // Side-effect: increments failed attempts and sets lock flag if needed.
  Future<bool> validateCredentials(String username, String password) async {
    // 1. Check hardcoded/local users first (for dev/offline)
    if (_users.containsKey(username) && _users[username] == password) {
      _failedAttempts = 0;
      _isLocked = false;
      return true;
    } 

    // 2. NEW LOGIC: Check MongoDB Atlas if not found in local map
    try {
      await MongoService().connect();
      final userDoc = await MongoService().getUserByUsername(username);
      
      // In a real app, you'd compare hashed passwords. 
      // For your lab, we check the 'password' field directly.
      if (userDoc != null && userDoc['password'] == password) {
        _users[username] = password; 
        _failedAttempts = 0;
        _isLocked = false;
        return true;
      }
    } catch (e) {
      print("Database auth error: $e");
    }

    // 3. Fallback: Failed
    _failedAttempts++;
    if (_failedAttempts >= 3) _isLocked = true;
    return false;
  }

  // ── Step 2: Connect to Atlas and fetch the user's full profile ────────────
  // Called AFTER validateCredentials returns true.
  // Returns a Map with uid, username, role, and teamId pulled from the
  // 'users' collection in MongoDB, so every field is real cloud data.
  //
  // If the user document doesn't exist yet in Atlas (e.g. first run),
  // we fall back to safe defaults so the app still works.
  Future<Map<String, dynamic>> fetchUserProfile(String username) async {
    await LogHelper.writeLog(
      "AUTH: Menghubungkan ke Atlas untuk profil '$username'...",
      source: "login_controller.dart",
      level: 2,
    );

    try {
      // Ensure MongoDB connection is open (MongoService is a singleton,
      // so this is a no-op if already connected)
      await MongoService().connect();

      // Fetch the matching user document from the 'users' collection
      final Map<String, dynamic>? userDoc =
          await MongoService().getUserByUsername(username);

      if (userDoc != null) {
        await LogHelper.writeLog(
          "AUTH: Profil ditemukan — role: ${userDoc['role']}, team: ${userDoc['teamId']}",
          source: "login_controller.dart",
          level: 2,
        );

        return {
          'uid': userDoc['uid']?.toString() ?? username,
          'username': username,
          'role': userDoc['role'] ?? 'Anggota',
          'teamId': userDoc['teamId'] ?? 'no_team',
        };
      } else {
        // Document not found — create a safe default profile
        await LogHelper.writeLog(
          "AUTH: Dokumen user tidak ditemukan di Atlas — menggunakan default",
          source: "login_controller.dart",
          level: 1,
        );

        return {
          'uid': username,
          'username': username,
          'role': 'Anggota',
          'teamId': 'no_team',
        };
      }
    } catch (e) {
      await LogHelper.writeLog(
        "AUTH: Gagal mengambil profil dari Atlas — $e",
        source: "login_controller.dart",
        level: 1,
      );

      // Return offline-safe defaults so the app doesn't crash
      return {
        'uid': username,
        'username': username,
        'role': 'Anggota',
        'teamId': 'no_team',
      };
    }
  }

  void resetLock() {
    _isLocked = false;
    _failedAttempts = 0;
  }

  /// Generates a short readable team code from a team name
  /// Example: "Tim Mektra 22" → "MEKTRA22"
  static String generateTeamCode(String teamName) {
    final cleaned = teamName.trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    // Take first 8 chars max, pad with timestamp suffix if too short
    final base = cleaned.length >= 4
        ? cleaned.substring(0, cleaned.length.clamp(0, 8))
        : cleaned;
    return base.isEmpty
        ? 'TEAM${DateTime.now().millisecondsSinceEpoch % 10000}'
        : base;
  }

  /// Full signup flow with team validation
  /// Returns a result map with 'success', 'message', and optionally 'teamId' & 'role'
  Future<Map<String, dynamic>> signUp({
    required String username,
    required String password,
    required bool isCreatingTeam,
    String teamName = '',   // used when isCreatingTeam = true
    String teamCode = '',   // used when isCreatingTeam = false (joining)
  }) async {
    // ── Basic validation ───────────────────────────────────────────────────
    if (username.trim().isEmpty || password.trim().isEmpty) {
      return {'success': false, 'message': 'Username dan password tidak boleh kosong.'};
    }
    if (username.trim().length < 3) {
      return {'success': false, 'message': 'Username minimal 3 karakter.'};
    }
    if (password.trim().length < 3) {
      return {'success': false, 'message': 'Password minimal 3 karakter.'};
    }

    try {
      // ── Check duplicate username ───────────────────────────────────────
      final exists = await MongoService().usernameExists(username.trim());
      if (exists) {
        return {'success': false, 'message': 'Username "$username" sudah digunakan.'};
      }

      String finalTeamId;
      String finalRole;

      if (isCreatingTeam) {
        // ── CREATE new team ──────────────────────────────────────────────
        if (teamName.trim().isEmpty) {
          return {'success': false, 'message': 'Nama tim tidak boleh kosong.'};
        }
        finalTeamId = generateTeamCode(teamName.trim());
        finalRole = 'Ketua'; // Creator is always Ketua

        // Make sure this team code isn't already taken
        final teamInfo = await MongoService().getTeamInfo(finalTeamId);
        if (teamInfo['exists'] == true) {
          return {
            'success': false,
            'message': 'Kode tim "$finalTeamId" sudah ada. Coba nama tim yang berbeda.'
          };
        }
      } else {
        // ── JOIN existing team ───────────────────────────────────────────
        if (teamCode.trim().isEmpty) {
          return {'success': false, 'message': 'Kode tim tidak boleh kosong.'};
        }
        finalTeamId = teamCode.trim().toUpperCase();
        final teamInfo = await MongoService().getTeamInfo(finalTeamId);

        if (teamInfo['exists'] == false) {
          return {
            'success': false,
            'message': 'Tim "$finalTeamId" tidak ditemukan. Periksa kode tim Anda.'
          };
        }

        // Role enforcement: if team already has a Ketua, force Anggota
        if (teamInfo['hasKetua'] == true) {
          finalRole = 'Anggota';
        } else {
          // No Ketua yet — this user becomes Ketua
          finalRole = 'Ketua';
        }
      }

      // ── Save to Atlas ──────────────────────────────────────────────────
      await MongoService().registerUser(
        username: username.trim(),
        password: password.trim(),
        role: finalRole,
        teamId: finalTeamId,
      );

      // ── Also add to local _users map so login works immediately ───────
      _users[username.trim()] = password.trim();

      return {
        'success': true,
        'message': isCreatingTeam
            ? 'Tim "$finalTeamId" berhasil dibuat! Bagikan kode ini ke anggota tim Anda.'
            : finalRole == 'Ketua'
                ? 'Berhasil bergabung sebagai Ketua tim "$finalTeamId".'
                : 'Berhasil bergabung sebagai Anggota tim "$finalTeamId".',
        'teamId': finalTeamId,
        'role': finalRole,
      };
    } catch (e) {
      return {'success': false, 'message': 'Gagal mendaftar: $e'};
    }
  }
}