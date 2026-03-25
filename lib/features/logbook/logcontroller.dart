import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:logbook_app_001/features/logbook/models/log_model.dart';
import 'package:logbook_app_001/services/mongo_service.dart';
import 'package:logbook_app_001/helpers/log_helper.dart';

class LogController {
  final ValueNotifier<List<LogModel>> logsNotifier =
      ValueNotifier<List<LogModel>>([]);
  final ValueNotifier<bool> isLoading = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isOnline = ValueNotifier<bool>(true);

  final Box<LogModel> _myBox = Hive.box<LogModel>('offline_logs');

  List<LogModel> _allLogs = [];
  String _currentSearch = '';
  String _currentTeamId = '';

  final String userId;
  final String userRole;

  LogController({String? userId, String? userRole})
      : userId = userId ?? '',
        userRole = userRole ?? '' {
    _listenToConnectivity();
  }

  // ── Connectivity listener ─────────────────────────────────────────────────
  void _listenToConnectivity() {
    Connectivity().onConnectivityChanged.listen((result) async {
      final bool online = result != ConnectivityResult.none;

      // Small delay — give the OS a moment to fully establish the connection
      // before we try to open a TCP socket to Atlas
      if (online) await Future.delayed(const Duration(seconds: 2));

      isOnline.value = online;

      if (online) {
        await LogHelper.writeLog(
          "NETWORK: Koneksi pulih — memulai sinkronisasi pending...",
          source: "log_controller.dart",
          level: 2,
        );
        await _syncPendingLogs();
      } else {
        await LogHelper.writeLog(
          "NETWORK: Koneksi terputus — beralih ke mode offline",
          source: "log_controller.dart",
          level: 1,
        );
      }
    });
  }

  Future<bool> _checkOnline() async {
    final result = await Connectivity().checkConnectivity();
    final bool online = result != ConnectivityResult.none;
    isOnline.value = online;
    return online;
  }

  // ── Sync pending logs to Atlas ────────────────────────────────────────────
  // Called automatically when connectivity is restored.
  // Pending logs are identified by the 'pending_' prefix on their id.
  // After a successful upload:
  //   1. The pending entry is removed from Hive
  //   2. The full list is re-fetched from Atlas so Hive gets the real _id
  Future<void> _syncPendingLogs() async {
    final List<LogModel> pending = _myBox.values
        .where((log) => log.id != null && log.id!.startsWith('pending_'))
        .toList();

    if (pending.isEmpty) {
      await LogHelper.writeLog(
        "SYNC: Tidak ada catatan pending",
        source: "log_controller.dart",
        level: 2,
      );
      return;
    }

    await LogHelper.writeLog(
      "SYNC: ${pending.length} catatan pending ditemukan — mengunggah...",
      source: "log_controller.dart",
      level: 2,
    );

    int successCount = 0;

    for (final LogModel log in pending) {
      try {
        // MongoService.insertLog strips the pending_ id so Atlas creates a
        // fresh ObjectId — no collision risk
        await MongoService().insertLog(log);

        // Remove the pending copy from Hive immediately after upload
        final int hiveIdx =
            _myBox.values.toList().indexWhere((l) => l.id == log.id);
        if (hiveIdx != -1) await _myBox.deleteAt(hiveIdx);

        successCount++;
        await LogHelper.writeLog(
          "SYNC: '${log.title}' berhasil diunggah ke Atlas",
          source: "log_controller.dart",
          level: 2,
        );
      } catch (e) {
        // Leave the pending entry in Hive — will retry on next reconnect
        await LogHelper.writeLog(
          "SYNC: Gagal unggah '${log.title}' — akan coba lagi: $e",
          source: "log_controller.dart",
          level: 1,
        );
      }
    }

    // If any log was uploaded, re-fetch Atlas so the list shows real ids
    if (successCount > 0 && _currentTeamId.isNotEmpty) {
      await LogHelper.writeLog(
        "SYNC: $successCount log diunggah — menyegarkan data dari Atlas...",
        source: "log_controller.dart",
        level: 2,
      );
      await _refreshFromAtlas(_currentTeamId);
    }
  }

  // Fetches fresh data from Atlas and merges with remaining pending entries
  Future<void> _refreshFromAtlas(String teamId) async {
    try {
      final List<LogModel> cloudData = await MongoService().getLogs(teamId);

      // Keep any pending logs that are still waiting (upload may have failed)
      final List<LogModel> stillPending = _myBox.values
          .where((log) =>
              log.teamId == teamId &&
              log.id != null &&
              log.id!.startsWith('pending_'))
          .toList();

      await _myBox.clear();
      await _myBox.addAll([...cloudData, ...stillPending]);

      _allLogs = [...cloudData, ...stillPending];
      _applyFilters();

      await LogHelper.writeLog(
        "SYNC: ${cloudData.length} log dari Atlas + ${stillPending.length} masih pending",
        source: "log_controller.dart",
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog(
        "SYNC: Gagal refresh dari Atlas — $e",
        source: "log_controller.dart",
        level: 1,
      );
    }
  }

  // ── LOAD ──────────────────────────────────────────────────────────────────
  Future<void> loadLogs(String teamId) async {
    if (teamId.isEmpty) return;
    _currentTeamId = teamId;

    isLoading.value = true;

    // Show Hive cache immediately — screen is never blank
    _allLogs = _myBox.values.where((log) => log.teamId == teamId).toList();
    _applyFilters();
    isLoading.value = false;

    final bool online = await _checkOnline();
    if (!online) {
      await LogHelper.writeLog(
        "OFFLINE: Menampilkan ${_allLogs.length} log dari cache Hive",
        source: "log_controller.dart",
        level: 1,
      );
      return;
    }

    await _refreshFromAtlas(teamId);
  }

  // ── ADD ───────────────────────────────────────────────────────────────────
  Future<void> addLog(
    String title,
    String desc,
    String teamId, {
    String category = 'Software',
    bool isPublic = true,

  }) async {
    if (title.trim().isEmpty) return;

    final bool online = await _checkOnline();

    if (online) {
      // Online: send to Atlas, then re-fetch so we get the real Atlas _id
      final LogModel newLog = LogModel(
        id: null, // Let Atlas assign the ObjectId
        title: title.trim(),
        description: desc,
        date: DateTime.now().toString(),
        authorId: userId.isEmpty ? 'unknown_user' : userId,
        teamId: teamId.isEmpty ? 'no_team' : teamId,
        category: category,
        isPublic: isPublic,
      );

      try {
        await MongoService().insertLog(newLog);
        await _syncPendingLogs();  
        await _refreshFromAtlas(teamId);
        await LogHelper.writeLog(
          "SUCCESS: '${newLog.title}' disimpan ke Atlas",
          source: "log_controller.dart",
          level: 2,
        );
      } catch (e) {
        // Atlas failed — save as pending so it syncs on reconnect
        await _savePending(title, desc, teamId, category);
        await LogHelper.writeLog(
          "WARNING: Atlas gagal — disimpan sebagai pending: $e",
          source: "log_controller.dart",
          level: 1,
        );
      }
    } else {
      // Offline: save locally with pending_ prefix
      await _savePending(title, desc, teamId, category);
      await LogHelper.writeLog(
        "OFFLINE: '$title' disimpan lokal dengan id pending",
        source: "log_controller.dart",
        level: 1,
      );
    }
  }

  Future<void> _savePending(
      String title, String desc, String teamId, String category, [bool isPublic = false]) async {
    final LogModel pending = LogModel(
      // Unique pending id: 'pending_<timestamp>' — never collides with ObjectId
      id: 'pending_${DateTime.now().millisecondsSinceEpoch}',
      title: title.trim(),
      description: desc,
      date: DateTime.now().toString(),
      authorId: userId.isEmpty ? 'unknown_user' : userId,
      teamId: teamId.isEmpty ? 'no_team' : teamId,
      category: category,
      isPublic: isPublic,
    );
    await _myBox.add(pending);
    _allLogs.add(pending);
    _applyFilters();
  }

  // ── UPDATE ────────────────────────────────────────────────────────────────
  Future<void> updateLog(
    int index,
    String title,
    String desc, {
    String? category,
    bool? isPublic,
  }) async {
    if (index < 0 || index >= _allLogs.length) return;

    final LogModel oldLog = _allLogs[index];
    final LogModel updated = oldLog.copyWith(
      title: title.trim().isEmpty ? oldLog.title : title.trim(),
      description: desc,
      date: DateTime.now().toString(),
      category: category ?? oldLog.category,
      isPublic: isPublic ?? oldLog.isPublic,
    );

    _allLogs[index] = updated;
    _applyFilters();

    // Update Hive
    final int hiveIdx =
        _myBox.values.toList().indexWhere((l) => l.id == oldLog.id);
    if (hiveIdx != -1) await _myBox.putAt(hiveIdx, updated);

    // Skip Atlas update for pending logs
    if (updated.id == null || updated.id!.startsWith('pending_')) return;

    final bool online = await _checkOnline();
    if (!online) return;

    try {
      await MongoService().updateLog(updated);
      await LogHelper.writeLog(
        "DATABASE: Updated '${updated.title}'",
        source: "log_controller.dart",
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog(
        "WARNING: Gagal update Atlas — perubahan tersimpan di Hive: $e",
        source: "log_controller.dart",
        level: 1,
      );
    }
  }

  // ── DELETE ────────────────────────────────────────────────────────────────
  Future<void> removeLog(String logId) async {
    if (logId.isEmpty) return;

    final int idx = _allLogs.indexWhere((l) => l.id == logId);
    if (idx == -1) return;
    _allLogs.removeAt(idx);
    _applyFilters();

    final int hiveIdx =
        _myBox.values.toList().indexWhere((l) => l.id == logId);
    if (hiveIdx != -1) await _myBox.deleteAt(hiveIdx);

    // Pending log — already removed from Hive, nothing in Atlas to delete
    if (logId.startsWith('pending_')) return;

    final bool online = await _checkOnline();
    if (!online) return;

    try {
      await MongoService().deleteLog(logId);
      await LogHelper.writeLog(
        "DATABASE: Deleted $logId",
        source: "log_controller.dart",
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog(
        "WARNING: Gagal hapus di Atlas — $e",
        source: "log_controller.dart",
        level: 1,
      );
    }
  }

  // ── SEARCH ────────────────────────────────────────────────────────────────
  void updateFilters({String? query}) {
    if (query != null) _currentSearch = query.toLowerCase();
    _applyFilters();
  }

  void _applyFilters() {
    // Show a log if the current user is the owner OR the log is public
  List<LogModel> visible = _allLogs.where((log) {
      return log.authorId == userId || log.isPublic == true;
    }).toList();
    
    if (_currentSearch.isEmpty) {
      logsNotifier.value = List.from(visible);
      return;
    }
    logsNotifier.value = visible.where((log) {
      return log.title.toLowerCase().contains(_currentSearch) ||
          log.description.toLowerCase().contains(_currentSearch);
    }).toList();
  }

  Future<void> logout(BuildContext context) async {
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }
}