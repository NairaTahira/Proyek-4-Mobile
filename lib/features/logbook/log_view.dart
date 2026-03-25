import 'package:flutter/material.dart';
import 'package:logbook_app_001/features/logbook/logcontroller.dart';
import 'package:logbook_app_001/features/logbook/models/log_model.dart';
import 'package:logbook_app_001/services/access_control_services.dart';
import 'package:logbook_app_001/features/logbook/log_editor_page.dart';
import 'package:logbook_app_001/features/auth/login_view.dart';

class LogView extends StatefulWidget {
  final Map<String, dynamic> currentUser;

  const LogView({Key? key, required this.currentUser}) : super(key: key);

  @override
  State<LogView> createState() => _LogViewState();
}

class _LogViewState extends State<LogView> {
  late final LogController _controller;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = LogController(
      userId: widget.currentUser['uid'],
      userRole: widget.currentUser['role'],
    );
    _controller.loadLogs(widget.currentUser['teamId'] ?? 'no_team');
    debugPrint('[LogView] currentUser = ${widget.currentUser}');
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ── Permission helpers ────────────────────────────────────────────────────
  bool _canEdit(LogModel log) {
    final String username =
        (widget.currentUser['username'] as String?)?.trim().toLowerCase() ?? '';
    final String role =
        (widget.currentUser['role'] as String?)?.trim() ?? '';
    final bool isOwner =
        log.authorId == (widget.currentUser['uid'] ?? '');
    return AccessControlService.canPerform(
      role,
      AccessControlService.actionUpdate,
      isOwner: isOwner,
      username: username,
    );
  }

  bool _canDelete(LogModel log) {
    final String username =
        (widget.currentUser['username'] as String?)?.trim().toLowerCase() ?? '';
    final String role =
        (widget.currentUser['role'] as String?)?.trim() ?? '';
    final bool isOwner =
        log.authorId == (widget.currentUser['uid'] ?? '');
    return AccessControlService.canPerform(
      role,
      AccessControlService.actionDelete,
      isOwner: isOwner,
      username: username,
    );
  }

  void _goToEditor({LogModel? log, int? index}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LogEditorPage(
          log: log,
          index: index,
          controller: _controller,
          currentUser: widget.currentUser,
        ),
      ),
    );
  }

  Color _categoryColor(String category) {
    switch (category) {
      case 'Mechanical':
        return Colors.green;
      case 'Electronic':
        return Colors.blue;
      case 'Software':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  Future<bool> _confirmDelete(LogModel log) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Hapus Catatan?"),
        content: Text(
          "\"${log.title}\" akan dihapus secara permanen.\nTindakan ini tidak dapat dibatalkan.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Batal"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Hapus",
                style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Widget _buildEmptyState(bool isSearchActive) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSearchActive ? Icons.search_off : Icons.note_alt_outlined,
              size: 80,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              isSearchActive
                  ? "Tidak ada catatan yang cocok."
                  : "Belum ada aktivitas hari ini?",
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isSearchActive
                  ? "Coba kata kunci lain atau hapus pencarian."
                  : "Mulai catat kemajuan proyek Anda!\nTap tombol + di bawah untuk membuat catatan pertama.",
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            if (!isSearchActive) ...[
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => _goToEditor(),
                icon: const Icon(Icons.add),
                label: const Text("Buat Catatan Pertama"),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOfflineBanner() {
    return Container(
      width: double.infinity,
      color: Colors.orange.shade700,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: const Row(
        children: [
          Icon(Icons.wifi_off, color: Colors.white, size: 16),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              "Mode Offline — Data tersimpan lokal dan akan sinkron saat koneksi pulih.",
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // ── Cloud sync status icon in the card leading ────────────────────────────
  // synced   = cloud_done (green)   — exists in Atlas
  // pending  = cloud_upload (orange) — waiting to be uploaded
  // offline  = cloud_off (grey)     — created fully offline, no id at all
  Widget _buildSyncIcon(LogModel log) {
    if (log.id == null) {
      return const Icon(Icons.cloud_off, color: Colors.grey);
    }
    if (log.id!.startsWith('pending_')) {
      return const Icon(Icons.cloud_upload_outlined, color: Colors.orange);
    }
    return const Icon(Icons.cloud_done, color: Colors.green);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Logbook: ${widget.currentUser['username'] ?? ''}"),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: "Refresh",
            onPressed: () {
              _searchController.clear();
              _controller.updateFilters(query: '');
              _controller.loadLogs(
                  widget.currentUser['teamId'] ?? 'no_team');
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: "Logout",
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text("Konfirmasi Logout"),
                  content: const Text("Apakah Anda yakin ingin keluar?"),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text("Batal"),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                              builder: (context) => const LoginView()),
                          (route) => false,
                        );
                      },
                      child: const Text("Ya, Keluar",
                          style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: _controller.isOnline,
            builder: (context, online, _) =>
                online ? const SizedBox.shrink() : _buildOfflineBanner(),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _searchController,
              onChanged: (query) =>
                  _controller.updateFilters(query: query),
              decoration: InputDecoration(
                hintText: "Cari catatan berdasarkan judul atau isi...",
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _controller.updateFilters(query: '');
                          setState(() {});
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),

          Expanded(
            child: ValueListenableBuilder<List<LogModel>>(
              valueListenable: _controller.logsNotifier,
              builder: (context, currentLogs, child) {
                if (currentLogs.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: () => _controller.loadLogs(
                        widget.currentUser['teamId'] ?? 'no_team'),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: SizedBox(
                        height:
                            MediaQuery.of(context).size.height * 0.6,
                        child: _buildEmptyState(
                            _searchController.text.isNotEmpty),
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => _controller.loadLogs(
                      widget.currentUser['teamId'] ?? 'no_team'),
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 80),
                    itemCount: currentLogs.length,
                    itemBuilder: (context, index) {
                      final LogModel log = currentLogs[index];
                      final Color catColor = _categoryColor(log.category);
                      final bool canEdit = _canEdit(log);
                      final bool canDelete = _canDelete(log);
                      final bool isPending =
                          log.id != null && log.id!.startsWith('pending_');

                      return Dismissible(
                        key: ValueKey(log.id ?? '${log.title}_$index'),
                        direction: canDelete
                            ? DismissDirection.endToStart
                            : DismissDirection.none,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20),
                          margin: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.red.shade600,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.delete_forever,
                                  color: Colors.white, size: 28),
                              SizedBox(height: 4),
                              Text("Hapus",
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12)),
                            ],
                          ),
                        ),
                        confirmDismiss: (_) => _confirmDelete(log),
                        onDismissed: (_) {
                          _controller.removeLog(log.id ?? '');
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content:
                                  Text("\"${log.title}\" dihapus."),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        child: GestureDetector(
                          onTap: canEdit
                              ? () =>
                                  _goToEditor(log: log, index: index)
                              : null,
                          child: Card(
                            margin: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              // Dashed-style border for pending logs
                              side: BorderSide(
                                color: isPending
                                    ? Colors.orange.shade300
                                    : catColor,
                                width: 3,
                              ),
                            ),
                            child: ListTile(
                              contentPadding:
                                  const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 4),
                              leading: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.center,
                                children: [_buildSyncIcon(log)],
                              ),
                              title: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    margin: const EdgeInsets.only(
                                        right: 6),
                                    decoration: BoxDecoration(
                                      color: catColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      log.title,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  // Pending badge
                                  if (isPending)
                                    Container(
                                      margin: const EdgeInsets.only(
                                          left: 4),
                                      padding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.shade100,
                                        borderRadius:
                                            BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        "pending",
                                        style: TextStyle(
                                            fontSize: 9,
                                            color: Colors.deepOrange),
                                      ),
                                    ),
                                    //Container for public/private badge
                                    Container(
                                      margin: const EdgeInsets.only(left: 4),
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: log.isPublic
                                            ? Colors.green.shade100
                                            : Colors.orange.shade100,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            log.isPublic ? Icons.public : Icons.lock,
                                            size: 9,
                                            color: log.isPublic ? Colors.green.shade700 : Colors.orange.shade800,
                                          ),
                                          const SizedBox(width: 2),
                                          Text(
                                            log.isPublic ? "public" : "private",
                                            style: TextStyle(
                                              fontSize: 9,
                                              color: log.isPublic ? Colors.green.shade700 : Colors.orange.shade800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (canEdit && !isPending)
                                    const Icon(Icons.edit,
                                        size: 14, color: Colors.grey),
                                ],
                              ),
                              subtitle: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Chip(
                                    label: Text(
                                      log.category,
                                      style: const TextStyle(
                                          fontSize: 10,
                                          color: Colors.white),
                                    ),
                                    backgroundColor: catColor,
                                    padding: EdgeInsets.zero,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    visualDensity:
                                        VisualDensity.compact,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    log.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 12),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      const Icon(Icons.access_time,
                                          size: 11,
                                          color: Colors.grey),
                                      const SizedBox(width: 3),
                                      Text(
                                        log.relativeTime,
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey,
                                            fontStyle:
                                                FontStyle.italic),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (canEdit)
                                    IconButton(
                                      icon: const Icon(Icons.edit,
                                          color: Colors.blue),
                                      onPressed: () => _goToEditor(
                                          log: log, index: index),
                                    ),
                                  if (canDelete)
                                    IconButton(
                                      icon: const Icon(Icons.delete,
                                          color: Colors.red),
                                      onPressed: () async {
                                        final bool ok =
                                            await _confirmDelete(log);
                                        if (ok) {
                                          _controller.removeLog(
                                              log.id ?? '');
                                        }
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _goToEditor(),
        tooltip: "Tambah Catatan",
        child: const Icon(Icons.add),
      ),
    );
  }
}