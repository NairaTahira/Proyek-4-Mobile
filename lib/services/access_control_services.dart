import 'package:flutter_dotenv/flutter_dotenv.dart';

class AccessControlService {
  static List<String> get availableRoles =>
      dotenv.env['APP_ROLES']?.split(',') ?? ['Anggota'];

  static const String actionCreate = 'create';
  static const String actionRead   = 'read';
  static const String actionUpdate = 'update';
  static const String actionDelete = 'delete';

  /// Returns true if [username] or [role] is allowed to perform [action].
  ///
  /// Rules:
  ///   - username == 'admin'  → always allowed (superadmin, no restrictions)
  ///   - role == 'Ketua'      → always allowed (team lead, full access)
  ///   - everyone else        → can create & read freely,
  ///                            but update/delete only if isOwner == true
  static bool canPerform(
    String role,
    String action, {
    bool isOwner = false,
    String username = '',
  }) {
    // ── Superadmin: admin username bypasses all checks ────────────────────
    if (username.trim().toLowerCase() == 'admin') return true;

    // ── Ketua: full access to everything ─────────────────────────────────
    if (role.trim() == 'Ketua') return true;

    // ── Read & Create: open to all authenticated users ────────────────────
    if (action == actionRead || action == actionCreate) return true;

    // ── Update & Delete: only the owner of the log ────────────────────────
    if (action == actionUpdate || action == actionDelete) return isOwner;

    return false;
  }
}