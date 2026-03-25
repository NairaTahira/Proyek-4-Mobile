import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:logbook_app_001/features/logbook/models/log_model.dart';
import 'package:logbook_app_001/features/logbook/logcontroller.dart'; // correct path

class LogEditorPage extends StatefulWidget {
  final LogModel? log;
  final int? index;
  final LogController controller;
  final Map<String, dynamic> currentUser;

  const LogEditorPage({
    super.key,
    this.log,
    this.index,
    required this.controller,
    required this.currentUser,
  });

  @override
  State<LogEditorPage> createState() => _LogEditorPageState();
}

class _LogEditorPageState extends State<LogEditorPage> {
  late TextEditingController _titleController;
  late TextEditingController _descController;

  static const List<String> _categories = [
    'Mechanical',
    'Electronic',
    'Software'
  ];
  late String _selectedCategory;
  late bool _isPublic;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.log?.title ?? '');
    _descController = TextEditingController(
      text: widget.log?.description ?? '',
    );

    // Pre-fill category from existing log, or default to 'Software'
    _selectedCategory = widget.log?.category ?? 'Software';
    _isPublic = widget.log?.isPublic ?? true;

    // Listener so the Preview tab re-renders as the user types
    _descController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Judul tidak boleh kosong!")),
      );
      return;
    }

    if (widget.log == null) {
      // Create new log
      widget.controller.addLog(
        title,
        _descController.text,
        (widget.currentUser['teamId'] as String?) ?? 'no_team',
        category: _selectedCategory,
        isPublic: _isPublic,
      );
    } else {
      // Update existing log
      widget.controller.updateLog(
        widget.index!,
        title,
        _descController.text,
        category: _selectedCategory,
        isPublic: _isPublic,
      );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Catatan berhasil disimpan!")),
    );
    Navigator.pop(context);
  }

  /// Color associated with each category — must stay in sync with log_view.dart
  static Color _categoryColor(String category) {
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

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.log == null ? "Catatan Baru" : "Edit Catatan"),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.edit_note), text: "Editor"),
              Tab(icon: Icon(Icons.preview), text: "Pratinjau"),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.save),
              tooltip: "Simpan",
              onPressed: _save,
            ),
          ],
        ),
        body: TabBarView(
          children: [
            // ── Tab 1: Editor ──────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title field
                  TextField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: "Judul",
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.title),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Category dropdown with color dot per option
                  DropdownButtonFormField<String>(
                    value: _selectedCategory,
                    decoration: const InputDecoration(
                      labelText: "Kategori",
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.category),
                    ),
                    items: _categories.map((cat) {
                      return DropdownMenuItem(
                        value: cat,
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: _categoryColor(cat),
                                shape: BoxShape.circle,
                              ),
                            ),
                            Text(cat),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedCategory = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),

                  // ── NEW: Public / Private toggle ───────────────────────
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SwitchListTile(
                      title: Text(
                        _isPublic ? "Publik (Tim dapat melihat)" : "Privat (Hanya saya)",
                        style: const TextStyle(fontSize: 14),
                      ),
                      subtitle: Text(
                        _isPublic
                            ? "Semua anggota tim dapat membaca catatan ini."
                            : "Catatan ini hanya terlihat oleh Anda.",
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                      ),
                      secondary: Icon(
                        _isPublic ? Icons.public : Icons.lock,
                        color: _isPublic ? Colors.green : Colors.orange,
                      ),
                      value: _isPublic,
                      onChanged: (val) => setState(() => _isPublic = val),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Markdown syntax hint
                  const Text(
                    "Gunakan Markdown: **bold**, # Heading, `code`, - list",
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),

                  // Description field — expands to fill remaining space
                  Expanded(
                    child: TextField(
                      controller: _descController,
                      maxLines: null,
                      expands: true,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(
                        hintText: "Tulis laporan dengan format Markdown...",
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Tab 2: Markdown Preview ────────────────────────────────────
            _descController.text.isEmpty
                ? const Center(
                    child: Text(
                      "Belum ada teks untuk ditampilkan.\nMulai mengetik di tab Editor.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : Markdown(
                    data: _descController.text,
                    padding: const EdgeInsets.all(16),
                  ),
          ],
        ),
      ),
    );
  }
}