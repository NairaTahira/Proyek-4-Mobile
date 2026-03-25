import 'package:flutter/material.dart';
import 'package:logbook_app_001/features/auth/login_view.dart';

class OnboardingView extends StatefulWidget {
  const OnboardingView({super.key});

  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<OnboardingView> {
  int step = 1;

  final List<Map<String, String>> onboardingData = [
    {
      "image": "lib/features/onboarding/images/onboarding1.png", 
      "title": "Welcome to Logbook App!",
      "description": "Your personal logbook for tracking daily activities and progress."
    },
    {
      "image": "lib/features/onboarding/images/onboarding2.png", 
      "title": "Track Your Progress",
      "description": "Easily log your activities and see your progress over time."
    },
    {
      "image": "lib/features/onboarding/images/onboarding3.png", 
      "title": "Get Started Now",
      "description": "Sign up or log in to start using the app and achieve your goals! Good Luck!"
    },
  ];

  void _nextStep() {
    setState(() {
      if (step < 3) {
        step++;
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginView()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Ambil data berdasarkan step saat ini (indeks 0-2)
    final currentData = onboardingData[step - 1];

    return Scaffold(
      backgroundColor: Colors.white,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 1. VISUAL ONBOARDING
            Image.asset(
              currentData['image'] ?? '', 
              height: 250,
              fit: BoxFit.contain,
              // Error builder agar tidak layar merah jika gambar tidak ketemu
              errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image, size: 100, color: Colors.red),
            ),
            const SizedBox(height: 40),
            Text(
              currentData['title'] ?? '',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            Text(
              currentData['description'] ?? '', // Tadi kamu tulis 'desc', sedangkan di Map namanya 'description'
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 40),

            // 2. PAGE INDICATOR
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (index) {
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: (index + 1 == step) ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: (index + 1 == step) ? Colors.blue : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
            const SizedBox(height: 50),

            // TOMBOL
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _nextStep,
                child: Text(step < 3 ? "Continue" : "Get Started!"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}