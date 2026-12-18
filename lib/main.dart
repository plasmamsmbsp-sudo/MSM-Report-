import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'screens/afdeling_hub_screen.dart';
import 'services/afdeling_lock_service.dart';
import 'services/host_bsp_lock_service.dart';
import 'services/storage_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  await HostBspLockService.ensureInitialized();
  await AfdelingLockService.ensureDefaults();
  await StorageService.migrateLegacyIfNeeded();

  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: const Color(0xFF1B1B1B),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'RENDER ERROR (DEBUG)',
                  style: TextStyle(
                    color: Color(0xFFFACC15),
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 10),
                SelectableText(
                  details.exceptionAsString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  details.stack.toString(),
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 11,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  };

  runApp(const KencanaOpsApp());
}

class KencanaOpsApp extends StatelessWidget {
  const KencanaOpsApp({super.key});

  static const Color _darkGreen = Color(0xFF14452F);
  static const Color _gold = Color(0xFFD4AF37);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kencana Ops Report',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _darkGreen,
          primary: _darkGreen,
          secondary: _gold,
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F6F4),
      ),
      home: const AfdelingHubScreen(),
    );
  }
}
