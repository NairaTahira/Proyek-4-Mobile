import 'dart:developer' as dev;
import 'dart:io';
import 'package:intl/intl.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class LogHelper {
  static Future<void> writeLog(
    String message, {
    String source = "Unknown",
    int level = 2, // 1=ERROR, 2=INFO, 3=VERBOSE
  }) async {
    try {
      // ===============================
      // 1️⃣ READ CONFIG FROM .env
      // ===============================
      final int configLevel =
          int.tryParse(dotenv.env['LOG_LEVEL'] ?? '2') ?? 2;

      final String muteList =
          dotenv.env['LOG_MUTE'] ?? '';

      // ===============================
      // 2️⃣ VERBOSITY CONTROL
      // ===============================
      if (level > configLevel) return;

      // ===============================
      // 3️⃣ SOURCE FILTERING
      // Support multiple sources:
      // LOG_MUTE=mongo_service.dart,log_view.dart
      // ===============================
      final mutedSources =
          muteList.split(',').map((e) => e.trim()).toList();

      if (mutedSources.contains(source)) return;

      // ===============================
      // 4️⃣ FORMAT
      // ===============================
      final now = DateTime.now();
      final timestamp =
          DateFormat('HH:mm:ss').format(now);
      final date =
          DateFormat('dd-MM-yyyy').format(now);

      final label = _getLabel(level);
      final color = _getColor(level);

      final formatted =
          "[$timestamp][$label][$source] -> $message";

      // ===============================
      // 5️⃣ DEBUG CONSOLE (NON BLOCKING)
      // ===============================
      dev.log(
        message,
        name: source,
        time: now,
        level: level * 100,
      );

      // ===============================
      // 6️⃣ TERMINAL OUTPUT (COLORED)
      // ===============================
      print('$color$formatted\x1B[0m');

      // ===============================
      // 7️⃣ FILE LOGGING (AUTO CREATE)
      // ===============================
      final directory = Directory('logs');
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }

      final file = File('logs/$date.log');

      await file.writeAsString(
        "$formatted\n",
        mode: FileMode.append,
      );
    } catch (e) {
      dev.log("Logging failed: $e",
          name: "SYSTEM", level: 1000);
    }
  }

  static String _getLabel(int level) {
    switch (level) {
      case 1:
        return "ERROR";
      case 2:
        return "INFO";
      case 3:
        return "VERBOSE";
      default:
        return "LOG";
    }
  }

  static String _getColor(int level) {
    switch (level) {
      case 1:
        return '\x1B[31m'; // Red
      case 2:
        return '\x1B[32m'; // Green
      case 3:
        return '\x1B[34m'; // Blue
      default:
        return '\x1B[0m';
    }
  }
}