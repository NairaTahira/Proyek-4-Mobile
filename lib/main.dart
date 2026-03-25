import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:logbook_app_001/features/onboarding/onboarding_view.dart';
import 'package:logbook_app_001/features/logbook/models/log_model.dart';
import 'package:logbook_app_001/services/mongo_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');

  await Hive.initFlutter();
  Hive.registerAdapter(LogModelAdapter());

  // make sure the box is open exactly once
  if (Hive.isBoxOpen('offline_logs')) {
    await Hive.close(); // in case a hot‑restart left it open
  }
  await Hive.openBox<LogModel>('offline_logs');
  await MongoService().connect(); // Pastikan koneksi MongoDB Atlas terjalin sebelum runApp

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Logbook Collaborative App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const OnboardingView(),
    );
  }
}