import 'package:flutter/material.dart';
import 'package:logbook_app_001/features/auth/login_controller.dart';
import 'package:logbook_app_001/features/auth/login_view.dart';

class SignUpView extends StatefulWidget {
  const SignUpView({super.key});

  @override
  State<SignUpView> createState() => _SignUpViewState();
}

class _SignUpViewState extends State<SignUpView> {
  final LoginController _controller = LoginController();
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  final TextEditingController _teamInputController = TextEditingController();

  bool _obscureText = true;
  bool _isCreatingTeam = true; // true = Buat Tim, false = Gabung Tim
  bool _isLoading = false;
  String _loadingMessage = '';

  // Result of signup — shown in success card
  String _generatedTeamId = '';
  String _assignedRole = '';
  bool _signupSuccess = false;

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    _teamInputController.dispose();
    super.dispose();
  }

  Future<void> _handleSignUp() async {
    setState(() {
      _isLoading = true;
      _loadingMessage = 'Menghubungkan ke server...';
    });

    await Future.delayed(const Duration(milliseconds: 300));
    setState(() => _loadingMessage = 'Memeriksa ketersediaan username...');

    final result = await _controller.signUp(
      username: _userController.text,
      password: _passController.text,
      isCreatingTeam: _isCreatingTeam,
      teamName: _isCreatingTeam ? _teamInputController.text : '',
      teamCode: _isCreatingTeam ? '' : _teamInputController.text,
    );

    setState(() => _isLoading = false);

    if (result['success'] == true) {
      setState(() {
        _generatedTeamId = result['teamId'] ?? '';
        _assignedRole = result['role'] ?? '';
        _signupSuccess = true;
      });
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Pendaftaran gagal.'),
            backgroundColor: Colors.red.shade600,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // Success screen shown after signup
  Widget _buildSuccessCard() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Card(
          elevation: 6,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(28.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle,
                    color: Colors.green, size: 64),
                const SizedBox(height: 16),
                const Text("Pendaftaran Berhasil!",
                    style: TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),

                // Team code display
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.shade200),
                  ),
                  child: Column(
                    children: [
                      const Text("Kode Tim Anda",
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey)),
                      const SizedBox(height: 6),
                      Text(
                        _generatedTeamId,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 4,
                          color: Colors.blue,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "Role: $_assignedRole",
                        style: TextStyle(
                          fontSize: 13,
                          color: _assignedRole == 'Ketua'
                              ? Colors.green.shade700
                              : Colors.orange.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),

                if (_isCreatingTeam) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline,
                            color: Colors.orange.shade700, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "Bagikan kode ini ke anggota tim Anda agar mereka bisa bergabung.",
                            style: TextStyle(
                                fontSize: 11,
                                color: Colors.orange.shade800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFB4C2FF),
                      foregroundColor: Colors.black87,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const LoginView()),
                        (route) => false,
                      );
                    },
                    child: const Text("Login Sekarang",
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryColor = Color(0xFFB4C2FF);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text("Buat Akun",
            style: TextStyle(color: Colors.black87)),
      ),
      body: _signupSuccess
          ? _buildSuccessCard()
          : Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      const Icon(Icons.group_add,
                          size: 72, color: primaryColor),
                      const SizedBox(height: 8),
                      const Text("Daftar Akun Baru",
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold)),
                      const Text("Buat tim baru atau bergabung dengan tim",
                          style: TextStyle(color: Colors.grey)),
                      const SizedBox(height: 24),

                      Card(
                        elevation: 4,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(20.0),
                          child: Column(
                            children: [
                              // Username
                              TextField(
                                controller: _userController,
                                decoration: InputDecoration(
                                  labelText: "Username",
                                  prefixIcon:
                                      const Icon(Icons.person_outline),
                                  border: OutlineInputBorder(
                                      borderRadius:
                                          BorderRadius.circular(12)),
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Password
                              TextField(
                                controller: _passController,
                                obscureText: _obscureText,
                                decoration: InputDecoration(
                                  labelText: "Password",
                                  prefixIcon:
                                      const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    icon: Icon(_obscureText
                                        ? Icons.visibility_off
                                        : Icons.visibility),
                                    onPressed: () => setState(() =>
                                        _obscureText = !_obscureText),
                                  ),
                                  border: OutlineInputBorder(
                                      borderRadius:
                                          BorderRadius.circular(12)),
                                ),
                              ),
                              const SizedBox(height: 20),

                              // Team mode toggle
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius:
                                      BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => setState(() {
                                          _isCreatingTeam = true;
                                          _teamInputController
                                              .clear();
                                        }),
                                        child: Container(
                                          padding:
                                              const EdgeInsets.symmetric(
                                                  vertical: 12),
                                          decoration: BoxDecoration(
                                            color: _isCreatingTeam
                                                ? primaryColor
                                                : Colors.transparent,
                                            borderRadius:
                                                BorderRadius.circular(
                                                    12),
                                          ),
                                          child: Column(
                                            children: [
                                              Icon(
                                                Icons.add_circle_outline,
                                                color: _isCreatingTeam
                                                    ? Colors.black87
                                                    : Colors.grey,
                                                size: 20,
                                              ),
                                              Text(
                                                "Buat Tim Baru",
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight:
                                                      FontWeight.w600,
                                                  color: _isCreatingTeam
                                                      ? Colors.black87
                                                      : Colors.grey,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => setState(() {
                                          _isCreatingTeam = false;
                                          _teamInputController
                                              .clear();
                                        }),
                                        child: Container(
                                          padding:
                                              const EdgeInsets.symmetric(
                                                  vertical: 12),
                                          decoration: BoxDecoration(
                                            color: !_isCreatingTeam
                                                ? primaryColor
                                                : Colors.transparent,
                                            borderRadius:
                                                BorderRadius.circular(
                                                    12),
                                          ),
                                          child: Column(
                                            children: [
                                              Icon(
                                                Icons.group_outlined,
                                                color: !_isCreatingTeam
                                                    ? Colors.black87
                                                    : Colors.grey,
                                                size: 20,
                                              ),
                                              Text(
                                                "Gabung Tim",
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight:
                                                      FontWeight.w600,
                                                  color: !_isCreatingTeam
                                                      ? Colors.black87
                                                      : Colors.grey,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Team name or team code input
                              TextField(
                                controller: _teamInputController,
                                textCapitalization:
                                    TextCapitalization.characters,
                                decoration: InputDecoration(
                                  labelText: _isCreatingTeam
                                      ? "Nama Tim (contoh: Mektra 22)"
                                      : "Kode Tim (contoh: MEKTRA22)",
                                  prefixIcon: Icon(_isCreatingTeam
                                      ? Icons.create_new_folder_outlined
                                      : Icons.vpn_key_outlined),
                                  helperText: _isCreatingTeam
                                      ? "Kode tim akan dibuat otomatis dari nama ini"
                                      : "Minta kode ini dari Ketua tim Anda",
                                  border: OutlineInputBorder(
                                      borderRadius:
                                          BorderRadius.circular(12)),
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Sign up button
                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryColor,
                                    foregroundColor: Colors.black87,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(12)),
                                  ),
                                  onPressed:
                                      _isLoading ? null : _handleSignUp,
                                  child: const Text("DAFTAR",
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Loading overlay
                if (_isLoading)
                  Container(
                    color: Colors.black.withOpacity(0.45),
                    child: Center(
                      child: Card(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        margin: const EdgeInsets.symmetric(
                            horizontal: 40),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 28, horizontal: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CircularProgressIndicator(
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(
                                        Color(0xFFB4C2FF)),
                              ),
                              const SizedBox(height: 16),
                              Text(_loadingMessage,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 13)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}