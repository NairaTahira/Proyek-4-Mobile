import 'package:flutter/material.dart';
import 'dart:async';
import 'login_controller.dart';
import '../logbook/log_view.dart';
import 'package:logbook_app_001/features/auth/signup_view.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final LoginController _controller = LoginController();
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _passController = TextEditingController();

  bool _obscureText = true;

  // _isLocked: true while the 10-second lockout timer is running
  bool _isLocked = false;

  // _isConnecting: true while we are connecting to MongoDB Atlas after a
  // successful credential check — this drives the loading overlay
  bool _isConnecting = false;

  // Message shown inside the loading overlay so the user knows what's happening
  String _connectingMessage = "Menghubungkan ke MongoDB Atlas...";

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  // ── Main login handler ────────────────────────────────────────────────────
  Future<void> _handleLogin() async {
    final String user = _userController.text.trim();
    final String pass = _passController.text;

    // Basic empty-field guard
    if (user.isEmpty || pass.isEmpty) {
      _showSnackBar("Username/Password tidak boleh kosong!");
      return;
    }

    // ── Step 1: Validate credentials locally (instant) ────────────────────
    final bool credentialsOk = await _controller.validateCredentials(user, pass);

    if (!credentialsOk) {
      if (_controller.isLocked) {
        // Start the 10-second lockout (same behaviour as your original)
        setState(() => _isLocked = true);
        _showSnackBar("Terkunci! Tunggu 10 detik.");
        Timer(const Duration(seconds: 10), () {
          if (mounted) {
            setState(() {
              _controller.resetLock();
              _isLocked = false;
            });
          }
        });
      } else {
        _showSnackBar("Username atau password salah!");
      }
      return;
    }

    // ── Step 2: Credentials OK — show loading overlay and hit Atlas ──────
    setState(() {
      _isConnecting = true;
      _connectingMessage = "Menghubungkan ke MongoDB Atlas...";
    });

    try {
      // Short pause so the user sees the first message before it changes
      await Future.delayed(const Duration(milliseconds: 400));

      setState(() => _connectingMessage = "Mengambil profil pengguna...");

      // Fetch the real user profile (role, teamId, uid) from Atlas
      final Map<String, dynamic> userProfile =
          await _controller.fetchUserProfile(user);

      setState(() => _connectingMessage = "Berhasil! Memuat logbook...");
      await Future.delayed(const Duration(milliseconds: 500));

      // Navigate — remove all previous routes so Back doesn't go to Login
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => LogView(currentUser: userProfile),
          ),
          (route) => false,
        );
      }
    } catch (e) {
      // Connection failed — still let the user in with offline defaults
      // (fetchUserProfile never throws, but this is a safety net)
      if (mounted) {
        setState(() => _isConnecting = false);
        _showSnackBar("Gagal terhubung ke Cloud. Masuk dalam mode offline.");
      }
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ── Loading overlay shown while connecting to Atlas ───────────────────────
  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.55),
      child: Center(
        child: Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          margin: const EdgeInsets.symmetric(horizontal: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Atlas logo colour as the indicator colour
                const CircularProgressIndicator(
                  valueColor:
                      AlwaysStoppedAnimation<Color>(Color(0xFF00ED64)),
                ),
                const SizedBox(height: 20),
                const Icon(Icons.cloud_sync, size: 36, color: Color(0xFF00ED64)),
                const SizedBox(height: 12),
                Text(
                  _connectingMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 8),
                Text(
                  "MongoDB Atlas",
                  style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade500,
                      fontStyle: FontStyle.italic),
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

    // Stack so the loading overlay sits on top of the entire login form
    return Stack(
      children: [
        // ── Base: login form (identical to your original) ─────────────────
        Scaffold(
          backgroundColor: Colors.grey[50],
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  const Icon(Icons.account_circle,
                      size: 80, color: primaryColor),
                  const SizedBox(height: 10),
                  const Text("Welcome Back",
                      style: TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold)),
                  const Text("Login to manage your logbook",
                      style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 30),
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        children: [
                          // Username field
                          TextField(
                            controller: _userController,
                            decoration: InputDecoration(
                              labelText: "Username",
                              prefixIcon:
                                  const Icon(Icons.person_outline),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Password field
                          TextField(
                            controller: _passController,
                            obscureText: _obscureText,
                            decoration: InputDecoration(
                              labelText: "Password",
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(_obscureText
                                    ? Icons.visibility_off
                                    : Icons.visibility),
                                onPressed: () => setState(
                                    () => _obscureText = !_obscureText),
                              ),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Login button — disabled during lockout OR while connecting
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: Colors.black87,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              // Disable button while locked OR while connecting to Atlas
                              onPressed: (_isLocked || _isConnecting)
                                  ? null
                                  : _handleLogin,
                              child: Text(
                                _isLocked
                                    ? "Terkunci (10s)..."
                                    : _isConnecting
                                        ? "Menghubungkan..."
                                        : "LOGIN",
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          // ── NEW: Sign up link ──────────────────────────
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                "Belum punya akun? ",
                                style: TextStyle(
                                    color: Colors.grey, fontSize: 13),
                              ),
                              GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => SignUpView()),
                                ),
                                child: const Text(
                                  "Daftar di sini",
                                  style: TextStyle(
                                    color: Color(0xFF5B6EFF),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ── Overlay: shown only while connecting to Atlas ─────────────────
        if (_isConnecting) _buildLoadingOverlay(),
      ],
    );
  }
}