import 'package:flutter/material.dart';
import 'screens/afdeling_hub_screen.dart';
import 'services/afdeling_lock_service.dart';
import 'services/host_bsp_lock_service.dart';
import 'services/storage_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HostBspLockService.ensureInitialized();
  await AfdelingLockService.ensureDefaults();
  await StorageService.migrateLegacyIfNeeded();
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
