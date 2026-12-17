import 'package:flutter/material.dart';
import 'crash_program_screen.dart';

void bukaMenuCrashProgram(
  BuildContext context, {
  DateTime? tanggal,
  String? unit,
}) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => CrashProgramScreen(
        initialTanggal: tanggal,
        initialUnit: unit,
      ),
    ),
  );
}
// --- AKHIR BAGIAN 1 ---
class CrashProgramMenuButton extends StatelessWidget {
  final DateTime? tanggal;
  final String? unit;
  final bool compact;

  const CrashProgramMenuButton({
    super.key,
    this.tanggal,
    this.unit,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => bukaMenuCrashProgram(
          context,
          tanggal: tanggal,
          unit: unit,
        ),
        child: Ink(
          padding: EdgeInsets.all(compact ? 12 : 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF042F2E), Color(0xFF065F46)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFACC15), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF042F2E).withOpacity(0.18),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFACC15).withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFFACC15).withOpacity(0.6),
                  ),
                ),
                child: const Icon(
                  Icons.rocket_launch_rounded,
                  color: Color(0xFFFACC15),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'CRASH PROGRAM',
                      style: TextStyle(
                        color: Color(0xFFFACC15),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Tebas Gawangan & Pruning (Ha) • HI & SHI',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Color(0xFFFACC15),
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
// --- AKHIR BAGIAN 2 ---
